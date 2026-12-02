const ALLOWED_GENDERS = new Set(['MALE', 'FEMALE', 'OTHER']);

/**
 * Normalizes gender strings ('Male', 'm', 'FEMALE', 'Other', '') consistently.
 * Returns undefined when input is omitted in partial updates, or null when cleared.
 */
export function normalizeGender(value) {
  if (value === undefined) return undefined;
  if (value === null) return null;
  const normalized = String(value).trim().toUpperCase();
  if (!normalized) return null;
  if (normalized === 'M') return 'MALE';
  if (normalized === 'F') return 'FEMALE';
  if (normalized === 'O') return 'OTHER';
  if (ALLOWED_GENDERS.has(normalized)) return normalized;
  return null;
}

/**
 * Normalizes photo_url inputs so explicit '' or null clears an existing photo,
 * HTTPS/HTTP URLs (e.g. Cloudinary CDN links) are preserved, and oversized raw
 * payloads fail early with an actionable error.
 */
export function sanitizePhotoUrl(value) {
  if (value === undefined) return undefined;
  if (value === null) return null;
  const trimmed = String(value).trim();
  if (!trimmed) return null;

  if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
    if (trimmed.length > 2048) {
      const err = new Error('Photo URL exceeds maximum length.');
      err.statusCode = 400;
      throw err;
    }
    return trimmed;
  }

  if (/^data:image\/(jpeg|jpg|png|webp);base64,/i.test(trimmed)) {
    // Allow small inline fallbacks (< ~600 KB chars) since columns are MEDIUMTEXT,
    // while blocking multi-megabyte raw base64 payloads.
    if (trimmed.length > 900000) {
      const err = new Error('Photo payload is too large. Please upload via the image uploader.');
      err.statusCode = 413;
      throw err;
    }
    return trimmed;
  }

  const err = new Error('Unsupported photo URL format. Please upload a valid JPEG, PNG, or WebP photo.');
  err.statusCode = 400;
  throw err;
}
