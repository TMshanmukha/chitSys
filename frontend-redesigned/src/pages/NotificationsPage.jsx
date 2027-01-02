import React, { useState, useMemo } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import { useNotifications } from '../context/NotificationContext';
import { formatDateTime } from '../utils/dateUtils';
import { cleanNotificationTitle, cleanNotificationText } from '../utils/notificationFormatter';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';

export default function NotificationsPage() {
  const navigate = useNavigate();
  const location = useLocation();
  const { notifications, loading, markAsRead, deleteNotification, markAllAsRead, clearAll, refresh } = useNotifications();
  const [searchQuery, setSearchQuery] = useState('');
  const [filter, setFilter] = useState('ALL');
  const [showClearConfirm, setShowClearConfirm] = useState(false);

  const isInterest = location.pathname.startsWith('/interest');

  // Keep notifications strictly isolated per business workspace
  const businessNotifications = useMemo(() => {
    return (notifications || []).filter((n) => {
      if (isInterest) {
        return n.business === 'interest' || n.business === 'all' || (n.link && n.link.startsWith('/interest'));
      }
      return n.business === 'chitfund' || n.business === 'all' || !n.business || (n.link && !n.link.startsWith('/interest'));
    });
  }, [notifications, isInterest]);

  const unreadCount = useMemo(
    () => businessNotifications.filter((n) => !n.is_read).length,
    [businessNotifications]
  );
  const readCount = Math.max(0, businessNotifications.length - unreadCount);

  const filtered = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return businessNotifications.filter((n) => {
      if (filter === 'UNREAD' && n.is_read) return false;
      if (filter === 'READ' && !n.is_read) return false;
      if (!q) return true;
      return (
        cleanNotificationTitle(n.title).toLowerCase().includes(q) ||
        cleanNotificationText(n.message).toLowerCase().includes(q)
      );
    });
  }, [businessNotifications, filter, searchQuery]);

  const notifsPg = usePagination(filtered, 15, `${filter}|${searchQuery}`);

  const handleOpenNotification = async (n) => {
    if (!n.is_read) {
      await markAsRead(n.id);
    }
    if (n.link) {
      navigate(n.link);
    }
  };

  return (
    <div className={isInterest ? 'cm-ref' : undefined} style={isInterest ? { display: 'block', minHeight: 'auto' } : undefined}>
      <div className="cards">
        <div className="card">
          <span className="card-scope">Total</span>
          <small>All Notifications</small>
          <div className="metric">{businessNotifications.length}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Unread</span>
          <small>Unread Alerts</small>
          <div className="metric" style={{ color: unreadCount > 0 ? '#2463c7' : undefined }}>
            {unreadCount}
          </div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Read Alerts</small>
          <div className="metric">{readCount}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Notifications ({filtered.length})</h3>
            <div className="muted">System alerts, leave approvals, and collection notices</div>
          </div>
          <div className="actions">
            <button type="button" className="secondary" onClick={refresh}>
              Refresh
            </button>
            <button
              type="button"
              className="secondary"
              disabled={unreadCount === 0}
              onClick={markAllAsRead}
            >
              Mark all read
            </button>
            <button
              type="button"
              className="danger"
              disabled={businessNotifications.length === 0}
              onClick={() => setShowClearConfirm(true)}
            >
              Clear all
            </button>
          </div>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search notifications..."
          />
          <select aria-label="Filter notifications by status" value={filter} onChange={(e) => setFilter(e.target.value)}>
            <option value="ALL">All ({businessNotifications.length})</option>
            <option value="UNREAD">Unread ({unreadCount})</option>
            <option value="READ">Read ({readCount})</option>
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
                <tr>
                  <td colSpan={5} className="empty">Loading notifications...</td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan={5} className="empty">No notifications found</td>
                </tr>
              ) : (
                notifsPg.paginatedItems.map((n) => (
                  <tr key={n.id}>
                    <td style={{ whiteSpace: 'nowrap', fontSize: 12, color: '#64748b' }}>
                      {formatDateTime(n.created_at)}
                    </td>
                    <td style={{ minWidth: 180 }}>
                      <b style={{ color: '#172033' }}>{cleanNotificationTitle(n.title)}</b>
                    </td>
                    <td style={{ minWidth: 260, color: '#334155' }}>
                      {cleanNotificationText(n.message)}
                    </td>
                    <td style={{ whiteSpace: 'nowrap' }}>
                      <span
                        className="pill"
                        style={
                          n.is_read
                            ? { background: '#f1f4f8', color: '#64748b', borderColor: '#e2e8f0' }
                            : { background: '#edf3ff', color: '#2463c7', borderColor: '#cfe0fb' }
                        }
                      >
                        {n.is_read ? 'Read' : 'Unread'}
                      </span>
                    </td>
                    <td>
                      <div className="actions">
                        {!n.is_read && (
                          <button type="button" className="secondary" onClick={() => markAsRead(n.id)}>
                            Mark read
                          </button>
                        )}
                        {n.link && (
                          <button type="button" className="secondary" onClick={() => handleOpenNotification(n)}>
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
        <Pagination
          currentPage={notifsPg.currentPage}
          totalItems={notifsPg.totalItems}
          pageSize={notifsPg.pageSize}
          onPageChange={notifsPg.setCurrentPage}
          onPageSizeChange={notifsPg.setPageSize}
        />

        <ConfirmModal
          isOpen={showClearConfirm}
          onClose={() => setShowClearConfirm(false)}
          onConfirm={() => {
            setShowClearConfirm(false);
            clearAll();
          }}
          title="Clear All Notifications"
          message="Remove all notifications from your list?"
          confirmLabel="Clear all"
          variant="danger"
        />
      </div>
    </div>
  );
}
