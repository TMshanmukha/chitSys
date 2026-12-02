import { v2 as cloudinary } from 'cloudinary';
import { env } from '../config/env.js';

let configuredSignature = '';

/**
 * Returns true when all three Cloudinary credentials are present in env.
 */
export function isCloudinaryConfigured() {
  return Boolean(
    env.CLOUDINARY_CLOUD_NAME &&
      env.CLOUDINARY_API_KEY &&
      env.CLOUDINARY_API_SECRET
  );
}

/**
 * Validates raw file bytes against JPEG, PNG, and WebP magic numbers so spoofed
 * extensions or non-image payloads cannot slip past mimetype checks.
 */
export function detectImageMimeFromMagicBytes(buffer) {
  if (!Buffer.isBuffer(buffer) || buffer.length < 12) return null;

  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return 'image/jpeg';
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47 &&
    buffer[4] === 0x0d &&
    buffer[5] === 0x0a &&
    buffer[6] === 0x1a &&
    buffer[7] === 0x0a
  ) {
    return 'image/png';
  }

  // WebP: RIFF....WEBP
  if (
    buffer.subarray(0, 4).toString('ascii') === 'RIFF' &&
    buffer.subarray(8, 12).toString('ascii') === 'WEBP'
  ) {
    return 'image/webp';
  }

  return null;
}

/**
 * Uploads an image buffer directly to Cloudinary via upload_stream and returns
 * a permanent HTTPS CDN URL and metadata.
 */
export async function uploadImageBuffer(buffer, options = {}) {
  const detectedMime = detectImageMimeFromMagicBytes(buffer);
  if (!detectedMime) {
    const err = new Error('Invalid image file. Only JPEG, PNG, and WebP photos are supported.');
    err.statusCode = 400;
    throw err;
  }

  if (!isCloudinaryConfigured()) {
    const err = new Error(
      'Cloudinary image storage is not configured on the server. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET.'
    );
    err.statusCode = 503;
    err.code = 'CLOUDINARY_NOT_CONFIGURED';
    throw err;
  }

  const sig = `${env.CLOUDINARY_CLOUD_NAME}:${env.CLOUDINARY_API_KEY}:${env.CLOUDINARY_API_SECRET}`;
  if (configuredSignature !== sig) {
    cloudinary.config({
      cloud_name: env.CLOUDINARY_CLOUD_NAME,
      api_key: env.CLOUDINARY_API_KEY,
      api_secret: env.CLOUDINARY_API_SECRET,
      secure: true,
    });
    configuredSignature = sig;
  }

  const folder = String(options.folder || env.CLOUDINARY_FOLDER || 'chitsys/avatars').trim();

  const result = await new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(
      {
        folder,
        resource_type: 'image',
        allowed_formats: ['jpg', 'jpeg', 'png', 'webp'],
        transformation: [
          {
            width: 1024,
            height: 1024,
            crop: 'limit',
            quality: 'auto:good',
            fetch_format: 'auto',
          },
        ],
      },
      (error, uploadResult) => {
        if (error) return reject(error);
        return resolve(uploadResult);
      }
    );
    stream.end(buffer);
  });

  return {
    url: result.secure_url,
    public_id: result.public_id,
    width: result.width,
    height: result.height,
    bytes: result.bytes,
    format: result.format,
    provider: 'cloudinary',
  };
}
