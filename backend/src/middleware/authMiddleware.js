import { verifyUserToken } from '../utils/jwt.js';
import { pool } from '../config/db.js';
import { logger } from '../utils/logger.js';

const AUTH_CACHE_TTL_MS = 45000;
const AUTH_CACHE_MAX = 500;
const authSessionCache = new Map();

function buildAuthCacheKey(tokenId, userId) {
  return `${tokenId}:${userId}`;
}

export function warmAuthCache({ user, tokenId, interestProfile = null }) {
  if (!user?.id || !tokenId) return;
  if (authSessionCache.size >= AUTH_CACHE_MAX) {
    const oldestKey = authSessionCache.keys().next().value;
    if (oldestKey) authSessionCache.delete(oldestKey);
  }
  authSessionCache.set(buildAuthCacheKey(tokenId, user.id), {
    ts: Date.now(),
    user: {
      ...user,
      userId: user.id,
      interest_profile: interestProfile ?? user.interest_profile ?? null,
    },
  });
}

export function invalidateAuthCache({ userId, tokenId } = {}) {
  if (!userId && !tokenId) {
    authSessionCache.clear();
    return;
  }
  for (const [key, entry] of authSessionCache.entries()) {
    if (tokenId && key.startsWith(`${tokenId}:`)) {
      authSessionCache.delete(key);
    } else if (userId && (key.endsWith(`:${userId}`) || Number(entry?.user?.id) === Number(userId))) {
      authSessionCache.delete(key);
    }
  }
}

export function extractRequestToken(req) {
  let token = req.cookies?.chit_session;
  if (!token && req.headers.authorization?.startsWith('Bearer ')) {
    token = req.headers.authorization.split(' ')[1];
  }
  return token || null;
}

async function resolveSessionUser(req) {
  const token = extractRequestToken(req);
  if (!token) {
    return { status: 401, reason: 'missing', message: 'Authentication session required. Please sign in.' };
  }

  const decoded = verifyUserToken(token);
  if (!decoded || !decoded.userId || !decoded.jti) {
    return { status: 401, reason: 'invalid', message: 'Invalid or expired session. Please sign in again.' };
  }

  const cacheKey = buildAuthCacheKey(decoded.jti, decoded.userId);
  const cached = authSessionCache.get(cacheKey);
  if (cached && Date.now() - cached.ts < AUTH_CACHE_TTL_MS) {
    if (!cached.user.is_active) {
      return {
        status: 403,
        reason: 'inactive',
        message: 'This account has been deactivated. Please contact an administrator.',
      };
    }
    return { status: 200, user: cached.user, tokenId: decoded.jti };
  }

  // Single combined query: verifies token revocation, user active state, and FinLend profile in 1 round-trip
  const [rows] = await pool.execute(
    `SELECT u.id, u.full_name, u.username, u.role, u.assigned_business, u.phone,
            u.photo_url, u.gender, u.is_active, u.last_login_at, u.created_at,
            tr.id AS revoked_id,
            iup.id AS interest_profile_id,
            iup.role AS interest_role,
            iup.permissions AS interest_permissions,
            iup.is_active AS interest_is_active,
            iup.must_change_password AS interest_must_change_password
     FROM users u
     LEFT JOIN token_revocations tr ON tr.token_id = ?
     LEFT JOIN interest_user_profiles iup ON iup.user_id = u.id
     WHERE u.id = ?
     LIMIT 1`,
    [decoded.jti, decoded.userId]
  );

  if (rows.length === 0) {
    authSessionCache.delete(cacheKey);
    return { status: 401, reason: 'not_found', message: 'User account no longer exists.' };
  }

  const row = rows[0];
  if (row.revoked_id) {
    authSessionCache.delete(cacheKey);
    return { status: 401, reason: 'revoked', message: 'Session has been revoked. Please sign in again.' };
  }

  const interestProfile = row.interest_profile_id
    ? {
      id: row.interest_profile_id,
      user_id: row.id,
      role: row.interest_role,
      permissions: row.interest_permissions,
      is_active: row.interest_is_active,
      must_change_password: row.interest_must_change_password,
    }
    : null;

  const user = {
    id: row.id,
    userId: row.id,
    full_name: row.full_name,
    username: row.username,
    role: row.role,
    assigned_business: row.assigned_business,
    phone: row.phone,
    photo_url: row.photo_url,
    gender: row.gender,
    is_active: row.is_active,
    last_login_at: row.last_login_at,
    created_at: row.created_at,
    interest_profile: interestProfile,
  };

  if (!user.is_active) {
    authSessionCache.delete(cacheKey);
    logger.warn('Inactive account attempted access', { userId: user.id, username: user.username });
    return {
      status: 403,
      reason: 'inactive',
      message: 'This account has been deactivated. Please contact an administrator.',
    };
  }

  warmAuthCache({ user, tokenId: decoded.jti, interestProfile });
  return { status: 200, user, tokenId: decoded.jti };
}

export async function requireAuth(req, res, next) {
  try {
    const result = await resolveSessionUser(req);
    if (result.status !== 200) {
      return res.status(result.status).json({
        success: false,
        message: result.message,
      });
    }
    req.user = result.user;
    req.tokenId = result.tokenId;
    next();
  } catch (error) {
    logger.error('Authentication middleware error', { message: error.message });
    return res.status(500).json({
      success: false,
      message: 'Internal authentication validation error.',
    });
  }
}

export async function optionalAuth(req, res, next) {
  try {
    const result = await resolveSessionUser(req);
    if (result.status === 200) {
      req.user = result.user;
      req.tokenId = result.tokenId;
    } else {
      req.user = null;
      req.tokenId = null;
    }
    next();
  } catch (error) {
    logger.error('Optional session check error', { message: error.message });
    req.user = null;
    req.tokenId = null;
    next();
  }
}
