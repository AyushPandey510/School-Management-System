import json
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, status
from app.database import db
from app.auth import get_current_user, TokenData, require_roles
from app.models import (
    GradeSchema, AttendanceSchema, AnnouncementSchema, 
    HomeworkSchema, FeeStatusUpdateSchema, LeaveRequestSchema, 
    LeaveApprovalSchema, QuizRequest, LessonRequest
)
from app.ai import AiService

router = APIRouter(tags=["School Operations"])

# --- Dashboard API Route ---

@router.get("/dashboard")
async def get_dashboard(current_user: TokenData = Depends(get_current_user)):
    try:
        # Load active announcements for the role
        audience_filter = ["ALL"]
        if current_user.role == "TEACHER":
            audience_filter.append("TEACHERS")
        elif current_user.role == "STUDENT":
            audience_filter.append("STUDENTS")

        announcements = await db.announcement.find_many(
            where={"targetAudience": {"in": audience_filter}},
            order={"createdAt": "desc"},
            take=5
        )

        if current_user.role == "ADMIN":
            student_count = await db.studentprofile.count()
            teacher_count = await db.teacherprofile.count()
            class_count = await db.classsection.count()
            pending_leaves = await db.leaverequest.count(where={"status": "PENDING"})

            # Financial stats
            fees = await db.feerecord.find_many()
            total_fees = sum([f.amount for f in fees])
            paid_fees = sum([f.amount for f in fees if f.status == "PAID"])
            collection_rate = int((paid_fees / total_fees) * 100) if total_fees > 0 else 100

            # General attendance
            total_att = await db.attendance.count()
            present_att = await db.attendance.count(where={"status": "PRESENT"})
            attendance_rate = int((present_att / total_att) * 100) if total_att > 0 else 100

            return {
                "role": "ADMIN",
                "stats": {
                    "totalStudents": student_count,
                    "totalTeachers": teacher_count,
                    "totalClasses": class_count,
                    "pendingLeaves": pending_leaves,
                    "attendanceRate": attendance_rate,
                    "feesCollectionRate": collection_rate
                },
                "announcements": announcements
            }

        elif current_user.role == "TEACHER":
            teacher_profile = await db.teacherprofile.find_unique(
                where={"userId": current_user.id}
            )
            if not teacher_profile:
                raise HTTPException(status_code=404, detail="Teacher profile not found")

            # Roster and timetable
            schedules = await db.classschedule.find_many(
                where={"teacherId": teacher_profile.id},
                include={"classSection": True}
            )

            # Retrieve teaching classes
            class_ids = list(set([s.classSectionId for s in schedules]))
            students = await db.studentprofile.find_many(
                where={"classSectionId": {"in": class_ids}},
                include={"grades": {"where": {"subject": teacher_profile.subject}}, "attendances": True}
            )

            students_with_stats = []
            for s in students:
                s_grades = s.grades or []
                avg_score = 0.0
                if s_grades:
                    avg_score = round(sum([(g.score / g.maxScore) * 100 for g in s_grades]) / len(s_grades), 1)
                
                total_att = len(s.attendances) if s.attendances else 0
                present_att = len([a for a in s.attendances if a.status == "PRESENT"]) if s.attendances else 0
                att_rate = int((present_att / total_att) * 100) if total_att > 0 else 100

                students_with_stats.append({
                    "id": s.id,
                    "name": s.name,
                    "gradeClass": s.gradeClass if hasattr(s, 'gradeClass') else 'Grade 10-A',
                    "averageScore": avg_score,
                    "attendanceRate": att_rate
                })

            leaves = await db.leaverequest.find_many(
                where={"userId": current_user.id},
                order={"createdAt": "desc"}
            )

            return {
                "role": "TEACHER",
                "profile": {
                    "id": teacher_profile.id,
                    "name": teacher_profile.name,
                    "subject": teacher_profile.subject
                },
                "schedules": [
                    {
                        "id": s.id,
                        "className": f"{s.classSection.className}-{s.classSection.sectionName}",
                        "subject": s.subject,
                        "dayOfWeek": s.dayOfWeek,
                        "startTime": s.startTime,
                        "endTime": s.endTime,
                        "roomName": s.roomName
                    } for s in schedules
                ],
                "students": students_with_stats,
                "announcements": announcements,
                "leaves": leaves
            }

        elif current_user.role == "STUDENT":
            student_profile = await db.studentprofile.find_unique(
                where={"userId": current_user.id},
                include={
                    "grades": True, 
                    "attendances": True, 
                    "fees": True, 
                    "classSection": True
                }
            )
            if not student_profile:
                raise HTTPException(status_code=404, detail="Student profile not found")

            # Calculate attendance rate
            total_att = len(student_profile.attendances) if student_profile.attendances else 0
            present_att = len([a for a in student_profile.attendances if a.status == "PRESENT"]) if student_profile.attendances else 0
            attendance_rate = int((present_att / total_att) * 100) if total_att > 0 else 100

            # Homework and Schedules
            homeworks = []
            schedules = []
            class_name = "Unassigned Class"

            if student_profile.classSectionId:
                class_name = f"{student_profile.classSection.className}-{student_profile.classSection.sectionName}"
                homeworks = await db.homework.find_many(
                    where={"classSectionId": student_profile.classSectionId},
                    order={"dueDate": "asc"}
                )
                schedules = await db.classschedule.find_many(
                    where={"classSectionId": student_profile.classSectionId},
                    include={"teacher": True}
                )

            # AI Insights
            ai_insights = "Not enough academic data to generate performance insights. Log at least one grade to let your AI Buddy evaluate."
            if student_profile.grades:
                ai_insights = await AiService.generate_performance_insights(
                    student_profile.name,
                    student_profile.grades,
                    attendance_rate
                )

            leaves = await db.leaverequest.find_many(
                where={"userId": current_user.id},
                order={"createdAt": "desc"}
            )

            return {
                "role": "STUDENT",
                "profile": {
                    "id": student_profile.id,
                    "name": student_profile.name,
                    "gradeClass": class_name,
                    "parentsEmail": student_profile.parentsEmail
                },
                "grades": [
                    {
                        "id": g.id,
                        "subject": g.subject,
                        "examName": g.examName,
                        "score": g.score,
                        "maxScore": g.maxScore,
                        "comments": g.comments,
                        "date": g.date.isoformat()
                    } for g in student_profile.grades
                ],
                "attendanceRate": attendance_rate,
                "homeworks": [
                    {
                        "id": h.id,
                        "title": h.title,
                        "description": h.description,
                        "dueDate": h.dueDate.isoformat(),
                        "subject": h.subject
                    } for h in homeworks
                ],
                "schedules": [
                    {
                        "id": s.id,
                        "subject": s.subject,
                        "teacherName": s.teacher.name,
                        "dayOfWeek": s.dayOfWeek,
                        "startTime": s.startTime,
                        "endTime": s.endTime,
                        "roomName": s.roomName
                    } for s in schedules
                ],
                "fees": [
                    {
                        "id": f.id,
                        "title": f.title,
                        "amount": f.amount,
                        "status": f.status,
                        "dueDate": f.dueDate.isoformat(),
                        "paymentDate": f.paymentDate.isoformat() if f.paymentDate else None
                    } for f in student_profile.fees
                ],
                "announcements": announcements,
                "leaves": leaves,
                "aiInsights": ai_insights
            }

        raise HTTPException(status_code=400, detail="Invalid user role mapping")
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Dashboard error: {str(e)}")

# --- Announcement Router ---

@router.post("/announcements", status_code=201)
async def post_announcement(payload: AnnouncementSchema, current_user: TokenData = Depends(require_roles(["ADMIN"]))):
    try:
        announcement = await db.announcement.create(
            data={
                "title": payload.title,
                "content": payload.content,
                "targetAudience": payload.targetAudience or "ALL"
            }
        )
        return {"message": "Announcement posted successfully", "announcement": announcement}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/announcements")
async def get_announcements(current_user: TokenData = Depends(get_current_user)):
    try:
        audience_filter = ["ALL"]
        if current_user.role == "TEACHER":
            audience_filter.append("TEACHERS")
        elif current_user.role == "STUDENT":
            audience_filter.append("STUDENTS")

        return await db.announcement.find_many(
            where={"targetAudience": {"in": audience_filter}},
            order={"createdAt": "desc"}
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# --- Homework Router ---

@router.post("/homework", status_code=201)
async def create_homework(payload: HomeworkSchema, current_user: TokenData = Depends(require_roles(["TEACHER", "ADMIN"]))):
    try:
        due = datetime.fromisoformat(payload.dueDate.replace("Z", "+00:00"))
        homework = await db.homework.create(
            data={
                "title": payload.title,
                "description": payload.description,
                "dueDate": due,
                "subject": payload.subject,
                "classSectionId": payload.classSectionId
            }
        )
        return {"message": "Homework assigned successfully", "homework": homework}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/homework")
async def get_homework(current_user: TokenData = Depends(get_current_user)):
    try:
        if current_user.role == "STUDENT":
            student = await db.studentprofile.find_unique(where={"userId": current_user.id})
            if not student or not student.classSectionId:
                return []
            return await db.homework.find_many(
                where={"classSectionId": student.classSectionId},
                order={"dueDate": "asc"}
            )
        
        # Admin or Teacher
        return await db.homework.find_many(order={"dueDate": "asc"})
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# --- Leave Requests Router ---

@router.post("/leaves", status_code=201)
async def apply_leave(payload: LeaveRequestSchema, current_user: TokenData = Depends(get_current_user)):
    try:
        start = datetime.fromisoformat(payload.startDate.replace("Z", "+00:00"))
        end = datetime.fromisoformat(payload.endDate.replace("Z", "+00:00"))
        
        request = await db.leaverequest.create(
            data={
                "userId": current_user.id,
                "startDate": start,
                "endDate": end,
                "reason": payload.reason,
                "status": "PENDING"
            }
        )
        return {"message": "Leave request submitted successfully", "request": request}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/leaves")
async def list_leaves(current_user: TokenData = Depends(get_current_user)):
    try:
        if current_user.role == "ADMIN":
            # Returns all leaves with user details
            leaves = await db.leaverequest.find_many(
                include={"user": {"include": {"studentProfile": True, "teacherProfile": True}}},
                order={"createdAt": "desc"}
            )
            
            output = []
            for l in leaves:
                name = "Admin"
                role = l.user.role
                if l.user.studentProfile:
                    name = l.user.studentProfile.name
                elif l.user.teacherProfile:
                    name = l.user.teacherProfile.name
                
                output.append({
                    "id": l.id,
                    "name": name,
                    "role": role,
                    "reason": l.reason,
                    "startDate": l.startDate.isoformat(),
                    "endDate": l.endDate.isoformat(),
                    "status": l.status,
                    "createdAt": l.createdAt.isoformat()
                })
            return output
            
        # Teachers and Students get their own requests
        return await db.leaverequest.find_many(
            where={"userId": current_user.id},
            order={"createdAt": "desc"}
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.put("/leaves/{id}")
async def approve_leave(id: str, payload: LeaveApprovalSchema, current_user: TokenData = Depends(require_roles(["ADMIN"]))):
    try:
        updated = await db.leaverequest.update(
            where={"id": id},
            data={"status": payload.status} // APPROVED or REJECTED
        )
        return {"message": f"Leave status updated to {payload.status}", "request": updated}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# --- Fee / Billing Router ---

@router.get("/fees")
async def get_fees(current_user: TokenData = Depends(get_current_user)):
    try:
        if current_user.role == "ADMIN":
            records = await db.feerecord.find_many(
                include={"student": True},
                order={"dueDate": "asc"}
            )
            return [
                {
                    "id": r.id,
                    "studentName": r.student.name,
                    "title": r.title,
                    "amount": r.amount,
                    "status": r.status,
                    "dueDate": r.dueDate.isoformat(),
                    "paymentDate": r.paymentDate.isoformat() if r.paymentDate else None
                } for r in records
            ]
        elif current_user.role == "STUDENT":
            student = await db.studentprofile.find_unique(where={"userId": current_user.id})
            if not student:
                return []
            return await db.feerecord.find_many(
                where={"studentId": student.id},
                order={"dueDate": "asc"}
            )
        return []
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.put("/fees/{id}")
async def mark_fee_paid(id: str, payload: FeeStatusUpdateSchema, current_user: TokenData = Depends(require_roles(["ADMIN"]))):
    try:
        p_date = datetime.utcnow() if payload.status == "PAID" else None
        updated = await db.feerecord.update(
            where={"id": id},
            data={
                "status": payload.status,
                "paymentDate": p_date
            }
        )
        return {"message": "Invoice payment status updated", "invoice": updated}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# --- Class & Section CRUD ---

@router.get("/classes")
async def list_classes(current_user: TokenData = Depends(get_current_user)):
    try:
        return await db.classsection.find_many(order={"className": "asc"})
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/classes", status_code=201)
async def create_class(className: str, sectionName: str, current_user: TokenData = Depends(require_roles(["ADMIN"]))):
    try:
        existing = await db.classsection.find_first(
            where={"className": className, "sectionName": sectionName}
        )
        if existing:
            return existing
        return await db.classsection.create(
            data={"className": className, "sectionName": sectionName}
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# --- Academic Gradebook & Results ---

@router.post("/grades", status_code=201)
async def add_grade(payload: GradeSchema, current_user: TokenData = Depends(require_roles(["TEACHER", "ADMIN"]))):
    try:
        grade = await db.grade.create(
            data={
                "studentId": payload.studentId,
                "subject": payload.subject,
                "examName": payload.examName or "Class Assignment",
                "score": float(payload.score),
                "maxScore": float(payload.maxScore) if payload.maxScore else 100.0,
                "comments": payload.comments
            }
        )
        return {"message": "Grade logged successfully", "grade": grade}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error logging grade: {str(e)}")

@router.post("/attendance")
async def record_attendance(payload: AttendanceSchema, current_user: TokenData = Depends(require_roles(["TEACHER", "ADMIN"]))):
    try:
        if payload.date:
            att_date = datetime.fromisoformat(payload.date.replace("Z", "+00:00"))
        else:
            att_date = datetime.utcnow()
        att_date = att_date.replace(hour=0, minute=0, second=0, microsecond=0)

        existing = await db.attendance.find_first(
            where={"studentId": payload.studentId, "date": att_date}
        )

        if existing:
            attendance = await db.attendance.update(
                where={"id": existing.id},
                data={"status": payload.status}
            )
        else:
            attendance = await db.attendance.create(
                data={
                    "studentId": payload.studentId,
                    "status": payload.status,
                    "date": att_date
                }
            )
        return {"message": "Attendance recorded successfully", "attendance": attendance}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/ai/quiz", status_code=201)
async def generate_quiz(payload: QuizRequest, current_user: TokenData = Depends(get_current_user)):
    try:
        questions = await AiService.generate_quiz(payload.subject, payload.topic)
        quiz = await db.generatedquiz.create(
            data={
                "creatorId": current_user.id,
                "creatorRole": current_user.role,
                "subject": payload.subject,
                "topic": payload.topic,
                "questionsJson": json.dumps(questions)
            }
        )
        return {
            "id": quiz.id,
            "subject": quiz.subject,
            "topic": quiz.topic,
            "questions": questions
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/ai/lesson")
async def generate_lesson(payload: LessonRequest, current_user: TokenData = Depends(require_roles(["TEACHER", "ADMIN"]))):
    try:
        plan = await AiService.generate_lesson_plan(payload.subject, payload.topic, payload.grade)
        return plan
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/students")
async def list_students(current_user: TokenData = Depends(require_roles(["ADMIN", "TEACHER"]))):
    try:
        students = await db.studentprofile.find_many(
            include={"user": True, "classSection": True}
        )
        return [
            {
                "id": s.id,
                "name": s.name,
                "gradeClass": f"{s.classSection.className}-{s.classSection.sectionName}" if s.classSection else "Unassigned",
                "parentsEmail": s.parentsEmail,
                "email": s.user.email if s.user else None
            } for s in students
        ]
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
