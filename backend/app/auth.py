import os
from datetime import datetime, timedelta
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from jose import JWTError, jwt
import bcrypt
from pydantic import BaseModel, EmailStr
from app.database import db

router = APIRouter(prefix="/auth", tags=["Authentication"])

security = HTTPBearer()

# Configuration
JWT_SECRET = os.getenv("JWT_SECRET", "edupulse_jwt_secret_secure_key_12345")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_DAYS = 30

# --- Pydantic Data Validation schemas ---
class RegisterSchema(BaseModel):
    email: EmailStr
    password: str
    role: str  # 'ADMIN', 'TEACHER', 'STUDENT'
    name: str
    gradeClass: Optional[str] = "Grade 1"
    parentsEmail: Optional[str] = None
    subject: Optional[str] = "General"

class LoginSchema(BaseModel):
    email: EmailStr
    password: str

class TokenData(BaseModel):
    id: str
    email: str
    role: str

# --- Security Helpers ---
def hash_password(password: str) -> str:
    pwd_bytes = password.encode('utf-8')
    salt = bcrypt.gensalt()
    return bcrypt.hashpw(pwd_bytes, salt).decode('utf-8')

def verify_password(plain_password: str, hashed_password: str) -> bool:
    try:
        return bcrypt.checkpw(plain_password.encode('utf-8'), hashed_password.encode('utf-8'))
    except Exception:
        return False

def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.utcnow() + expires_delta
    else:
        expire = datetime.utcnow() + timedelta(days=ACCESS_TOKEN_EXPIRE_DAYS)
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, JWT_SECRET, algorithm=ALGORITHM)
    return encoded_jwt

async def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)) -> TokenData:
    token = credentials.credentials
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=[ALGORITHM])
        user_id: str = payload.get("id")
        email: str = payload.get("email")
        role: str = payload.get("role")
        if user_id is None or email is None or role is None:
            raise credentials_exception
        return TokenData(id=user_id, email=email, role=role)
    except JWTError:
        raise credentials_exception

def require_roles(allowed_roles: list[str]):
    async def role_checker(current_user: TokenData = Depends(get_current_user)) -> TokenData:
        if current_user.role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Access Denied: Insufficient Permissions"
            )
        return current_user
    return role_checker

# --- API Endpoints ---
@router.post("/register", status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterSchema):
    # Verify user doesn't already exist
    existing_user = await db.user.find_unique(where={"email": payload.email})
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="User with this email already exists"
        )

    # Hash Password
    hashed_pwd = hash_password(payload.password)
    
    try:
        # Create user
        user = await db.user.create(
            data={
                "email": payload.email,
                "password": hashed_pwd,
                "role": payload.role,
            }
        )

        profile = None
        # Create role-specific profiles
        if payload.role == "STUDENT":
            profile = await db.studentprofile.create(
                data={
                    "name": payload.name,
                    "gradeClass": payload.gradeClass or "Grade 1",
                    "parentsEmail": payload.parentsEmail,
                    "userId": user.id
                }
            )
        elif payload.role == "TEACHER":
            profile = await db.teacherprofile.create(
                data={
                    "name": payload.name,
                    "subject": payload.subject or "General",
                    "userId": user.id
                }
            )

        return {
            "message": "User registered successfully",
            "userId": user.id,
            "role": user.role,
            "profile": profile
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Internal Server Error during registration: {str(e)}"
        )

@router.post("/login")
async def login(payload: LoginSchema):
    # Find user
    user = await db.user.find_unique(
        where={"email": payload.email},
        include={"studentProfile": True, "teacherProfile": True}
    )
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )

    # Verify password
    if not verify_password(payload.password, user.password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password"
        )

    # Generate Access Token
    token = create_access_token(data={"id": user.id, "email": user.email, "role": user.role})

    # Prepare profile output
    profile = None
    if user.role == "STUDENT":
        profile = user.studentProfile
    elif user.role == "TEACHER":
        profile = user.teacherProfile

    return {
        "message": "Login successful",
        "token": token,
        "user": {
            "id": user.id,
            "email": user.email,
            "role": user.role
        },
        "profile": profile
    }
