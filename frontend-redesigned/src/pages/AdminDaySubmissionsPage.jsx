import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AdminDaySubmissionsPage() {
  const [submissions, setSubmissions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Custom dialog states (no browser prompt/confirm)
  const [approveTarget, setApproveTarget] = useState(null);
  const [countedCash, setCountedCash] = useState('');
  const [countedUpi, setCountedUpi] = useState('');
  const [approveNote, setApproveNote] = useState('');
  const [rejectTarget, setRejectTarget] = useState(null);
  const [rejectNote, setRejectNote] = useState('');
  const [unlockTarget, setUnlockTarget] = useState(null);
  const [detailTarget, setDetailTarget] = useState(null);
  const [submitting, setSubmitting] = useState(false);

  const loadSubmissions = async () => {
    try {
      const res = await api.get('/admin/day-submissions');
      if (res.data?.success) {
        const list = res.data.data?.submissions ?? res.data.submissions ?? res.data.data;
        setSubmissions(Array.isArray(list) ? list : []);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load day close submissions.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadSubmissions();
  }, []);

  useRealtimeSync(['day_submissions', 'collections'], () => {
    loadSubmissions();
  });

  const openApproveDialog = (sub) => {
    setError('');
    setApproveTarget(sub);
    setCountedCash(String(sub.cash_collected || 0));
    setCountedUpi(String(sub.upi_collected || 0));
    setApproveNote('');
  };

  const handleApproveSubmit = async (e) => {
    e.preventDefault();
    if (!approveTarget) return;
    setSubmitting(true);
    setError('');
    try {
      await api.post(`/admin/day-submissions/${approveTarget.id}/approve`, {
        status: 'APPROVED',
        verified_cash_amount: Number(countedCash || 0),
        verified_upi_amount: Number(countedUpi || 0),
        admin_notes: approveNote.trim() || 'Verified and approved.',
      });
      setSuccess('Day closing approved and reconciled.');
      setApproveTarget(null);
      await loadSubmissions();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to approve day closing.'));
    } finally {
      setSubmitting(false);
    }
  };

  const handleRejectSubmit = async (e) => {
    e.preventDefault();
    if (!rejectTarget) return;
    setSubmitting(true);
    setError('');
    try {
      await api.post(`/admin/day-submissions/${rejectTarget.id}/approve`, {
        status: 'REJECTED_DISCREPANCY',
        verified_cash_amount: Number(rejectTarget.cash_collected || 0),
        verified_upi_amount: Number(rejectTarget.upi_collected || 0),
        admin_notes: rejectNote.trim() || 'Cash discrepancy flagged.',
      });
      setSuccess('Day closing marked with discrepancy.');
      setRejectTarget(null);
      setRejectNote('');
      await loadSubmissions();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to reject day closing.'));
    } finally {
      setSubmitting(false);
    }
  };

  const handleUnlock = async (sub) => {
    try {
      await api.post(`/admin/day-submissions/${sub.id}/unlock`);
      setUnlockTarget(null);
      setSuccess('Day closing unlocked for agent re-submission.');
      await loadSubmissions();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to unlock day closing.'));
      setUnlockTarget(null);
    }
  };

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return submissions.filter((s) => {
      if (statusFilter !== 'ALL' && String(s.status || '') !== statusFilter) return false;
      if (!q) return true;
      return (
        String(s.agent_name || '').toLowerCase().includes(q) ||
        String(s.work_date || '').toLowerCase().includes(q)
      );
    });
  }, [submissions, statusFilter, search]);

  const subsPg = usePagination(filtered, 10, `${statusFilter}|${search}`);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Agent cash handovers ({filtered.length})</h3>
            <p className="muted">
              Compare the cash physically received with the agent&apos;s automatically calculated collection total before approval.
            </p>
          </div>
          <button type="button" className="secondary" onClick={loadSubmissions}>
            Refresh
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search agent or date..."
          />
          <select aria-label="Filter day close submissions by status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="PENDING_APPROVAL">Pending Approval</option>
            <option value="APPROVED">Approved</option>
            <option value="REJECTED_DISCREPANCY">Discrepancy Flagged</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Agent</th>
                <th>Date</th>
                <th>Entries</th>
                <th>Cash</th>
                <th>UPI</th>
                <th>Calculated total</th>
                <th>Status</th>
                <th>Admin action</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={8} className="empty">Loading submissions...</td></tr>
              ) : filtered.length === 0 ? (
                <tr><td colSpan={8} className="empty">No records yet</td></tr>
              ) : (
                subsPg.paginatedItems.map((x) => (
                  <tr key={x.id}>
                    <td><b>{x.agent_name || 'Agent'}</b></td>
                    <td>{formatDate(x.work_date)}</td>
                    <td>{x.total_receipts || x.collections_count || 0}</td>
                    <td>{money(x.cash_collected)}</td>
                    <td>{money(x.upi_collected)}</td>
                    <td><b>{money(x.total_collected || (Number(x.cash_collected || 0) + Number(x.upi_collected || 0)))}</b></td>
                    <td><span className="pill">{x.status}</span></td>
                    <td>
                      <div className="actions">
                        <button type="button" className="secondary" onClick={() => setDetailTarget(x)}>
                          View
                        </button>
                        {x.status === 'PENDING_APPROVAL' ? (
                          <>
                            <button type="button" onClick={() => openApproveDialog(x)}>
                              Approve cash received
                            </button>
                            <button type="button" className="danger" onClick={() => { setRejectTarget(x); setRejectNote(''); }}>
                              Reject / discrepancy
                            </button>
                          </>
                        ) : (
                          <button type="button" className="secondary" onClick={() => setUnlockTarget(x)}>
                            Unlock
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={subsPg.currentPage}
          totalItems={subsPg.totalItems}
          pageSize={subsPg.pageSize}
          onPageChange={subsPg.setCurrentPage}
          onPageSizeChange={subsPg.setPageSize}
        />
      </div>

      {/* Custom Approve Dialog matching .app-dialog */}
      {approveTarget && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">✓</div>
            <h3>Approve Cash Handover</h3>
            <div className="app-dialog-message">
              Agent: {approveTarget.agent_name} · Date: {formatDate(approveTarget.work_date)}
            </div>
            <form onSubmit={handleApproveSubmit} style={{ marginTop: 12 }}>
              <div className="field">
                <label>Cash physically received (₹)</label>
                <input
                  type="number"
                  step="0.01"
                  required
                  value={countedCash}
                  onChange={(e) => setCountedCash(e.target.value)}
                />
              </div>
              <div className="field" style={{ marginTop: 10 }}>
                <label>UPI verified (₹)</label>
                <input
                  type="number"
                  step="0.01"
                  required
                  value={countedUpi}
                  onChange={(e) => setCountedUpi(e.target.value)}
                />
              </div>
              <div className="field" style={{ marginTop: 10 }}>
                <label>Admin note (optional)</label>
                <input
                  value={approveNote}
                  onChange={(e) => setApproveNote(e.target.value)}
                  placeholder="Optional remark"
                />
              </div>
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setApproveTarget(null)}>Cancel</button>
                <button type="submit" disabled={submitting}>
                  {submitting ? 'Approving...' : 'Approve & Close'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      {/* Custom Reject Dialog */}
      {rejectTarget && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">!</div>
            <h3>Flag Cash Discrepancy</h3>
            <div className="app-dialog-message">
              Enter the reason for mismatch or discrepancy for {rejectTarget.agent_name}.
            </div>
            <form onSubmit={handleRejectSubmit}>
              <input
                required
                value={rejectNote}
                onChange={(e) => setRejectNote(e.target.value)}
                placeholder="Reason for mismatch..."
              />
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setRejectTarget(null)}>Cancel</button>
                <button type="submit" className="danger" disabled={submitting}>
                  {submitting ? 'Saving...' : 'Flag Discrepancy'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      {/* Submission Details Modal */}
      {detailTarget && (
        <div className="app-dialog-backdrop" onClick={() => setDetailTarget(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">₹</div>
              <div className="app-dialog-head-copy">
                <h3>Day Close Details</h3>
                <div className="app-dialog-sub">{detailTarget.agent_name} · {formatDate(detailTarget.work_date)}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setDetailTarget(null)} aria-label="Close">
                ✕
              </button>
            </div>
            <div className="app-dialog-kv">
              <div className="app-dialog-row">
                <span>Agent</span>
                <b>{detailTarget.agent_name}</b>
              </div>
              <div className="app-dialog-row">
                <span>Date</span>
                <b>{formatDate(detailTarget.work_date)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Cash / UPI</span>
                <b>{money(detailTarget.cash_collected)} · UPI {money(detailTarget.upi_collected)} ({detailTarget.total_receipts || 0} receipts)</b>
              </div>
              <div className="app-dialog-row">
                <span>Status</span>
                <b>{detailTarget.status}{detailTarget.admin_notes ? ` · ${detailTarget.admin_notes}` : ''}</b>
              </div>
            </div>
            {Array.isArray(detailTarget.details?.collectionsList) && detailTarget.details.collectionsList.length > 0 && (
              <div className="tablewrap" style={{ maxHeight: 220, overflowY: 'auto', marginTop: 12 }}>
                <table>
                  <thead>
                    <tr>
                      <th>Member</th>
                      <th>Chit</th>
                      <th>Mode</th>
                      <th>Amount</th>
                    </tr>
                  </thead>
                  <tbody>
                    {detailTarget.details.collectionsList.map((entry, idx) => (
                      <tr key={entry.id || idx}>
                        <td><b>{entry.member_name || 'Member'}</b></td>
                        <td>{entry.group_name || 'Chit'}</td>
                        <td><span className="pill">{entry.payment_method || 'CASH'}</span></td>
                        <td className="positive"><b>{money(entry.amount)}</b></td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
            <div className="app-dialog-actions">
              <button type="button" className="secondary" onClick={() => setDetailTarget(null)}>Close</button>
            </div>
          </section>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(unlockTarget)}
        onClose={() => setUnlockTarget(null)}
        onConfirm={() => handleUnlock(unlockTarget)}
        title="Unlock Day Closing"
        message={`Unlock ${unlockTarget?.agent_name}'s day closing for ${formatDate(unlockTarget?.work_date)}?`}
        confirmLabel="Unlock"
      />
    </>
  );
}
