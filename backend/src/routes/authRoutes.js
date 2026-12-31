import { Router } from 'express';
import { login, session, me, logout } from '../controllers/authController.js';
import { requireAuth, optionalAuth } from '../middleware/authMiddleware.js';
import { authRateLimiter } from '../middleware/rateLimiter.js';

const router = Router();

// Public login endpoint with rate limiting
router.post('/login', authRateLimiter, login);

// Non-throwing session check (returns 200 { authenticated: false } when signed out)
router.get('/session', optionalAuth, session);

// Protected session check
router.get('/me', requireAuth, me);

// Logout endpoint (clears cookie & token regardless of expiration)
router.post('/logout', logout);

export default router;
