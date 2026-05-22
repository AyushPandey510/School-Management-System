import { Response } from 'express';
import { AuthenticatedRequest } from '../middlewares/auth.middleware';
import prisma from '../prisma';
import { AiService } from '../services/ai.service';

export class DashboardController {
  
  /**
   * Fetches appropriate dashboard metrics based on the authenticated user role.
   */
  static async getDashboardInfo(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const user = req.user;
      if (!user) {
        res.status(401).json({ message: 'Unauthorized' });
        return;
      }

      if (user.role === 'ADMIN') {
        const studentCount = await prisma.studentProfile.count();
        const teacherCount = await prisma.teacherProfile.count();
        const totalAttendances = await prisma.attendance.count();
        const presentAttendances = await prisma.attendance.count({ where: { status: 'PRESENT' } });
        
        const attendanceRate = totalAttendances > 0 
          ? Math.round((presentAttendances / totalAttendances) * 100) 
          : 100;

        const grades = await prisma.grade.findMany();
        const averageGrade = grades.length > 0 
          ? Number((grades.reduce((sum, g) => sum + (g.score / g.maxScore) * 100, 0) / grades.length).toFixed(1))
          : 0;

        res.json({
          role: 'ADMIN',
          stats: {
            totalStudents: studentCount,
            totalTeachers: teacherCount,
            attendanceRate,
            averageGrade
          }
        });
        return;
      } 
      
      if (user.role === 'TEACHER') {
        const teacherProfile = await prisma.teacherProfile.findUnique({
          where: { userId: user.id }
        });

        if (!teacherProfile) {
          res.status(404).json({ message: 'Teacher profile not found' });
          return;
        }

        // Fetch all students for the teacher's overview
        const students = await prisma.studentProfile.findMany({
          include: {
            grades: {
              where: { subject: teacherProfile.subject }
            },
            attendances: true
          }
        });

        const studentsWithStats = students.map(s => {
          const studentGrades = s.grades;
          const avgScore = studentGrades.length > 0
            ? Number((studentGrades.reduce((sum, g) => sum + (g.score / g.maxScore) * 100, 0) / studentGrades.length).toFixed(1))
            : 0;
          
          const totalAtt = s.attendances.length;
          const presentAtt = s.attendances.filter(a => a.status === 'PRESENT').length;
          const attRate = totalAtt > 0 ? Math.round((presentAtt / totalAtt) * 100) : 100;

          return {
            id: s.id,
            name: s.name,
            gradeClass: s.gradeClass,
            averageScore: avgScore,
            attendanceRate: attRate
          };
        });

        res.json({
          role: 'TEACHER',
          profile: teacherProfile,
          students: studentsWithStats
        });
        return;
      }

      if (user.role === 'STUDENT') {
        const studentProfile = await prisma.studentProfile.findUnique({
          where: { userId: user.id },
          include: {
            grades: true,
            attendances: true
          }
        });

        if (!studentProfile) {
          res.status(404).json({ message: 'Student profile not found' });
          return;
        }

        // Calculate attendance rate
        const totalAtt = studentProfile.attendances.length;
        const presentAtt = studentProfile.attendances.filter(a => a.status === 'PRESENT').length;
        const attendanceRate = totalAtt > 0 ? Math.round((presentAtt / totalAtt) * 100) : 100;

        // Fetch or Generate AI Insights based on grades & attendance
        let aiInsights = "Not enough academic data to generate performance insights. Log at least one grade and attend class to let your AI Buddy evaluate.";
        if (studentProfile.grades.length > 0) {
          aiInsights = await AiService.generatePerformanceInsights(
            studentProfile.name,
            studentProfile.grades,
            attendanceRate
          );
        }

        res.json({
          role: 'STUDENT',
          profile: {
            id: studentProfile.id,
            name: studentProfile.name,
            gradeClass: studentProfile.gradeClass,
            parentsEmail: studentProfile.parentsEmail
          },
          grades: studentProfile.grades,
          attendanceRate,
          aiInsights
        });
        return;
      }

      res.status(400).json({ message: 'Invalid User Role' });
    } catch (error) {
      console.error('Dashboard Info Error:', error);
      res.status(500).json({ message: 'Error retrieving dashboard analytics', error });
    }
  }

  /**
   * Log grades for a student.
   */
  static async addGrade(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const { studentId, subject, score, maxScore, comments } = req.body;

      if (!studentId || !subject || score === undefined) {
        res.status(400).json({ message: 'StudentId, subject, and score are required' });
        return;
      }

      const grade = await prisma.grade.create({
        data: {
          studentId,
          subject,
          score: Number(score),
          maxScore: maxScore ? Number(maxScore) : 100,
          comments
        }
      });

      res.status(201).json({ message: 'Grade logged successfully', grade });
    } catch (error) {
      console.error('Log Grade Error:', error);
      res.status(500).json({ message: 'Error logging grade', error });
    }
  }

  /**
   * Log attendance for a student.
   */
  static async recordAttendance(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const { studentId, status, date } = req.body;

      if (!studentId || !status) {
        res.status(400).json({ message: 'StudentId and status are required' });
        return;
      }

      const attDate = date ? new Date(date) : new Date();
      // Set to midnight to avoid duplicate logs on same day
      attDate.setHours(0, 0, 0, 0);

      const attendance = await prisma.attendance.upsert({
        where: {
          studentId_date: {
            studentId,
            date: attDate
          }
        },
        update: {
          status
        },
        create: {
          studentId,
          status,
          date: attDate
        }
      });

      res.json({ message: 'Attendance recorded successfully', attendance });
    } catch (error) {
      console.error('Log Attendance Error:', error);
      res.status(500).json({ message: 'Error logging attendance', error });
    }
  }

  /**
   * AI generated Quiz.
   */
  static async generateQuiz(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const { subject, topic } = req.body;
      if (!subject || !topic) {
        res.status(400).json({ message: 'Subject and topic are required' });
        return;
      }

      const questions = await AiService.generateQuiz(subject, topic);
      
      const quiz = await prisma.generatedQuiz.create({
        data: {
          creatorId: req.user?.id || 'anonymous',
          creatorRole: req.user?.role || 'STUDENT',
          subject,
          topic,
          questionsJson: JSON.stringify(questions)
        }
      });

      res.status(201).json({
        id: quiz.id,
        subject: quiz.subject,
        topic: quiz.topic,
        questions
      });
    } catch (error) {
      console.error('AI Quiz Generation Error:', error);
      res.status(500).json({ message: 'Error generating AI quiz', error });
    }
  }

  /**
   * AI generated Lesson Plan.
   */
  static async generateLessonPlan(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const { subject, topic, grade } = req.body;
      if (!subject || !topic) {
        res.status(400).json({ message: 'Subject and topic are required' });
        return;
      }

      const plan = await AiService.generateLessonPlan(subject, topic, grade || 'Middle School');
      res.json(plan);
    } catch (error) {
      console.error('AI Lesson Plan Generation Error:', error);
      res.status(500).json({ message: 'Error generating AI lesson plan', error });
    }
  }

  /**
   * Admin: Get all students in system.
   */
  static async listStudents(req: AuthenticatedRequest, res: Response): Promise<void> {
    try {
      const students = await prisma.studentProfile.findMany({
        include: {
          user: {
            select: { email: true }
          }
        }
      });
      res.json(students);
    } catch (error) {
      res.status(500).json({ message: 'Error listing students', error });
    }
  }
}
