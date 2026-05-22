import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import apiRoutes from './routes/api.routes';
import prisma from './prisma';
import bcrypt from 'bcryptjs';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json());

// API Base Routing
app.use('/api', apiRoutes);

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date() });
});

// Auto-Seeding Script to populate initial mock data if database is empty
const seedDatabaseIfNeeded = async () => {
  try {
    const userCount = await prisma.user.count();
    if (userCount > 0) {
      console.log('Database already populated. Skipping auto-seed.');
      return;
    }

    console.log('Seeding initial school data...');
    const hashedPassword = await bcrypt.hash('password123', 10);

    // 1. Create Users & Profiles
    // Admin
    const admin = await prisma.user.create({
      data: {
        email: 'admin@edupulse.com',
        password: hashedPassword,
        role: 'ADMIN',
      }
    });

    // Teacher
    const teacherUser = await prisma.user.create({
      data: {
        email: 'teacher@edupulse.com',
        password: hashedPassword,
        role: 'TEACHER',
      }
    });
    const teacherProfile = await prisma.teacherProfile.create({
      data: {
        name: 'Dr. Sarah Connor',
        subject: 'Mathematics',
        userId: teacherUser.id
      }
    });

    // Student
    const studentUser = await prisma.user.create({
      data: {
        email: 'student@edupulse.com',
        password: hashedPassword,
        role: 'STUDENT',
      }
    });
    const studentProfile = await prisma.studentProfile.create({
      data: {
        name: 'John Connor',
        gradeClass: 'Grade 10-A',
        parentsEmail: 'sarah.parent@example.com',
        userId: studentUser.id
      }
    });

    // 2. Add Grades for the student
    await prisma.grade.createMany({
      data: [
        {
          studentId: studentProfile.id,
          subject: 'Mathematics',
          score: 88,
          maxScore: 100,
          comments: 'Excellent logic and fast problem solving.'
        },
        {
          studentId: studentProfile.id,
          subject: 'Science',
          score: 92,
          maxScore: 100,
          comments: 'High understanding of experimental chemistry.'
        },
        {
          studentId: studentProfile.id,
          subject: 'History',
          score: 74,
          maxScore: 100,
          comments: 'Needs to study dates and chronological events more carefully.'
        }
      ]
    });

    // 3. Add Attendance
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    
    const yesterday = new Date();
    yesterday.setDate(yesterday.getDate() - 1);
    yesterday.setHours(0, 0, 0, 0);

    const dayBefore = new Date();
    dayBefore.setDate(dayBefore.getDate() - 2);
    dayBefore.setHours(0, 0, 0, 0);

    await prisma.attendance.createMany({
      data: [
        { studentId: studentProfile.id, date: today, status: 'PRESENT' },
        { studentId: studentProfile.id, date: yesterday, status: 'PRESENT' },
        { studentId: studentProfile.id, date: dayBefore, status: 'LATE' }
      ]
    });

    console.log('Database auto-seeded successfully!');
    console.log('Default credentials:');
    console.log('- Admin: admin@edupulse.com / password123');
    console.log('- Teacher: teacher@edupulse.com / password123');
    console.log('- Student: student@edupulse.com / password123');
  } catch (error) {
    console.warn('Could not auto-seed database. (PostgreSQL database may not be connected yet. Setup your DATABASE_URL in .env to connect):', error);
  }
};

// Start the Express server
app.listen(PORT, async () => {
  console.log(`EduPulse AI Backend Server listening at http://localhost:${PORT}`);
  await seedDatabaseIfNeeded();
});
