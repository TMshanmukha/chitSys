import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function PayoutsPage() {
  const [auctions, setAuctions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Mark Paid modal
  const [payoutTarget, setPayoutTarget] = useState(null);
  const [payoutRef, setPayoutRef] = useState('');
  const [saving, setSaving] = useState(false);

  const loadData = async () => {
    try {
      const res = await api.get('/admin/auctions');
      if (res.data?.success) setAuctions(res.data.data || []);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load payouts.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['auctions', 'groups'], () => {
    loadData();
  });

  const handleConfirmPayout = async (e) => {
    e.preventDefault();
    if (!payoutTarget) return;
    setSaving(true);
    setError('');
    try {
      await api.put(`/admin/auctions/${payoutTarget.id}/payout`, {
        payout_status: 'DISBURSED',
        payout_reference: payoutRef.trim() || 'Paid',
      });
      setSuccess(`Payout marked as Disbursed for ${payoutTarget.winner_name}.`);
      setPayoutTarget(null);
      setPayoutRef('');
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update payout.'));
    } finally {
      setSaving(false);
    }
  };

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return auctions.filter((x) => {
      if (statusFilter !== 'ALL' && String(x.payout_status || 'PENDING') !== statusFilter) return false;
      if (!q) return true;
      return (
        String(x.winner_name || '').toLowerCase().includes(q) ||
        String(x.group_name || '').toLowerCase().includes(q) ||
        String(x.payout_reference || '').toLowerCase().includes(q)
      );
    });
  }, [auctions, statusFilter, search]);

  const totalPaid = auctions.filter((a) => a.payout_status === 'DISBURSED').reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);
  const totalPending = auctions.filter((a) => a.payout_status !== 'DISBURSED').reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <small>Total Payout Entries</small>
          <div className="metric">{auctions.length}</div>
        </div>
        <div className="card">
          <small>Total Payouts Paid</small>
          <div className="metric positive">{money(totalPaid)}</div>
        </div>
        <div className="card">
          <small>Pending Disbursement</small>
          <div className="metric negative">{money(totalPending)}</div>
        </div>
        <div className="card">
          <small>Paid Count</small>
          <div className="metric">{auctions.filter((a) => a.payout_status === 'DISBURSED').length}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Payout register ({filtered.length})</h3>
            <div className="muted">Track and confirm prize payouts from conducted auctions</div>
          </div>
          <button type="button" className="secondary" onClick={loadData}>
            Refresh
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search winner, chit, or reference..."
          />
          <select value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="DISBURSED">Disbursed (Paid)</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Auction / Round</th>
                <th>Pole / Draw</th>
                <th>Member</th>
                <th>Chit</th>
                <th>Amount</th>
                <th>Reference</th>
                <th>Status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={9} className="empty">Loading payouts...</td></tr>
              ) : filtered.length === 0 ? (
                <tr><td colSpan={9} className="empty">No records yet</td></tr>
              ) : (
                filtered.map((x) => (
                  <tr key={x.id}>
                    <td>{formatDate(x.auction_date)}</td>
                    <td>Period {x.period_number}</td>
                    <td>Draw #{x.draw_number || 1}</td>
                    <td><b>{x.winner_name || '—'}</b></td>
                    <td>{x.group_name}</td>
                    <td><b>{money(x.net_payable_amount)}</b></td>
                    <td>{x.payout_reference || '—'}</td>
                    <td><span className="pill">{x.payout_status === 'DISBURSED' ? 'Paid' : (x.payout_status || 'Pending')}</span></td>
                    <td>
                      {x.payout_status !== 'DISBURSED' ? (
                        <button
                          type="button"
                          className="secondary"
                          onClick={() => { setPayoutTarget(x); setPayoutRef(''); }}
                        >
                          Mark Paid
                        </button>
                      ) : (
                        <span className="positive">Confirmed</span>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {payoutTarget && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">₹</div>
            <h3>Confirm Prize Payout</h3>
            <div className="app-dialog-message">
              Member: {payoutTarget.winner_name} · {payoutTarget.group_name} · {money(payoutTarget.net_payable_amount)}
            </div>
            <form onSubmit={handleConfirmPayout}>
              <input
                value={payoutRef}
                onChange={(e) => setPayoutRef(e.target.value)}
                placeholder="Payment reference (UPI / Cheque / Cash)"
              />
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setPayoutTarget(null)}>Cancel</button>
                <button type="submit" disabled={saving}>
                  {saving ? 'Saving...' : 'Mark Paid'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
    </>
  );
}
