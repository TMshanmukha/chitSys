import React, { useState, useEffect, useMemo } from 'react';
import api from '../api/client';
import { formatDateTime } from '../utils/dateUtils';
import Pagination, { usePagination } from '../components/Pagination';

export default function AuditLogsPage() {
  const [logs, setLogs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [activeTab, setActiveTab] = useState('LOGINS');
  const [searchQuery, setSearchQuery] = useState('');

  const fetchLogs = async (tab = activeTab) => {
    setLoading(true);
    try {
      const res = await api.get('/admin/audit-logs', {
        params: { category: tab === 'ALL' ? undefined : tab },
      });
      if (res.data?.success) setLogs(res.data.data || []);
    } catch (err) {
      console.error('Failed to load audit logs:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchLogs(activeTab);
  }, [activeTab]);

  const filteredLogs = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return logs;
    return logs.filter(
      (l) =>
        String(l.full_name || '').toLowerCase().includes(q) ||
        String(l.username || '').toLowerCase().includes(q) ||
        String(l.action || '').toLowerCase().includes(q) ||
        String(l.ip_address || '').toLowerCase().includes(q)
    );
  }, [logs, searchQuery]);

  const logsPg = usePagination(filteredLogs, 15, `${activeTab}|${searchQuery}`);

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Logs &amp; Audit ({filteredLogs.length})</h3>
          <div className="muted">Security logins and operational activity trail</div>
        </div>
        <button type="button" className="secondary" onClick={() => fetchLogs(activeTab)}>
          Refresh
        </button>
      </div>

      <div className="toolbar">
        <input
          type="search"
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          placeholder="Search user, action, IP..."
        />
        <select aria-label="Filter audit logs by type" value={activeTab} onChange={(e) => setActiveTab(e.target.value)}>
          <option value="LOGINS">Login Events</option>
          <option value="OPERATIONS">Operations</option>
          <option value="ALL">All Logs</option>
        </select>
      </div>

      <div className="tablewrap">
        <table>
          <thead>
            <tr>
              <th>Time</th>
              <th>User</th>
              <th>Action</th>
              <th>Resource</th>
              <th>IP Address</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={6} className="empty">Loading audit logs...</td></tr>
            ) : filteredLogs.length === 0 ? (
              <tr><td colSpan={6} className="empty">No records yet</td></tr>
            ) : (
              logsPg.paginatedItems.map((l) => (
                <tr key={l.id}>
                  <td>{formatDateTime(l.created_at)}</td>
                  <td><b>{l.full_name || l.username || 'System'}</b></td>
                  <td><span className="pill">{l.action}</span></td>
                  <td>{l.resource || '—'}</td>
                  <td>{l.ip_address || '—'}</td>
                  <td>{l.status || 'SUCCESS'}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      <Pagination
        currentPage={logsPg.currentPage}
        totalItems={logsPg.totalItems}
        pageSize={logsPg.pageSize}
        onPageChange={logsPg.setCurrentPage}
        onPageSizeChange={logsPg.setPageSize}
      />
    </div>
  );
}
