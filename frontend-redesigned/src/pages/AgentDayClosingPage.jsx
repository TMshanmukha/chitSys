import React, { useState, useEffect } from 'react';
import api from '../api/client';
import { useRealtimeSync } from '../context/RealtimeContext';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import ConfirmModal from '../components/ConfirmModal';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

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
  const status = submission?.status || 'Not submitted';
  const totalCollected = Number(data?.totalCollected || 0);
  const cashCollected = Number(data?.cashCollected || 0);
  const upiCollected = Number(data?.upiCollected || 0);
  const totalReceipts = Number(data?.totalReceipts || 0);
  const entries = data?.collectionsList || data?.collections || [];
  const locked = Boolean(submission && !['REJECTED_DISCREPANCY', 'Mismatch', 'Rejected'].includes(submission.status));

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
        <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 12, fontWeight: 700 }}>
          <span>Collection date</span>
          <input
            type="date"
            value={workDate}
            onChange={(e) => setWorkDate(e.target.value)}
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
          <div className="metric" style={{ fontSize: 18 }}>{status}</div>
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
              entries.map((x) => (
                <tr key={x.id}>
                  <td><b>{x.member_name || 'Member'}</b></td>
                  <td>{x.group_name || 'Chit'}</td>
                  <td><span className="pill">{x.payment_method || 'CASH'}</span></td>
                  <td className="positive"><b>{money(x.amount)}</b></td>
                  <td>{x.notes || x.payment_reference || '—'}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <div className="note">
        Count the cash collected and hand it to the administrator. The system calculates the total ({money(totalCollected)}) automatically from your saved collection entries.
      </div>

      <div className="field" style={{ maxWidth: 500, marginBottom: 12 }}>
        <label>Handover notes (optional)</label>
        <input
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
          ? `Day close (${status})`
          : 'Submit collected amount to admin'}
      </button>

      {submission && (
        <p className="muted" style={{ marginTop: 10 }}>
          Latest submission: {money(submission.total_collected)} · {submission.status}
          {submission.admin_notes ? ` · ${submission.admin_notes}` : ''}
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
