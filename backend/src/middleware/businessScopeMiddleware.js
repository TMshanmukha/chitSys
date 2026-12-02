import { logger } from '../utils/logger.js';
import { recordAuditLog } from '../services/authService.js';

const VALID_BUSINESSES = new Set(['CHITFUND', 'INTEREST', 'ALL']);

export function normalizeAssignedBusiness(user) {
  const raw = String(user?.assigned_business || 'CHITFUND').trim().toUpperCase();
  return VALID_BUSINESSES.has(raw) ? raw : 'CHITFUND';
}

export function isSuperAdmin(user) {
  return String(user?.role || '').toUpperCase() === 'SUPER_ADMIN';
}

/**
 * Verifies whether `user` is authorized for `targetBusiness` ('CHITFUND' | 'INTEREST').
 * Only SUPER_ADMIN or accounts explicitly granted assigned_business = 'ALL' may access both.
 */
export function hasBusinessAccess(user, targetBusiness) {
  if (!user) return false;
  if (isSuperAdmin(user)) return true;

  const target = String(targetBusiness || '').trim().toUpperCase();
  if (target !== 'CHITFUND' && target !== 'INTEREST') return false;

  const assigned = normalizeAssignedBusiness(user);
  if (assigned === 'ALL') return true;
  return assigned === target;
}

/**
 * Middleware factory: rejects cross-business API calls at the server boundary
 * regardless of any frontend manipulation or role mismatch.
 */
export function requireBusinessScope(requiredBusiness) {
  const normalizedTarget = String(requiredBusiness || '').trim().toUpperCase();

  return async (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({
        success: false,
        message: 'Authentication required before business verification.',
      });
    }

    if (hasBusinessAccess(req.user, normalizedTarget)) {
      return next();
    }

    logger.warn('Cross-business API access blocked', {
      userId: req.user.id,
      username: req.user.username,
      userRole: req.user.role,
      assignedBusiness: req.user.assigned_business,
      requiredBusiness: normalizedTarget,
      path: req.originalUrl,
    });

    await recordAuditLog({
      userId: req.user.id,
      action: 'CROSS_BUSINESS_ACCESS_BLOCKED',
      resource: 'SECURITY',
      details: {
        assignedBusiness: normalizeAssignedBusiness(req.user),
        attemptedBusiness: normalizedTarget,
        path: req.originalUrl,
      },
      ipAddress: req.ip || req.headers['x-forwarded-for'] || null,
      userAgent: req.headers['user-agent'] || null,
      status: 'WARNING',
    });

    return res.status(403).json({
      success: false,
      message: 'Access denied: Your account is not authorized for this business portal.',
    });
  };
}
