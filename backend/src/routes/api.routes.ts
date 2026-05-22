import { Router } from 'express';
import { AuthController } from '../controllers/auth.controller';
import { DashboardController } from '../controllers/dashboard.controller';
import { authenticateToken, requireRole } from '../middlewares/auth.middleware';

const router = Router();

// Public Authentication Routes
router.post('/auth/register', AuthController.register);
router.post('/auth/login', AuthController.login);

// Protected General Routes
router.get('/dashboard', authenticateToken as any, DashboardController.getDashboardInfo as any);
router.post('/ai/quiz', authenticateToken as any, DashboardController.generateQuiz as any);

// Teacher-Specific Actions
router.post('/grades', authenticateToken as any, requireRole(['TEACHER', 'ADMIN']) as any, DashboardController.addGrade as any);
router.post('/attendance', authenticateToken as any, requireRole(['TEACHER', 'ADMIN']) as any, DashboardController.recordAttendance as any);
router.post('/ai/lesson', authenticateToken as any, requireRole(['TEACHER', 'ADMIN']) as any, DashboardController.generateLessonPlan as any);

// Admin / Teacher Actions
router.get('/students', authenticateToken as any, requireRole(['ADMIN', 'TEACHER']) as any, DashboardController.listStudents as any);

export default router;
