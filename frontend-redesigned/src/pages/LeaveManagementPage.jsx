import React, { useState, useEffect, useMemo } from 'react';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';

export default function LeaveManagementPage() {
  const { isAdmin } = useAuth();
  const [leaves, setLeaves] = useState([]);
  const [coverage, setCoverage] = useState([]);
  const [agents, setAgents] = useState([]);
  const [groups, setGroups] = useState([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Agent apply leave form
  const [showApplyModal, setShowApplyModal] = useState(false);
  const [applyForm, setApplyForm] = useState({
    agent_id: '',
    start_date: getServerYMD(),
    end_date: getServerYMD(),
    reason: '',
  });
  const [savingApply, setSavingApply] = useState(false);

  // Admin approve + coverage assignment modal
  const [reviewLeaveItem, setReviewLeaveItem] = useState(null);
  const [assignments, setAssignments] = useState({});
  const [savingReview, setSavingReview] = useState(false);

  // Reject confirm modal
  const [rejectTarget, setRejectTarget] = useState(null);

  const prefix = isAdmin ? '/admin' : '/agent';

  const loadData = async () => {
    try {
      const reqs = [api.get(`${prefix}/leaves`)];
      if (isAdmin) {
        reqs.push(api.get('/admin/users'));
        reqs.push(api.get('/admin/groups'));
      }
      const [lRes, uRes, gRes] = await Promise.all(reqs);
      if (lRes.data?.success) {
        setLeaves(lRes.data.leaves || []);
        setCoverage(lRes.data.coverage || []);
      }
      if (uRes?.data?.success) {
        setAgents((uRes.data.data || []).filter((u) => u.is_active && (u.role === 'COLLECTION_AGENT' || u.role === 'ADMIN' || u.role === 'SUPER_ADMIN')));
      }
      if (gRes?.data?.success) {
        setGroups(gRes.data.data || []);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load leave requests.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['leaves', 'agents', 'groups'], () => {
    loadData();
  });

  const handleApplySubmit = async (e) => {
    e.preventDefault();
    setError('');
    if (applyForm.end_date < applyForm.start_date) {
      setError('To date must be on or after From date.');
      return;
    }
    setSavingApply(true);
    try {
      await api.post(`${prefix}/leaves`, {
        ...(isAdmin && applyForm.agent_id ? { agent_id: Number(applyForm.agent_id) } : {}),
        start_date: applyForm.start_date,
        end_date: applyForm.end_date,
        reason: applyForm.reason.trim(),
      });
      setSuccess('Leave request submitted.');
      setShowApplyModal(false);
      setApplyForm({ agent_id: '', start_date: getServerYMD(), end_date: getServerYMD(), reason: '' });
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Could not submit leave request.'));
    } finally {
      setSavingApply(false);
    }
  };

  const openApproveModal = (leaveItem) => {
    setError('');
    const agentGroups = groups.filter((g) => {
      const ids = String(g.assigned_agent_ids || '').split(',').map((s) => Number(s.trim())).filter(Boolean);
      return ids.includes(Number(leaveItem.agent_id));
    });
    const initAssign = {};
    agentGroups.forEach((g) => {
      const fallback = agents.find((a) => Number(a.id) !== Number(leaveItem.agent_id));
      initAssign[g.id] = fallback ? String(fallback.id) : '';
    });
    setAssignments(initAssign);
    setReviewLeaveItem({ ...leaveItem, agentGroups });
  };

  const handleConfirmApprove = async (e) => {
    e.preventDefault();
    if (!reviewLeaveItem) return;
    setSavingReview(true);
    setError('');
    try {
      const payloadAssignments = (reviewLeaveItem.agentGroups || []).map((g) => ({
        group_id: Number(g.id),
        covering_agent_id: Number(assignments[g.id]),
      }));
      await api.put(`/admin/leaves/${reviewLeaveItem.id}/review`, {
        decision: 'APPROVED',
        assignments: payloadAssignments,
      });
      setSuccess('Leave approved successfully.');
      setReviewLeaveItem(null);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to approve leave.'));
    } finally {
      setSavingReview(false);
    }
  };

  const handleReject = async (leaveItem) => {
    try {
      await api.put(`/admin/leaves/${leaveItem.id}/review`, { decision: 'REJECTED' });
      setRejectTarget(null);
      setSuccess('Leave request rejected.');
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to reject leave.'));
      setRejectTarget(null);
    }
  };

  const filteredLeaves = useMemo(() => {
    return leaves.filter((l) => statusFilter === 'ALL' || String(l.status).toUpperCase() === statusFilter);
  }, [leaves, statusFilter]);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>{isAdmin ? 'Agent leave requests' : 'My leave requests'}</h3>
            <div className="muted">Review leave requests and assign route coverage</div>
          </div>
          <button type="button" onClick={() => { setError(''); setShowApplyModal(true); }}>
            + Apply for leave
          </button>
        </div>

        <div className="toolbar">
          <select value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses ({leaves.length})</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="REJECTED">Rejected</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Agent</th>
                <th>Leave date</th>
                <th>Reason</th>
                <th>Coverage</th>
                <th>Status</th>
                {isAdmin && <th>Action</th>}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={isAdmin ? 6 : 5} className="empty">Loading leave requests...</td></tr>
              ) : filteredLeaves.length === 0 ? (
                <tr><td colSpan={isAdmin ? 6 : 5} className="empty">No records yet</td></tr>
              ) : (
                filteredLeaves.map((x) => {
                  const covs = coverage.filter((c) => Number(c.leave_id) === Number(x.id));
                  return (
                    <tr key={x.id}>
                      <td><b>{x.agent_name || 'Agent'}</b></td>
                      <td>{formatDate(x.leave_date)}</td>
                      <td>{x.reason || '—'}</td>
                      <td>
                        {covs.length > 0
                          ? covs.map((c) => `${c.group_name} → ${c.covering_agent_name}`).join(', ')
                          : '—'}
                      </td>
                      <td><span className="pill">{x.status}</span></td>
                      {isAdmin && (
                        <td>
                          {x.status === 'PENDING' ? (
                            <div className="actions">
                              <button type="button" onClick={() => openApproveModal(x)}>
                                Approve
                              </button>
                              <button type="button" className="danger" onClick={() => setRejectTarget(x)}>
                                Reject
                              </button>
                            </div>
                          ) : (
                            '—'
                          )}
                        </td>
                      )}
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Apply Leave Modal */}
      {showApplyModal && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowApplyModal(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowApplyModal(false)}>✕</button>
              <h2>Apply for leave</h2>
            <form onSubmit={handleApplySubmit}>
              <div className="formgrid">
                {isAdmin && (
                  <div className="field">
                    <label>Agent *</label>
                    <select
                      required
                      value={applyForm.agent_id}
                      onChange={(e) => setApplyForm({ ...applyForm, agent_id: e.target.value })}
                    >
                      <option value="">Select agent</option>
                      {agents.filter((a) => a.role === 'COLLECTION_AGENT').map((a) => (
                        <option key={a.id} value={a.id}>{a.full_name}</option>
                      ))}
                    </select>
                  </div>
                )}

                <div className="field">
                  <label>From date *</label>
                  <input
                    type="date"
                    required
                    value={applyForm.start_date}
                    onChange={(e) => setApplyForm({ ...applyForm, start_date: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>To date *</label>
                  <input
                    type="date"
                    required
                    value={applyForm.end_date}
                    onChange={(e) => setApplyForm({ ...applyForm, end_date: e.target.value })}
                  />
                </div>

                <div className="field full">
                  <label>Reason *</label>
                  <input
                    required
                    value={applyForm.reason}
                    onChange={(e) => setApplyForm({ ...applyForm, reason: e.target.value })}
                    placeholder="Enter leave reason"
                  />
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={savingApply}>
                  {savingApply ? 'Submitting...' : 'Submit leave request'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowApplyModal(false)}>
                  Cancel
                </button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      {/* Approve + Route Coverage Modal */}
      {reviewLeaveItem && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">✓</div>
            <h3>Approve Leave · {reviewLeaveItem.agent_name}</h3>
            <div className="app-dialog-message">
              Date: {formatDate(reviewLeaveItem.leave_date)}
            </div>

            <form onSubmit={handleConfirmApprove} style={{ marginTop: 14 }}>
              {(reviewLeaveItem.agentGroups || []).length === 0 ? (
                <div className="muted" style={{ fontSize: 12 }}>
                  No dedicated routes assigned to this agent. Ready to approve.
                </div>
              ) : (
                <div style={{ display: 'grid', gap: 10 }}>
                  {reviewLeaveItem.agentGroups.map((g) => (
                    <div key={g.id} className="field">
                      <label>Covering agent for {g.group_name}</label>
                      <select
                        required
                        value={assignments[g.id] || ''}
                        onChange={(e) => setAssignments({ ...assignments, [g.id]: e.target.value })}
                      >
                        <option value="">Select covering staff</option>
                        {agents
                          .filter((a) => Number(a.id) !== Number(reviewLeaveItem.agent_id))
                          .map((a) => (
                            <option key={a.id} value={a.id}>{a.full_name}</option>
                          ))}
                      </select>
                    </div>
                  ))}
                </div>
              )}

              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setReviewLeaveItem(null)}>
                  Cancel
                </button>
                <button type="submit" disabled={savingReview}>
                  {savingReview ? 'Approving...' : 'Approve Leave'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(rejectTarget)}
        onClose={() => setRejectTarget(null)}
        onConfirm={() => handleReject(rejectTarget)}
        title="Reject Leave Request"
        message={`Reject leave request from ${rejectTarget?.agent_name} for ${formatDate(rejectTarget?.leave_date)}?`}
        confirmLabel="Reject Leave"
        variant="danger"
      />
    </>
  );
}
