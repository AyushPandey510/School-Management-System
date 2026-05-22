import os
from datetime import datetime, timedelta
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.database import connect_db, disconnect_db, db
from app.auth import router as auth_router, hash_password
from app.dashboard import router as dashboard_router

app = FastAPI(
    title="EduPulse AI Suite",
    description="Python FastAPI backend integrated with Prisma and PostgreSQL supporting 9 school suite features",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.on_event("startup")
async def startup():
    await connect_db()
    await seed_database_if_needed()

@app.on_event("shutdown")
async def shutdown():
    await disconnect_db()

# Mount API Routers
app.include_router(auth_router, prefix="/api")
app.include_router(dashboard_router, prefix="/api")

@app.get("/health")
def health_check():
    return {"status": "healthy", "timestamp": datetime.utcnow().isoformat()}

# --- Database Auto-Seeding utility ---
async def seed_database_if_needed():
    try:
        user_count = await db.user.count()
        if user_count > 0:
            print("Database already populated. Skipping database auto-seed.")
            return

        print("Seeding comprehensive school database profiles...")
        hashed_pwd = hash_password("password123")

        # 1. Create Default Class & Sections
        grade10a = await db.classsection.create(
            data={
                "className": "Grade 10",
                "sectionName": "A"
            }
        )
        print("Created ClassSection: Grade 10-A")

        # 2. Create Users & Profiles
        # Admin
        admin_user = await db.user.create(
            data={
                "email": "admin@edupulse.com",
                "password": hashed_pwd,
                "role": "ADMIN"
            }
        )

        # Teacher
        teacher_user = await db.user.create(
            data={
                "email": "teacher@edupulse.com",
                "password": hashed_pwd,
                "role": "TEACHER"
            }
        )
        teacher_profile = await db.teacherprofile.create(
            data={
                "name": "Dr. Sarah Connor",
                "subject": "Mathematics",
                "userId": teacher_user.id
            }
        )

        # Student
        student_user = await db.user.create(
            data={
                "email": "student@edupulse.com",
                "password": hashed_pwd,
                "role": "STUDENT"
            }
        )
        student_profile = await db.studentprofile.create(
            data={
                "name": "John Connor",
                "parentsEmail": "sarah.parent@example.com",
                "userId": student_user.id,
                "classSectionId": grade10a.id
            }
        )

        # 3. Create Timetable (Class Schedules)
        await db.classschedule.create(
            data={
                "classSectionId": grade10a.id,
                "teacherId": teacher_profile.id,
                "subject": "Mathematics",
                "dayOfWeek": "Monday",
                "startTime": "09:00",
                "endTime": "09:45",
                "roomName": "Room 102"
            }
        )
        await db.classschedule.create(
            data={
                "classSectionId": grade10a.id,
                "teacherId": teacher_profile.id,
                "subject": "Mathematics",
                "dayOfWeek": "Wednesday",
                "startTime": "10:30",
                "endTime": "11:15",
                "roomName": "Room 102"
            }
        )
        await db.classschedule.create(
            data={
                "classSectionId": grade10a.id,
                "teacherId": teacher_profile.id,
                "subject": "Mathematics",
                "dayOfWeek": "Friday",
                "startTime": "11:30",
                "endTime": "12:15",
                "roomName": "Room 102"
            }
        )

        # 4. Create Announcements
        await db.announcement.create(
            data={
                "title": "Welcome to EduPulse AI!",
                "content": "We have successfully rolled out the school management system suite featuring interactive generative learning tools.",
                "targetAudience": "ALL"
            }
        )
        await db.announcement.create(
            data={
                "title": "Mathematics Homework Assignment Notice",
                "content": "Please check your dashboards. A new homework assignment on quadratic systems has been posted.",
                "targetAudience": "STUDENTS"
            }
        )

        # 5. Create Homework Assignments
        today = datetime.utcnow()
        await db.homework.create(
            data={
                "title": "Quadratic Systems Worksheet",
                "description": "Complete all exercises detailing standard algebra formula layouts from Chapter 4 on paper.",
                "dueDate": today + timedelta(days=3),
                "subject": "Mathematics",
                "classSectionId": grade10a.id
            }
        )

        # 6. Create Fee Records
        await db.feerecord.create(
            data={
                "studentId": student_profile.id,
                "title": "Tuition Fees Term 1",
                "amount": 1500.0,
                "status": "PAID",
                "dueDate": today - timedelta(days=10),
                "paymentDate": today - timedelta(days=11)
            }
        )
        await db.feerecord.create(
            data={
                "studentId": student_profile.id,
                "title": "Technology & Laboratory Billing",
                "amount": 250.0,
                "status": "PENDING",
                "dueDate": today + timedelta(days=20)
            }
        )

        # 7. Create Leave Requests
        await db.leaverequest.create(
            data={
                "userId": student_user.id,
                "startDate": today + timedelta(days=5),
                "endDate": today + timedelta(days=6),
                "reason": "Family gathering out of state.",
                "status": "PENDING"
            }
        )

        # 8. Create Attendance
        today_midnight = today.replace(hour=0, minute=0, second=0, microsecond=0)
        yesterday = today_midnight - timedelta(days=1)
        
        await db.attendance.create(
            data={
                "studentId": student_profile.id,
                "date": today_midnight,
                "status": "PRESENT"
            }
        )
        await db.attendance.create(
            data={
                "studentId": student_profile.id,
                "date": yesterday,
                "status": "PRESENT"
            }
        )

        # 9. Create Grades
        await db.grade.create(
            data={
                "studentId": student_profile.id,
                "subject": "Mathematics",
                "examName": "Midterm Examination",
                "score": 85.0,
                "maxScore": 100.0,
                "comments": "Great progress shown in algebraic matrices."
            }
        )

        print("Comprehensive database auto-seeded successfully!")
        print("Default accounts created (Password: password123):")
        print(" - Admin: admin@edupulse.com")
        print(" - Teacher: teacher@edupulse.com")
        print(" - Student: student@edupulse.com")

    except Exception as e:
        print("Could not auto-seed database:", e)
