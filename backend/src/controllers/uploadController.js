import { logger } from '../utils/logger.js';
import {
  isCloudinaryConfigured,
  uploadImageBuffer,
} from '../services/cloudinaryService.js';

const DATA_URL_RE = /^data:image\/(jpeg|jpg|png|webp);base64,([A-Za-z0-9+/=\s]+)$/i;

/**
 * Extracts raw image bytes either from multer's uploaded file or from a JSON data URL.
 */
function extractUploadBuffer(req) {
  const file =
    req.file ||
    req.files?.photo?.[0] ||
    req.files?.file?.[0] ||
    req.files?.image?.[0] ||
    (Array.isArray(req.files) ? req.files[0] : null);

  if (file?.buffer?.length) {
    return file.buffer;
  }

  const rawDataUrl = req.body?.dataUrl || req.body?.photo_url || req.body?.image;
  if (typeof rawDataUrl === 'string') {
    const match = rawDataUrl.trim().match(DATA_URL_RE);
    if (match) {
      return Buffer.from(match[2].replace(/\s+/g, ''), 'base64');
    }
  }

  return null;
}

/**
 * Controller: Upload a profile/customer photo to Cloudinary and return its CDN URL.
 */
export async function uploadPhoto(req, res) {
  try {
    const buffer = extractUploadBuffer(req);
    if (!buffer || buffer.length === 0) {
      return res.status(400).json({
        success: false,
        message: 'No photo file provided. Please select a JPEG, PNG, or WebP image.',
      });
    }

    if (!isCloudinaryConfigured()) {
      logger.warn('Photo upload rejected because Cloudinary env vars are not configured.');
      return res.status(503).json({
        success: false,
        code: 'CLOUDINARY_NOT_CONFIGURED',
        message:
          'Cloud image storage (Cloudinary) is not configured on the server yet. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.',
      });
    }

    const folderInput = req.body?.folder;
    const safeFolder =
      typeof folderInput === 'string' && /^[a-zA-Z0-9/_-]{2,64}$/.test(folderInput.trim())
        ? folderInput.trim()
        : undefined;

    const uploaded = await uploadImageBuffer(buffer, { folder: safeFolder });

    return res.status(201).json({
      success: true,
      url: uploaded.url,
      photo_url: uploaded.url,
      data: uploaded,
    });
  } catch (err) {
    logger.error('uploadPhoto error:', { message: err.message, code: err.code });
    const status = err.statusCode || 500;
    return res.status(status).json({
      success: false,
      code: err.code,
      message: err.message || 'Failed to upload image to cloud storage.',
    });
  }
}
