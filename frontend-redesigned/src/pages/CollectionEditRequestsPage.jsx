import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function CollectionEditRequestsPage() {
  const [requests, setRequests] = useState([]);
  const [loading, setLoading] = useState(true);
  const [filterStatus, setFilterStatus] = useState('ALL');
  const [searchTerm, setSearchTerm] = useState('');
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');

  const [actionModal, setActionModal] = useState({
    isOpen: false,
    type: 'APPROVE',
    request: null,
    adminNotes: '',
    submitting: false,
  });

  const fetchRequests = async () => {
    try {
      const res = await api.get('/admin/collection-edits');
      if (res.data?.success) setRequests(res.data.data || []);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load collection edit requests.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchRequests();
  }, []);

  useRealtimeSync(['collection_edits', 'collections'], () => {
    fetchRequests();
  });

  const filteredRequests = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    return requests.filter((r) => {
      if (filterStatus !== 'ALL' && r.status !== filterStatus) return false;
      if (!q) return true;
      return (
        String(r.agent_name || '').toLowerCase().includes(q) ||
        String(r.member_name || '').toLowerCase().includes(q) ||
        String(r.group_name || '').toLowerCase().includes(q) ||
        String(r.receipt_number || '').toLowerCase().includes(q)
      );
    });
  }, [requests, filterStatus, searchTerm]);

  const editReqsPg = usePagination(filteredRequests, 10, `${filterStatus}|${searchTerm}`);

  const submitAction = async (e) => {
    e.preventDefault();
    if (!actionModal.request) return;
    setActionModal((p) => ({ ...p, submitting: true }));
    setError('');
    try {
      const endpoint =
        actionModal.type === 'APPROVE'
          ? `/admin/collection-edits/${actionModal.request.id}/approve`
          : `/admin/collection-edits/${actionModal.request.id}/reject`;
      await api.put(endpoint, { admin_notes: actionModal.adminNotes });
      setMessage(
        actionModal.type === 'APPROVE'
          ? 'Collection edit request approved.'
          : 'Collection edit request rejected.'
      );
      setActionModal({ isOpen: false, type: 'APPROVE', request: null, adminNotes: '', submitting: false });
      await fetchRequests();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Action failed.'));
      setActionModal((p) => ({ ...p, submitting: false }));
    }
  };

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {message && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{message}</div>}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Collection edit requests ({filteredRequests.length})</h3>
            <div className="muted">Review agent requests to update or correct collection entries</div>
          </div>
          <button type="button" className="secondary" onClick={fetchRequests}>
            Refresh
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            placeholder="Search agent, member, chit, receipt..."
          />
          <select aria-label="Filter edit requests by status" value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="REJECTED">Rejected</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Agent</th>
                <th>Member &amp; Chit</th>
                <th>Original</th>
                <th>Requested</th>
                <th>Reason</th>
                <th>Status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={8} className="empty">Loading requests...</td></tr>
              ) : filteredRequests.length === 0 ? (
                <tr><td colSpan={8} className="empty">No records yet</td></tr>
              ) : (
                editReqsPg.paginatedItems.map((r) => (
                  <tr key={r.id}>
                    <td>{formatDate(r.created_at)}</td>
                    <td><b>{r.agent_name || 'Agent'}</b></td>
                    <td>
                      <b>{r.member_name}</b>
                      <div className="muted" style={{ fontSize: 11 }}>{r.group_name}</div>
                    </td>
                    <td>{money(r.original_amount)}</td>
                    <td><b>{money(r.requested_amount)}</b></td>
                    <td>{r.reason || '—'}</td>
                    <td><span className="pill">{r.status}</span></td>
                    <td>
                      {r.status === 'PENDING' ? (
                        <div className="actions">
                          <button
                            type="button"
                            onClick={() => setActionModal({ isOpen: true, type: 'APPROVE', request: r, adminNotes: 'Approved.', submitting: false })}
                          >
                            Approve
                          </button>
                          <button
                            type="button"
                            className="danger"
                            onClick={() => setActionModal({ isOpen: true, type: 'REJECT', request: r, adminNotes: 'Rejected.', submitting: false })}
                          >
                            Reject
                          </button>
                        </div>
                      ) : (
                        r.admin_notes || '—'
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={editReqsPg.currentPage}
          totalItems={editReqsPg.totalItems}
          pageSize={editReqsPg.pageSize}
          onPageChange={editReqsPg.setCurrentPage}
          onPageSizeChange={editReqsPg.setPageSize}
        />
      </div>

      {actionModal.isOpen && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">{actionModal.type === 'APPROVE' ? '✓' : '!'}</div>
            <h3>{actionModal.type === 'APPROVE' ? 'Approve Edit Request' : 'Reject Edit Request'}</h3>
            <div className="app-dialog-message">
              {actionModal.request?.member_name}: {money(actionModal.request?.original_amount)} → {money(actionModal.request?.requested_amount)}
            </div>
            <form onSubmit={submitAction}>
              <input
                value={actionModal.adminNotes}
                onChange={(e) => setActionModal((p) => ({ ...p, adminNotes: e.target.value }))}
                placeholder="Admin note..."
              />
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setActionModal((p) => ({ ...p, isOpen: false }))}>
                  Cancel
                </button>
                <button type="submit" className={actionModal.type === 'REJECT' ? 'danger' : ''} disabled={actionModal.submitting}>
                  {actionModal.submitting ? 'Saving...' : actionModal.type === 'APPROVE' ? 'Approve' : 'Reject'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
    </>
  );
}
