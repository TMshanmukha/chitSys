import express from 'express';
import { requireAuth } from '../middleware/authMiddleware.js';
import { userResponseCache } from '../middleware/responseCache.js';
import {
  getNotifications,
  markAsRead,
  markAllAsRead,
  clearAll,
  deleteNotification,
} from '../controllers/notificationController.js';

const router = express.Router();

// All notification routes require authentication
router.use(requireAuth);
router.use(userResponseCache(10000));

router.get('/', getNotifications);
router.patch('/mark-all-read', markAllAsRead);
router.delete('/clear-all', clearAll);
router.patch('/:id/read', markAsRead);
router.delete('/:id', deleteNotification);

export default router;
