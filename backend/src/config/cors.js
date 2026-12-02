import { env } from './env.js';

const configuredOrigins = env.FRONTEND_ORIGIN
  ? env.FRONTEND_ORIGIN.split(',').map((o) => o.trim()).filter(Boolean)
  : [];

const STATIC_ALLOWED_ORIGINS = new Set([
  ...configuredOrigins,
  'https://chitsys-frontend.vercel.app',
  'capacitor://localhost',
  'ionic://localhost',
  'http://localhost',
]);

/**
 * Strictly validates an HTTP Origin header against configured domains, official
 * frontend hosts, and exact localhost/127.0.0.1 loopback URLs.
 */
export function isAllowedOrigin(origin) {
  if (!origin) return true;
  if (configuredOrigins.includes('*') || env.FRONTEND_ORIGIN === '*') return true;
  if (STATIC_ALLOWED_ORIGINS.has(origin)) return true;

  // Allow strict loopback origins only (prevents localhost.attacker.com spoofing)
  if (/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin)) {
    return true;
  }

  try {
    const parsed = new URL(origin);
    if (parsed.protocol === 'https:' && /^chitsys([a-z0-9-]*)\.vercel\.app$/i.test(parsed.hostname)) {
      return true;
    }
  } catch (_) {
    return false;
  }

  return false;
}

export const corsOptions = {
  origin: (origin, callback) => {
    if (isAllowedOrigin(origin)) {
      return callback(null, true);
    }
    return callback(null, false);
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Accept', 'Origin', 'Cache-Control', 'Pragma'],
  exposedHeaders: ['set-cookie', 'x-server-time', 'Date'],
};
