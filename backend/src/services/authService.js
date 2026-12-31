import bcrypt from 'bcryptjs';
import { pool } from '../config/db.js';
import { signUserToken } from '../utils/jwt.js';
import { logger } from '../utils/logger.js';
import { warmAuthCache, invalidateAuthCache } from '../middleware/authMiddleware.js';

export async function recordAuditLog({
  userId = null,
  action,
  resource,
  details = null,
  ipAddress = null,
  userAgent = null,
  status = 'SUCCESS',
}) {
  try {
    await pool.execute(
      `INSERT INTO audit_logs (user_id, action, resource, details, ip_address, user_agent, status)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [
        userId,
        action,
        resource,
        details ? JSON.stringify(details) : null,
        ipAddress,
        userAgent ? userAgent.substring(0, 250) : null,
        status,
      ]
    );
  } catch (error) {
    logger.error('Failed to write audit log entry', { error: error.message, action });
  }
}

export async function authenticateUser({
  selectedRole,
  username,
  password,
  ipAddress,
  userAgent,
  business,
}) {
  const normalizedRole = selectedRole?.toUpperCase()?.trim();
  const targetUsername = username?.trim();

  if (normalizedRole !== 'ADMIN' && !targetUsername) {
    setImmediate(() => {
      void recordAuditLog({
        action: 'LOGIN_FAILURE',
        resource: 'AUTH',
        details: { reason: 'Missing username identifier', selectedRole },
        ipAddress,
        userAgent,
        status: 'FAILURE',
      });
    });
    throw new Error('Invalid credentials. Please try with correct credentials.');
  }

  // Single combined SQL query (handles both explicit username and default SUPER_ADMIN lookup)
  const useDefaultAdmin = normalizedRole === 'ADMIN' && !targetUsername;
  const [rows] = await pool.execute(
    useDefaultAdmin
      ? `SELECT u.id, u.full_name, u.username, u.password_hash, u.role, u.assigned_business,
                u.phone, u.photo_url, u.gender, u.is_active, u.last_login_at, u.created_at,
                iup.id AS interest_profile_id, iup.role AS interest_role,
                iup.permissions AS interest_permissions, iup.is_active AS interest_is_active,
                iup.must_change_password AS interest_must_change_password
         FROM users u
         LEFT JOIN interest_user_profiles iup ON iup.user_id = u.id
         WHERE u.role = 'SUPER_ADMIN' AND u.is_active = 1
         ORDER BY u.id ASC LIMIT 1`
      : `SELECT u.id, u.full_name, u.username, u.password_hash, u.role, u.assigned_business,
                u.phone, u.photo_url, u.gender, u.is_active, u.last_login_at, u.created_at,
                iup.id AS interest_profile_id, iup.role AS interest_role,
                iup.permissions AS interest_permissions, iup.is_active AS interest_is_active,
                iup.must_change_password AS interest_must_change_password
         FROM users u
         LEFT JOIN interest_user_profiles iup ON iup.user_id = u.id
         WHERE u.username = ?
         LIMIT 1`,
    useDefaultAdmin ? [] : [targetUsername]
  );

  if (rows.length === 0) {
    setImmediate(() => {
      void recordAuditLog({
        action: 'LOGIN_FAILURE',
        resource: 'AUTH',
        details: { reason: 'User not found', selectedRole },
        ipAddress,
        userAgent,
        status: 'FAILURE',
      });
    });
    throw new Error('Invalid credentials. Please try with correct credentials.');
  }

  const user = rows[0];

  const isRolePermitted =
    (normalizedRole === 'ADMIN' && (user.role === 'SUPER_ADMIN' || user.role === 'ADMIN')) ||
    (normalizedRole === 'COLLECTION_AGENT' && user.role === 'COLLECTION_AGENT');

  if (!isRolePermitted) {
    setImmediate(() => {
      void recordAuditLog({
        userId: user.id,
        action: 'ROLE_MISMATCH_LOGIN_BLOCKED',
        resource: 'AUTH',
        details: { attemptedRole: normalizedRole, actualRole: user.role },
        ipAddress,
        userAgent,
        status: 'WARNING',
      });
    });
    throw new Error('Invalid credentials. Please try with correct credentials.');
  }

  const requestedBusiness = (business || 'chitfund').toLowerCase();
  const assignedBusiness = (user.assigned_business || 'CHITFUND').toUpperCase();

  if (user.role !== 'SUPER_ADMIN' && assignedBusiness !== 'ALL') {
    if (requestedBusiness === 'interest' && assignedBusiness !== 'INTEREST') {
      setImmediate(() => {
        void recordAuditLog({
          userId: user.id,
          action: 'CROSS_BUSINESS_ACCESS_BLOCKED',
          resource: 'AUTH',
          details: { attemptedPortal: 'FinLend Pro', assignedBusiness, role: user.role },
          ipAddress,
          userAgent,
          status: 'WARNING',
        });
      });
      throw new Error('Invalid credentials. Please try with correct credentials.');
    }

    if (requestedBusiness === 'chitfund' && assignedBusiness !== 'CHITFUND') {
      setImmediate(() => {
        void recordAuditLog({
          userId: user.id,
          action: 'CROSS_BUSINESS_ACCESS_BLOCKED',
          resource: 'AUTH',
          details: { attemptedPortal: 'ChitFund Pro', assignedBusiness, role: user.role },
          ipAddress,
          userAgent,
          status: 'WARNING',
        });
      });
      throw new Error('Invalid credentials. Please try with correct credentials.');
    }
  }

  if (!user.is_active) {
    setImmediate(() => {
      void recordAuditLog({
        userId: user.id,
        action: 'INACTIVE_ACCOUNT_LOGIN_REJECTED',
        resource: 'AUTH',
        details: { role: user.role },
        ipAddress,
        userAgent,
        status: 'WARNING',
      });
    });
    throw new Error('This account has been deactivated. Please contact an administrator.');
  }

  const isPasswordValid = await bcrypt.compare(password, user.password_hash);
  if (!isPasswordValid) {
    setImmediate(() => {
      void recordAuditLog({
        userId: user.id,
        action: 'INVALID_CREDENTIALS',
        resource: 'AUTH',
        details: { username: user.username, role: user.role },
        ipAddress,
        userAgent,
        status: 'FAILURE',
      });
    });
    throw new Error('Invalid credentials. Please try with correct credentials.');
  }

  const { token, tokenId } = signUserToken(user);
  const interestProfile = user.interest_profile_id
    ? {
      id: user.interest_profile_id,
      user_id: user.id,
      role: user.interest_role,
      permissions: user.interest_permissions,
      is_active: user.interest_is_active,
      must_change_password: user.interest_must_change_password,
    }
    : null;

  const safeUser = {
    id: user.id,
    full_name: user.full_name,
    username: user.username,
    role: user.role,
    assigned_business: user.assigned_business || 'CHITFUND',
    phone: user.phone || null,
    photo_url: user.photo_url || null,
    gender: user.gender || null,
    is_active: user.is_active,
    last_login_at: user.last_login_at,
    created_at: user.created_at,
    interest_profile: interestProfile,
  };

  // Pre-warm auth session cache so dashboard requests immediately skip auth DB round-trips
  warmAuthCache({ user: safeUser, tokenId, interestProfile });

  // Non-blocking login timestamp & audit write so sign-in responds immediately
  setImmediate(() => {
    void pool
      .execute('UPDATE users SET last_login_at = NOW() WHERE id = ?', [user.id])
      .catch(() => { });
    void recordAuditLog({
      userId: user.id,
      action: 'LOGIN_SUCCESS',
      resource: 'AUTH',
      details: { role: user.role, tokenId },
      ipAddress,
      userAgent,
      status: 'SUCCESS',
    });
  });

  return {
    user: {
      id: safeUser.id,
      full_name: safeUser.full_name,
      username: safeUser.username,
      role: safeUser.role,
      assigned_business: safeUser.assigned_business,
      photo_url: safeUser.photo_url,
      gender: safeUser.gender,
      created_at: safeUser.created_at,
    },
    token,
    tokenId,
  };
}

export async function revokeSession({ userId, tokenId, ipAddress, userAgent }) {
  invalidateAuthCache({ userId, tokenId });
  if (tokenId) {
    // Match revocation lifetime to full 7-day JWT expiration window
    await pool.execute(
      `INSERT INTO token_revocations (user_id, token_id, expires_at, reason)
       VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 7 DAY), 'USER_LOGOUT')`,
      [userId, tokenId]
    );
  }

  setImmediate(() => {
    void recordAuditLog({
      userId,
      action: 'LOGOUT_SUCCESS',
      resource: 'AUTH',
      details: { tokenId },
      ipAddress,
      userAgent,
      status: 'SUCCESS',
    });
  });
}
