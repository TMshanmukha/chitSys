import { pool } from '../config/db.js';
import { logger } from '../utils/logger.js';
import { broadcastNotification } from '../services/realtimeService.js';

function resolveAllowedBusinesses(user, requestedBusiness) {
  const assigned = String(user?.assigned_business || 'CHITFUND').trim().toUpperCase();
  const isSuperOrAll = user?.role === 'SUPER_ADMIN' || assigned === 'ALL';
  const reqBiz = requestedBusiness ? String(requestedBusiness).trim().toLowerCase() : null;

  if (!isSuperOrAll) {
    // Strictly lock single-business users to their assigned business regardless of client query/headers
    return [assigned === 'INTEREST' ? 'interest' : 'chitfund'];
  }

  if (reqBiz === 'chitfund' || reqBiz === 'interest') {
    return [reqBiz];
  }
  return ['chitfund', 'interest'];
}

/**
 * Get notifications for the authenticated user and their role, filtered strictly by business
 */
export async function getNotifications(req, res) {
  try {
    const userRole = req.user.role === 'SUPER_ADMIN' ? 'ADMIN' : req.user.role;
    const userId = req.user.id;
    const requestedBusiness = req.query.business || req.headers['x-business-scope'] || null;
    const allowedBusinesses = resolveAllowedBusinesses(req.user, requestedBusiness);
    const includeAllBiz = allowedBusinesses.includes('chitfund') && allowedBusinesses.includes('interest');
    const bizPlaceholders = allowedBusinesses.map(() => '?').join(', ');

    const query = `
      SELECT id, user_id, target_role, title, message, type, link, business, is_read, created_at
      FROM notifications
      WHERE (
        user_id = ?
        OR (
          user_id IS NULL
          AND (target_role = 'ALL' OR target_role = ?)
          AND (business IN (${bizPlaceholders})${includeAllBiz ? " OR business = 'all'" : ''})
        )
      )
      ORDER BY created_at DESC LIMIT 200
    `;
    const params = [userId, userRole, ...allowedBusinesses];

    const [rows] = await pool.query(query, params);

    // Calculate unread count
    const unreadCount = rows.filter((n) => !n.is_read).length;

    res.status(200).json({
      success: true,
      unreadCount,
      notifications: rows,
    });
  } catch (error) {
    logger.error('Failed to fetch notifications', { error: error.message });
    res.status(500).json({ success: false, message: 'Failed to retrieve notifications' });
  }
}

/**
 * Mark a specific notification as read or unread (strict ownership & business check)
 */
export async function markAsRead(req, res) {
  try {
    const { id } = req.params;
    const userRole = req.user.role === 'SUPER_ADMIN' ? 'ADMIN' : req.user.role;
    const allowedBusinesses = resolveAllowedBusinesses(req.user, null);
    const bizPlaceholders = allowedBusinesses.map(() => '?').join(', ');
    const isRead = req.body?.is_read !== undefined ? (req.body.is_read ? 1 : 0) : 1;

    const [result] = await pool.query(
      `UPDATE notifications SET is_read = ?
       WHERE id = ?
         AND (user_id = ? OR (user_id IS NULL AND (target_role = 'ALL' OR target_role = ?) AND business IN (${bizPlaceholders})))`,
      [isRead, id, req.user.id, userRole, ...allowedBusinesses]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: 'Notification not found or access denied' });
    }
    res.status(200).json({ success: true, message: 'Notification status updated' });
  } catch (error) {
    logger.error('Failed to mark notification status', { error: error.message });
    res.status(500).json({ success: false, message: 'Failed to update notification' });
  }
}

/**
 * Delete an individual notification (strict ownership & business check)
 */
export async function deleteNotification(req, res) {
  try {
    const { id } = req.params;
    const userRole = req.user.role === 'SUPER_ADMIN' ? 'ADMIN' : req.user.role;
    const allowedBusinesses = resolveAllowedBusinesses(req.user, null);
    const bizPlaceholders = allowedBusinesses.map(() => '?').join(', ');

    const [result] = await pool.query(
      `DELETE FROM notifications
       WHERE id = ?
         AND (user_id = ? OR (user_id IS NULL AND (target_role = 'ALL' OR target_role = ?) AND business IN (${bizPlaceholders})))`,
      [id, req.user.id, userRole, ...allowedBusinesses]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: 'Notification not found or access denied' });
    }
    res.status(200).json({ success: true, message: 'Notification deleted' });
  } catch (error) {
    logger.error('Failed to delete notification', { error: error.message });
    res.status(500).json({ success: false, message: 'Failed to delete notification' });
  }
}

/**
 * Mark all notifications for the user's role & business as read
 */
export async function markAllAsRead(req, res) {
  try {
    const userRole = req.user.role === 'SUPER_ADMIN' ? 'ADMIN' : req.user.role;
    const userId = req.user.id;
    const requestedBusiness = req.query.business || req.body?.business || null;
    const allowedBusinesses = resolveAllowedBusinesses(req.user, requestedBusiness);
    const bizPlaceholders = allowedBusinesses.map(() => '?').join(', ');

    await pool.query(
      `UPDATE notifications
       SET is_read = 1
       WHERE is_read = 0
         AND (user_id = ? OR (user_id IS NULL AND (target_role = 'ALL' OR target_role = ?) AND business IN (${bizPlaceholders})))`,
      [userId, userRole, ...allowedBusinesses]
    );

    res.status(200).json({ success: true, message: 'All notifications marked as read' });
  } catch (error) {
    logger.error('Failed to mark all notifications as read', { error: error.message });
    res.status(500).json({ success: false, message: 'Failed to update notifications' });
  }
}

/**
 * Clear notifications for the authenticated user within their allowed business scope
 */
export async function clearAll(req, res) {
  try {
    const userRole = req.user.role === 'SUPER_ADMIN' ? 'ADMIN' : req.user.role;
    const userId = req.user.id;
    const requestedBusiness = req.query.business || req.body?.business || null;
    const allowedBusinesses = resolveAllowedBusinesses(req.user, requestedBusiness);
    const bizPlaceholders = allowedBusinesses.map(() => '?').join(', ');

    await pool.query(
      `DELETE FROM notifications
       WHERE (user_id = ? OR (user_id IS NULL AND (target_role = 'ALL' OR target_role = ?) AND business IN (${bizPlaceholders})))`,
      [userId, userRole, ...allowedBusinesses]
    );

    res.status(200).json({ success: true, message: 'All notifications cleared' });
  } catch (error) {
    logger.error('Failed to clear notifications', { error: error.message });
    res.status(500).json({ success: false, message: 'Failed to clear notifications' });
  }
}

/**
 * Send a notification (used internally or by admin)
 */
export async function createNotification({ userId = null, targetRole = 'ALL', title, message, type = 'SYSTEM', link = null, business = 'chitfund' }) {
  try {
    const cleanBusiness = (business || 'chitfund').toLowerCase();
    const [result] = await pool.query(
      `INSERT INTO notifications (user_id, target_role, title, message, type, link, business, is_read, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, 0, NOW())`,
      [userId, targetRole, title, message, type, link, cleanBusiness]
    );

    const insertedId = result.insertId;

    // Database-First: Broadcast to connected clients after committed insert
    broadcastNotification({
      notification: {
        id: insertedId,
        user_id: userId,
        target_role: targetRole,
        title,
        message,
        type,
        link,
        business: cleanBusiness,
        is_read: 0,
        created_at: new Date().toISOString(),
      },
      business: cleanBusiness,
    });

    return insertedId;
  } catch (error) {
    logger.error('Failed to insert notification', { error: error.message });
    return null;
  }
}
