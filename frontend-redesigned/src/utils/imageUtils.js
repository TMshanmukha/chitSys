import api from '../api/client';

/**
 * Client-side image validation, canvas compression & Cloudinary upload helpers
 * for laptop & mobile browsers. Resizes to <= 1024px JPEG <= ~350KB before upload.
 */
const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

export async function compressImageFile(
  file,
  { maxSizeMB = 10, maxDimension = 1024, targetBytes = 350 * 1024 } = {},
) {
  if (!file) return null;

  const mime = (file.type || '').toLowerCase();
  const extOk = /\.(jpe?g|png|webp|heic|heif)$/i.test(file.name || '');
  if ((mime && !ALLOWED_MIME_TYPES.has(mime)) || (!mime && !extOk)) {
    throw new Error('Unsupported file format. Please select a JPG, PNG, or WebP photo.');
  }

  if (file.size > maxSizeMB * 1024 * 1024) {
    throw new Error(`Image is too large (max ${maxSizeMB} MB allowed).`);
  }

  const rawDataUrl = await new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result || ''));
    reader.onerror = () => reject(new Error('Could not read the selected image file.'));
    reader.readAsDataURL(file);
  });

  // Load image into canvas to resize & JPEG compress safely
  const img = await new Promise((resolve, reject) => {
    const el = new Image();
    el.onload = () => resolve(el);
    el.onerror = () => reject(new Error('Invalid or corrupted image file.'));
    el.src = rawDataUrl;
  });

  const ratio = Math.min(1, maxDimension / Math.max(img.width || 1, img.height || 1));
  const width = Math.max(1, Math.round((img.width || maxDimension) * ratio));
  const height = Math.max(1, Math.round((img.height || maxDimension) * ratio));

  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) return rawDataUrl;
  ctx.drawImage(img, 0, 0, width, height);

  for (const quality of [0.8, 0.65, 0.5]) {
    const compressed = canvas.toDataURL('image/jpeg', quality);
    const approxBytes = Math.ceil((compressed.length - (compressed.indexOf(',') + 1)) * 0.75);
    if (approxBytes <= targetBytes || quality === 0.5) {
      return compressed;
    }
  }
  return rawDataUrl;
}

/**
 * Converts a base64 data URL into a binary Blob without using fetch (CSP-safe).
 */
export function dataUrlToBlob(dataUrl) {
  const [header, base64] = String(dataUrl).split(',');
  const mimeMatch = header?.match(/data:([^;]+);base64/i);
  const mime = mimeMatch ? mimeMatch[1] : 'image/jpeg';
  const binary = atob(base64 || '');
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) {
    bytes[i] = binary.charCodeAt(i);
  }
  return new Blob([bytes], { type: mime });
}

/**
 * Compresses the selected image and uploads it via POST /api/upload/photo to Cloudinary,
 * returning the permanent HTTPS CDN URL.
 */
export async function uploadPhotoFile(file, { folder, onProgress } = {}) {
  const compressedDataUrl = await compressImageFile(file);
  if (!compressedDataUrl) return null;

  const blob = dataUrlToBlob(compressedDataUrl);
  const formData = new FormData();
  formData.append('photo', blob, `photo_${Date.now()}.jpg`);
  if (folder) {
    formData.append('folder', folder);
  }

  try {
    const res = await api.post('/upload/photo', formData, {
      onUploadProgress: (evt) => {
        if (onProgress && evt.total) {
          onProgress(Math.min(100, Math.round((evt.loaded * 100) / evt.total)));
        }
      },
    });
    const url = res.data?.url || res.data?.photo_url || res.data?.data?.url;
    if (!url) {
      throw new Error('Upload succeeded but server did not return an image URL.');
    }
    return { url, dataUrl: compressedDataUrl };
  } catch (err) {
    const rawMsg = err?.response?.data?.message || err?.message || '';
    const isInternalConfigMsg =
      err?.response?.data?.code === 'CLOUDINARY_NOT_CONFIGURED' ||
      /CLOUDINARY_|cloudinary|endpoint .* does not exist/i.test(rawMsg);
    const msg = isInternalConfigMsg
      ? 'Photo upload is temporarily unavailable. You can save details now and add a photo later.'
      : rawMsg || 'Could not upload photo. Please try again.';
    throw new Error(msg);
  }
}
