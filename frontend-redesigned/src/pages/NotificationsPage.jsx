import React, { useState, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import { useNotifications } from '../context/NotificationContext';
import { formatDateTime } from '../utils/dateUtils';
import { cleanNotificationTitle, cleanNotificationText } from '../utils/notificationFormatter';
import ConfirmModal from '../components/ConfirmModal';

export default function NotificationsPage() {
  const navigate = useNavigate();
  const { notifications, unreadCount, loading, markAsRead, deleteNotification, markAllAsRead, clearAll, refresh } = useNotifications();
  const [searchQuery, setSearchQuery] = useState('');
  const [filter, setFilter] = useState('ALL');
  const [showClearConfirm, setShowClearConfirm] = useState(false);

  const filtered = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return (notifications || []).filter((n) => {
      if (filter === 'UNREAD' && n.is_read) return false;
      if (!q) return true;
      return (
        String(n.title || '').toLowerCase().includes(q) ||
        String(n.message || '').toLowerCase().includes(q)
      );
    });
  }, [notifications, filter, searchQuery]);

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Notifications ({unreadCount} unread)</h3>
          <div className="muted">System alerts, leave approvals, and collection notices</div>
        </div>
        <div className="actions">
          <button type="button" className="secondary" onClick={refresh}>Refresh</button>
          <button type="button" className="secondary" onClick={markAllAsRead}>Mark all read</button>
          <button type="button" className="danger" onClick={() => setShowClearConfirm(true)}>Clear all</button>
        </div>
      </div>

      <div className="toolbar">
        <input
          type="search"
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          placeholder="Search notifications..."
        />
        <select value={filter} onChange={(e) => setFilter(e.target.value)}>
          <option value="ALL">All</option>
          <option value="UNREAD">Unread ({unreadCount})</option>
        </select>
      </div>

      <div className="tablewrap">
        <table>
          <thead>
            <tr>
              <th>Time</th>
              <th>Title</th>
              <th>Message</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={5} className="empty">Loading notifications...</td></tr>
            ) : filtered.length === 0 ? (
              <tr><td colSpan={5} className="empty">No notifications</td></tr>
            ) : (
              filtered.map((n) => (
                <tr key={n.id}>
                  <td>{formatDateTime(n.created_at)}</td>
                  <td><b>{cleanNotificationTitle(n.title)}</b></td>
                  <td>{cleanNotificationText(n.message)}</td>
                  <td><span className="pill">{n.is_read ? 'Read' : 'Unread'}</span></td>
                  <td>
                    <div className="actions">
                      {!n.is_read && (
                        <button type="button" className="secondary" onClick={() => markAsRead(n.id)}>
                          Mark read
                        </button>
                      )}
                      {n.link && (
                        <button type="button" className="secondary" onClick={() => navigate(n.link)}>
                          Open
                        </button>
                      )}
                      <button type="button" className="danger" onClick={() => deleteNotification(n.id)}>
                        Delete
                      </button>
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <ConfirmModal
        isOpen={showClearConfirm}
        onClose={() => setShowClearConfirm(false)}
        onConfirm={() => { setShowClearConfirm(false); clearAll(); }}
        title="Clear All Notifications"
        message="Remove all notifications from your list?"
        confirmLabel="Clear all"
        variant="danger"
      />
    </div>
  );
}
