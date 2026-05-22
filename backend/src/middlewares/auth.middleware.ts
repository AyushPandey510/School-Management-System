import { Request, Response, NextFunction } from 'express';
import jwt from 'jsonwebtoken';

export interface AuthenticatedRequest extends Request {
  user?: {
    id: string;
    email: string;
    role: 'ADMIN' | 'TEACHER' | 'STUDENT';
  };
}

export const authenticateToken = (req: AuthenticatedRequest, res: Response, next: NextFunction): void => {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1]; // Bearer <token>

  if (!token) {
    res.status(401).json({ message: 'Access Token Required' });
    return;
  }

  const secret = process.env.JWT_SECRET || 'edupulse_jwt_secret_secure_key_12345';

  jwt.verify(token, secret, (err, decoded) => {
    if (err) {
      res.status(403).json({ message: 'Invalid or Expired Token' });
      return;
    }

    req.user = decoded as AuthenticatedRequest['user'];
    next();
  });
};

export const requireRole = (roles: Array<'ADMIN' | 'TEACHER' | 'STUDENT'>) => {
  return (req: AuthenticatedRequest, res: Response, next: NextFunction): void => {
    if (!req.user) {
      res.status(401).json({ message: 'Unauthorized' });
      return;
    }

    if (!roles.includes(req.user.role)) {
      res.status(403).json({ message: 'Access Denied: Insufficient Permissions' });
      return;
    }

    next();
  };
};
