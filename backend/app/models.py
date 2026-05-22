from pydantic import BaseModel, EmailStr
from typing import Optional

# --- Authentication schemas ---
class RegisterSchema(BaseModel):
    email: EmailStr
    password: str
    role: str  # 'ADMIN', 'TEACHER', 'STUDENT'
    name: str
    classSectionId: Optional[str] = None # Option to link existing ClassSection
    gradeClass: Optional[str] = "Grade 10" # Option to create if not exists
    sectionName: Optional[str] = "A"
    parentsEmail: Optional[str] = None
    subject: Optional[str] = "Mathematics"

class LoginSchema(BaseModel):
    email: EmailStr
    password: str

# --- Academic / School schemas ---
class GradeSchema(BaseModel):
    studentId: str
    subject: str
    examName: Optional[str] = "Class Assignment"
    score: float
    maxScore: Optional[float] = 100.0
    comments: Optional[str] = None

class AttendanceSchema(BaseModel):
    studentId: str
    status: str  # 'PRESENT', 'ABSENT', 'LATE'
    date: Optional[str] = None

class AnnouncementSchema(BaseModel):
    title: str
    content: str
    targetAudience: Optional[str] = "ALL"  # "ALL", "TEACHERS", "STUDENTS"

class HomeworkSchema(BaseModel):
    title: str
    description: str
    dueDate: str  # ISO string date
    subject: str
    classSectionId: str

class FeeStatusUpdateSchema(BaseModel):
    status: str  # 'PAID', 'PENDING', 'OVERDUE'

class LeaveRequestSchema(BaseModel):
    startDate: str  # ISO date string
    endDate: str    # ISO date string
    reason: str

class LeaveApprovalSchema(BaseModel):
    status: str  # 'APPROVED', 'REJECTED'

# --- AI Integration schemas ---
class QuizRequest(BaseModel):
    subject: str
    topic: str

class LessonRequest(BaseModel):
    subject: str
    topic: str
    grade: Optional[str] = "Middle School"
