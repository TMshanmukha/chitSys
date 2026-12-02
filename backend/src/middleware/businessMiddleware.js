import { recordAuditLog } from '../services/authService.js';

/**
 * Checks whether an authenticated user belongs to the target business scope.
 * SUPER_ADMIN and users explicitly assigned 'ALL' have cross-business access;
 * single-business users (ADMIN or COLLECTION_AGENT) are strictly restricted to
 * their own business ('CHITFUND' or 'INTEREST').
 */
export function hasBusinessAccess(user, targetBusiness) {
  if (!user) return false;
  if (user.role === 'SUPER_ADMIN') return true;
  const assigned = String(user.assigned_business || 'CHITFUND').trim().toUpperCase();
  const target = String(targetBusiness || '').trim().toUpperCase();
  if (!target) return false;
  if (assigned === 'ALL') return true;
  return assigned === target;
}

/**
 * Middleware: Strictly isolates API routes to 'CHITFUND' or 'INTEREST'.
 * Prevents any client/frontend modification from crossing business boundaries.
 */
export function requireBusiness(targetBusiness) {
  const normalizedTarget = String(targetBusiness || '').trim().toUpperCase();
  return async (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({
        success: false,
        message: 'Authentication required.',
      });
    }

    if (hasBusinessAccess(req.user, normalizedTarget)) {
      return next();
    }

    try {
      await recordAuditLog({
        userId: req.user.id,
        action: 'CROSS_BUSINESS_ROUTE_BLOCKED',
        resource: normalizedTarget,
        details: {
          path: req.originalUrl,
          assignedBusiness: req.user.assigned_business || null,
          role: req.user.role,
        },
        ipAddress: req.ip,
        userAgent: req.headers['user-agent'],
        status: 'WARNING',
      });
    } catch (_) {}

    return res.status(403).json({
      success: false,
      message: `Access denied. Your account is not authorized for ${normalizedTarget === 'INTEREST' ? 'FinLend Pro' : 'ChitFund Pro'}.`,
    });
  };
}
