import { v2 as cloudinary } from 'cloudinary';
import { env } from '../config/env.js';

let configuredSignature = '';

export const CLOUDINARY_FOLDERS = Object.freeze({
  CHITFUND_MEMBERS: 'chitsys/chitfund/members',
  CHITFUND_AGENTS: 'chitsys/chitfund/agents',
  FINLEND_CUSTOMERS: 'chitsys/finlend/customers',
  FINLEND_STAFF: 'chitsys/finlend/staff',
  SHARED_AVATARS: 'chitsys/shared/avatars',
});

const FOLDER_ALIASES = Object.freeze({
  'chitsys/members': CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,
  'chitsys/chitfund/members': CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,
  'chitfund/members': CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,
  members: CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,

  'chitsys/agents': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  'chitsys/chitfund/agents': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  'chitfund/agents': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  agents: CLOUDINARY_FOLDERS.CHITFUND_AGENTS,

  'chitsys/customers': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'chitsys/finlend/customers': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'finlend/customers': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  customers: CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,

  'chitsys/staff': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  'chitsys/finlend/staff': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  'finlend/staff': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  staff: CLOUDINARY_FOLDERS.FINLEND_STAFF,

  'chitsys/avatars': CLOUDINARY_FOLDERS.SHARED_AVATARS,
  'chitsys/shared/avatars': CLOUDINARY_FOLDERS.SHARED_AVATARS,
  avatars: CLOUDINARY_FOLDERS.SHARED_AVATARS,
});

const CATEGORY_FOLDER_MAP = Object.freeze({
  'chitfund:member': CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,
  'chitfund:subscriber': CLOUDINARY_FOLDERS.CHITFUND_MEMBERS,
  'chitfund:agent': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  'chitfund:staff': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  'chitfund:admin': CLOUDINARY_FOLDERS.CHITFUND_AGENTS,
  'finlend:customer': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'finlend:borrower': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'interest:customer': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'interest:borrower': CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS,
  'finlend:staff': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  'finlend:agent': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  'interest:staff': CLOUDINARY_FOLDERS.FINLEND_STAFF,
  'interest:agent': CLOUDINARY_FOLDERS.FINLEND_STAFF,
});

/**
 * Resolves a safe, canonical Cloudinary folder path organized by business and entity.
 */
export function resolveCloudinaryFolder({ folder, business, category } = {}) {
  const rawFolder = typeof folder === 'string' ? folder.trim().replace(/^\/+|\/+$/g, '') : '';
  if (rawFolder) {
    const alias = FOLDER_ALIASES[rawFolder.toLowerCase()];
    if (alias) return alias;
    if (/^[a-zA-Z0-9/_-]{2,80}$/.test(rawFolder) && !rawFolder.includes('..')) {
      return rawFolder.startsWith('chitsys/') ? rawFolder : `chitsys/${rawFolder}`;
    }
  }

  const biz = typeof business === 'string' ? business.trim().toLowerCase() : '';
  const cat = typeof category === 'string' ? category.trim().toLowerCase() : '';
  if (biz && cat) {
    const mapped = CATEGORY_FOLDER_MAP[`${biz}:${cat}`];
    if (mapped) return mapped;
  }

  const fallback = String(env.CLOUDINARY_FOLDER || CLOUDINARY_FOLDERS.SHARED_AVATARS).trim();
  return FOLDER_ALIASES[fallback.toLowerCase()] || fallback;
}

function getCloudinaryCredentials() {
  if (env.CLOUDINARY_CLOUD_NAME && env.CLOUDINARY_API_KEY && env.CLOUDINARY_API_SECRET) {
    return {
      cloud_name: env.CLOUDINARY_CLOUD_NAME,
      api_key: env.CLOUDINARY_API_KEY,
      api_secret: env.CLOUDINARY_API_SECRET,
    };
  }
  const urlVal = String(env.CLOUDINARY_URL || '').trim();
  const match = urlVal.match(/^cloudinary:\/\/([^:]+):([^@]+)@([a-zA-Z0-9_-]+)$/i);
  if (match) {
    return {
      api_key: decodeURIComponent(match[1]),
      api_secret: decodeURIComponent(match[2]),
      cloud_name: match[3],
    };
  }
  return null;
}

/**
 * Returns true when Cloudinary credentials are present via separate keys or CLOUDINARY_URL.
 */
export function isCloudinaryConfigured() {
  return Boolean(getCloudinaryCredentials());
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

  const creds = getCloudinaryCredentials();
  if (!creds) {
    const err = new Error(
      'Cloudinary image storage is not configured on the server. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET (or CLOUDINARY_URL).'
    );
    err.statusCode = 503;
    err.code = 'CLOUDINARY_NOT_CONFIGURED';
    throw err;
  }

  const sig = `${creds.cloud_name}:${creds.api_key}:${creds.api_secret}`;
  if (configuredSignature !== sig) {
    cloudinary.config({
      cloud_name: creds.cloud_name,
      api_key: creds.api_key,
      api_secret: creds.api_secret,
      secure: true,
    });
    configuredSignature = sig;
  }

  const folder = resolveCloudinaryFolder({
    folder: options.folder,
    business: options.business,
    category: options.category,
  });

  const result = await new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(
      {
        folder,
        use_filename: false,
        unique_filename: true,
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
    folder,
    width: result.width,
    height: result.height,
    bytes: result.bytes,
    format: result.format,
    provider: 'cloudinary',
  };
}
