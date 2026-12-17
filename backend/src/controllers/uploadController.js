import { logger } from '../utils/logger.js';
import {
  isCloudinaryConfigured,
  resolveCloudinaryFolder,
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
      logger.warn(
        'Photo upload rejected because Cloudinary env vars are not configured. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET (or CLOUDINARY_URL).'
      );
      return res.status(503).json({
        success: false,
        code: 'CLOUDINARY_NOT_CONFIGURED',
        message: 'Photo upload is temporarily unavailable. Please try again later or save without a photo.',
      });
    }

    const safeFolder = resolveCloudinaryFolder({
      folder: req.body?.folder,
      business: req.body?.business,
      category: req.body?.category,
    });

    const uploaded = await uploadImageBuffer(buffer, { folder: safeFolder });

    return res.status(201).json({
      success: true,
      url: uploaded.url,
      photo_url: uploaded.url,
      data: uploaded,
    });
  } catch (err) {
    const rawMsg = err?.message || '';
    const httpCode = err?.http_code || err?.statusCode || 500;
    logger.error('uploadPhoto error:', { message: rawMsg, code: err?.code, http_code: httpCode });
    const isProviderAuthError = httpCode === 401 || /invalid signature|api_key|api secret/i.test(rawMsg);
    const status = isProviderAuthError ? 503 : (err?.statusCode || 500);
    return res.status(status).json({
      success: false,
      code: isProviderAuthError ? 'CLOUDINARY_AUTH_ERROR' : err?.code,
      message: isProviderAuthError
        ? 'Photo upload is temporarily unavailable. Please try again later or save without a photo.'
        : (rawMsg || 'Failed to upload image. Please try again.'),
    });
  }
}
