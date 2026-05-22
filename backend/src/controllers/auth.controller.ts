import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import prisma from '../prisma';

export class AuthController {
  static async register(req: Request, res: Response): Promise<void> {
    try {
      const { email, password, role, name, gradeClass, parentsEmail, subject } = req.body;

      if (!email || !password || !role || !name) {
        res.status(400).json({ message: 'Email, password, role, and name are required' });
        return;
      }

      // Check if user already exists
      const existingUser = await prisma.user.findUnique({ where: { email } });
      if (existingUser) {
        res.status(400).json({ message: 'User with this email already exists' });
        return;
      }

      // Hash password
      const hashedPassword = await bcrypt.hash(password, 10);

      // Create user and profile in a transaction
      const result = await prisma.$transaction(async (tx) => {
        const user = await tx.user.create({
          data: {
            email,
            password: hashedPassword,
            role,
          },
        });

        let profile = null;

        if (role === 'STUDENT') {
          profile = await tx.studentProfile.create({
            data: {
              name,
              gradeClass: gradeClass || 'Grade 1',
              parentsEmail: parentsEmail || null,
              userId: user.id,
            },
          });
        } else if (role === 'TEACHER') {
          profile = await tx.teacherProfile.create({
            data: {
              name,
              subject: subject || 'General',
              userId: user.id,
            },
          });
        }

        return { user, profile };
      });

      res.status(201).json({
        message: 'User registered successfully',
        userId: result.user.id,
        role: result.user.role,
        profile: result.profile,
      });
    } catch (error) {
      console.error('Registration Error:', error);
      res.status(500).json({ message: 'Internal Server Error during registration', error });
    }
  }

  static async login(req: Request, res: Response): Promise<void> {
    try {
      const { email, password } = req.body;

      if (!email || !password) {
        res.status(400).json({ message: 'Email and password are required' });
        return;
      }

      // Find user
      const user = await prisma.user.findUnique({
        where: { email },
        include: {
          studentProfile: true,
          teacherProfile: true,
        },
      });

      if (!user) {
        res.status(401).json({ message: 'Invalid email or password' });
        return;
      }

      // Verify password
      const isPasswordValid = await bcrypt.compare(password, user.password);
      if (!isPasswordValid) {
        res.status(401).json({ message: 'Invalid email or password' });
        return;
      }

      // Generate JWT Token
      const secret = process.env.JWT_SECRET || 'edupulse_jwt_secret_secure_key_12345';
      const token = jwt.sign(
        { id: user.id, email: user.email, role: user.role },
        secret,
        { expiresIn: '30d' }
      );

      // Extract details
      const profile = user.role === 'STUDENT' ? user.studentProfile : user.role === 'TEACHER' ? user.teacherProfile : null;

      res.json({
        message: 'Login successful',
        token,
        user: {
          id: user.id,
          email: user.email,
          role: user.role,
        },
        profile,
      });
    } catch (error) {
      console.error('Login Error:', error);
      res.status(500).json({ message: 'Internal Server Error during login', error });
    }
  }
}
