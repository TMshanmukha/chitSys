import React, { useState, useEffect, useMemo } from 'react';
import api from '../api/client';
import { useRealtimeSync } from '../context/RealtimeContext';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

const formatHandoverStatus = (raw) => {
  const s = String(raw || '').toUpperCase();
  if (s === 'APPROVED') return 'Approved';
  if (s === 'PENDING_APPROVAL') return 'Pending Approval';
  if (s === 'REJECTED_DISCREPANCY' || s === 'REJECTED') return 'Discrepancy';
  return raw || 'Not submitted';
};

export default function AgentDayClosingPage() {
  const [workDate, setWorkDate] = useState(getServerYMD());
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [showConfirmModal, setShowConfirmModal] = useState(false);
  const [data, setData] = useState(null);
  const [agentNotes, setAgentNotes] = useState('');
  const [error, setError] = useState('');
  const [successMsg, setSuccessMsg] = useState('');

  const fetchDayData = async (date) => {
    try {
      setLoading(true);
      setError('');
      const targetDate = date || workDate;
      try {
        const res = await api.get(`/agent/day-preview?date=${targetDate}`);
        if (res.data?.success) {
          setData(res.data.data);
          return;
        }
      } catch (previewErr) {
        const subRes = await api.get(`/agent/day-submissions?date=${targetDate}`);
        if (subRes.data?.success && subRes.data.data?.length > 0) {
          const s = subRes.data.data[0];
          setData({
            workDate: targetDate,
            isSubmitted: true,
            submission: s,
            cashCollected: s.cash_collected,
            upiCollected: s.upi_collected,
            totalCollected: s.total_collected,
            totalReceipts: s.total_receipts,
            collectionsList: s.details?.collectionsList || [],
            chitBreakdown: s.details?.chitBreakdown || [],
          });
          return;
        }
        throw previewErr;
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Could not load shift records.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchDayData(workDate);
  }, [workDate]);

  useRealtimeSync(['day_closing', 'collections'], () => {
    fetchDayData(workDate);
  });

  const executeSubmitDayWork = async () => {
    setShowConfirmModal(false);
    try {
      setSubmitting(true);
      setError('');
      setSuccessMsg('');
      const res = await api.post('/agent/day-submit', {
        work_date: workDate,
        agent_notes: agentNotes.trim(),
      });
      if (res.data?.success) {
        setSuccessMsg(res.data.message || 'Day closing submitted to administrator.');
        await fetchDayData(workDate);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to submit day closing.'));
    } finally {
      setSubmitting(false);
    }
  };

  const submission = data?.submission;
  const rawStatus = submission?.status || 'Not submitted';
  const statusLabel = formatHandoverStatus(rawStatus);
  const totalCollected = Number(data?.totalCollected || 0);
  const cashCollected = Number(data?.cashCollected || 0);
  const upiCollected = Number(data?.upiCollected || 0);
  const totalReceipts = Number(data?.totalReceipts || 0);

  const entries = useMemo(() => {
    const direct =
      (Array.isArray(data?.collectionsList) && data.collectionsList.length > 0 && data.collectionsList) ||
      (Array.isArray(data?.collections) && data.collections.length > 0 && data.collections) ||
      (Array.isArray(submission?.details?.collectionsList) && submission.details.collectionsList.length > 0 && submission.details.collectionsList) ||
      [];
    if (direct.length > 0) return direct;

    // Fallback: flatten paidMembers from chitBreakdown if a legacy submission lacks collectionsList
    const breakdown = data?.chitBreakdown || submission?.details?.chitBreakdown || [];
    const flattened = [];
    for (const grp of breakdown) {
      for (const pm of grp.paidMembers || []) {
        flattened.push({
          id: `bd-${grp.groupId}-${pm.memberId || flattened.length}`,
          member_name: pm.memberName || pm.full_name,
          group_name: grp.groupName || grp.group_name,
          payment_method: pm.paymentMethod || 'CASH',
          amount: pm.amount || 0,
          payment_reference: pm.receiptNumber || '',
          notes: pm.notes || '',
        });
      }
    }
    return flattened;
  }, [data, submission]);

  const entriesPg = usePagination(entries, 10, workDate);
  const locked = Boolean(submission && !['REJECTED_DISCREPANCY', 'Mismatch', 'Rejected'].includes(rawStatus));

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Daily collection handover</h3>
          <div className="muted">Review today&apos;s collected cash and submit to administrator</div>
        </div>
      </div>

      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {successMsg && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{successMsg}</div>}

      <div className="toolbar">
        <label htmlFor="dayCloseDateInput" style={{ display: 'flex', alignItems: 'center', gap: 10, fontSize: 12, fontWeight: 700, whiteSpace: 'nowrap' }}>
          <span>Collection date</span>
          <input
            id="dayCloseDateInput"
            type="date"
            aria-label="Collection date"
            value={workDate}
            onChange={(e) => setWorkDate(e.target.value)}
            style={{ width: 'auto', minWidth: 160 }}
          />
        </label>
      </div>

      <div className="cards">
        <div className="card">
          <span className="card-scope today">Daily</span>
          <small>Collection entries</small>
          <div className="metric">{loading ? '...' : totalReceipts}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Daily</span>
          <small>Cash collected</small>
          <div className="metric">{loading ? '...' : money(cashCollected)}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Daily</span>
          <small>UPI / Online</small>
          <div className="metric">{loading ? '...' : money(upiCollected)}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Daily</span>
          <small>Handover status</small>
          <div className="metric" style={{ fontSize: 18 }}>{statusLabel}</div>
        </div>
      </div>

      <h3>Collection details ({entries.length})</h3>
      <div className="tablewrap">
        <table>
          <thead>
            <tr>
              <th>Member</th>
              <th>Chit group</th>
              <th>Mode</th>
              <th>Amount</th>
              <th>Reference</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={5} className="empty">Loading collections...</td></tr>
            ) : entries.length === 0 ? (
              <tr><td colSpan={5} className="empty">No collection entries for this date</td></tr>
            ) : (
              entriesPg.paginatedItems.map((x) => (
                <tr key={x.id}>
                  <td><b>{x.member_name || 'Member'}</b></td>
                  <td>{x.group_name || 'Chit'}</td>
                  <td><span className="pill">{x.payment_method || 'CASH'}</span></td>
                  <td className="positive"><b>{money(x.amount)}</b></td>
                  <td>{x.notes || x.payment_reference || x.receipt_number || '—'}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      <Pagination
        currentPage={entriesPg.currentPage}
        totalItems={entriesPg.totalItems}
        pageSize={entriesPg.pageSize}
        onPageChange={entriesPg.setCurrentPage}
        onPageSizeChange={entriesPg.setPageSize}
      />

      <div className="note">
        Count the cash collected and hand it to the administrator. The system calculates the total ({money(totalCollected)}) automatically from your saved collection entries.
      </div>

      <div className="field" style={{ maxWidth: 500, marginBottom: 12 }}>
        <label htmlFor="dayCloseNotesInput">Handover notes (optional)</label>
        <input
          id="dayCloseNotesInput"
          value={agentNotes}
          onChange={(e) => setAgentNotes(e.target.value)}
          placeholder="Optional remark for admin"
          disabled={locked}
        />
      </div>

      <button
        type="button"
        disabled={locked || submitting || totalReceipts === 0}
        onClick={() => setShowConfirmModal(true)}
      >
        {submitting
          ? 'Submitting...'
          : locked
          ? `Day close (${statusLabel})`
          : 'Submit collected amount to admin'}
      </button>

      {submission && (
        <p className="muted" style={{ marginTop: 10 }}>
          Latest submission: {money(submission.total_collected ?? totalCollected)} · {statusLabel}
          {submission.admin_notes || submission.adminNotes ? ` · ${submission.admin_notes || submission.adminNotes}` : ''}
        </p>
      )}

      <ConfirmModal
        isOpen={showConfirmModal}
        onClose={() => setShowConfirmModal(false)}
        onConfirm={executeSubmitDayWork}
        title="Confirm Cash Handover"
        message={`Submit ${money(totalCollected)} (Cash: ${money(cashCollected)}, UPI: ${money(upiCollected)}) for ${formatDate(workDate)} to admin?`}
        confirmLabel="Submit Handover"
      />
    </div>
  );
}
