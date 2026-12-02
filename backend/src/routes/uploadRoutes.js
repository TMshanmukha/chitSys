import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/authMiddleware.js';
import { sensitiveActionRateLimiter } from '../middleware/rateLimiter.js';
import { uploadPhoto } from '../controllers/uploadController.js';
import pool from '../config/db.js';

const MAX_PHOTO_BYTES = 5 * 1024 * 1024; // 5 MB

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: MAX_PHOTO_BYTES,
    files: 1,
  },
});

const photoFieldsMiddleware = upload.fields([
  { name: 'photo', maxCount: 1 },
  { name: 'file', maxCount: 1 },
  { name: 'image', maxCount: 1 },
]);

function handlePhotoUploadMiddleware(req, res, next) {
  // Skip multer if client sent JSON base64 dataUrl instead of multipart/form-data
  const ct = String(req.headers['content-type'] || '').toLowerCase();
  if (!ct.includes('multipart/form-data')) {
    return next();
  }

  photoFieldsMiddleware(req, res, (err) => {
    if (!err) return next();
    if (err instanceof multer.MulterError) {
      const status = err.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      const message =
        err.code === 'LIMIT_FILE_SIZE'
          ? 'Image exceeds 5 MB maximum upload size.'
          : `Upload error: ${err.message}`;
      return res.status(status).json({ success: false, code: err.code, message });
    }
    return res.status(400).json({
      success: false,
      message: err.message || 'Invalid multipart image upload.',
    });
  });
}

async function rejectReadOnlyViewer(req, res, next) {
  try {
    if (req.user?.role === 'COLLECTION_AGENT' && String(req.user?.assigned_business || '').toUpperCase() === 'INTEREST') {
      const [[p]] = await pool.query('SELECT role FROM interest_user_profiles WHERE user_id = ? LIMIT 1', [req.user.id]);
      if (p?.role === 'VIEWER') {
        return res.status(403).json({ success: false, message: 'Viewer accounts cannot upload files.' });
      }
    }
    return next();
  } catch (err) {
    return next(err);
  }
}

const router = Router();

router.use(requireAuth);
router.post('/photo', sensitiveActionRateLimiter, rejectReadOnlyViewer, handlePhotoUploadMiddleware, uploadPhoto);

export default router;
