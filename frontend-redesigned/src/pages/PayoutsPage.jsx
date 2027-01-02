import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function PayoutsPage() {
  const [auctions, setAuctions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Create payout from auction (#modal matching chit_manager_redesigned.html openForm('payout'))
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [createForm, setCreateForm] = useState({
    auction_id: '',
    date: getServerYMD(),
    amount: '',
    ref: '',
    status: 'DISBURSED',
  });

  // Mark Paid quick dialog
  const [payoutTarget, setPayoutTarget] = useState(null);
  const [payoutRef, setPayoutRef] = useState('');
  const [saving, setSaving] = useState(false);

  const loadData = async () => {
    try {
      const res = await api.get('/admin/auctions');
      if (res.data?.success) setAuctions(Array.isArray(res.data.data) ? res.data.data : []);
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

  const pendingAuctions = useMemo(
    () => auctions.filter((a) => a.payout_status !== 'DISBURSED'),
    [auctions]
  );

  const openCreatePayout = () => {
    setError('');
    const first = pendingAuctions[0] || auctions[0];
    setCreateForm({
      auction_id: first ? String(first.id) : '',
      date: getServerYMD(),
      amount: first ? String(first.net_payable_amount || '') : '',
      ref: '',
      status: 'DISBURSED',
    });
    setShowCreateModal(true);
  };

  const handleCreateSubmit = async (e) => {
    e.preventDefault();
    if (!createForm.auction_id) {
      setError('Please select an auction first.');
      return;
    }
    setSaving(true);
    setError('');
    try {
      await api.put(`/admin/auctions/${createForm.auction_id}/payout`, {
        payout_status: createForm.status,
        payout_reference: createForm.ref.trim() || (createForm.status === 'DISBURSED' ? 'Paid' : 'Pending'),
      });
      setSuccess('Payout status saved.');
      setShowCreateModal(false);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save payout.'));
    } finally {
      setSaving(false);
    }
  };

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
      setSuccess(`Payout marked as Paid for ${payoutTarget.winner_name}.`);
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

  const payoutsPg = usePagination(filtered, 10, `${statusFilter}|${search}`);

  const totalPaid = auctions.filter((a) => a.payout_status === 'DISBURSED').reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);
  const totalPending = auctions.filter((a) => a.payout_status !== 'DISBURSED').reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Total Payout Entries</small>
          <div className="metric">{auctions.length}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Total Payouts Paid</small>
          <div className="metric positive">{money(totalPaid)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Pending</span>
          <small>Pending Disbursement</small>
          <div className="metric negative">{money(totalPending)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Paid Count</small>
          <div className="metric">{auctions.filter((a) => a.payout_status === 'DISBURSED').length}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Payout register</h3>
            <div className="muted">Create a separate payout for each auction pole. Only Paid payouts update the passbook.</div>
          </div>
          <button type="button" onClick={openCreatePayout}>
            + Create payout from auction
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search winner, chit, or reference..."
          />
          <select aria-label="Filter payouts by status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="PENDING">Pending</option>
            <option value="APPROVED">Approved</option>
            <option value="DISBURSED">Paid</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Auction</th>
                <th>Pole</th>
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
                payoutsPg.paginatedItems.map((x) => (
                  <tr key={x.id}>
                    <td>{formatDate(x.auction_date)}</td>
                    <td>Period {x.period_number}</td>
                    <td>pole{x.draw_number || 1}</td>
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
                        <span className="positive">Paid</span>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={payoutsPg.currentPage}
          totalItems={payoutsPg.totalItems}
          pageSize={payoutsPg.pageSize}
          onPageChange={payoutsPg.setCurrentPage}
          onPageSizeChange={payoutsPg.setPageSize}
        />
      </div>

      {/* Create payout from auction (#modal matching chit_manager_redesigned.html) */}
      {showCreateModal && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowCreateModal(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowCreateModal(false)}>✕</button>
              <h2>Add Payout</h2>
              <form onSubmit={handleCreateSubmit}>
                <div className="formgrid">
                  <div className="field full">
                    <label>Auction result *</label>
                    <select
                      aria-label="Auction result"
                      required
                      value={createForm.auction_id}
                      onChange={(e) => {
                        const a = auctions.find((x) => String(x.id) === String(e.target.value));
                        setCreateForm({
                          ...createForm,
                          auction_id: e.target.value,
                          amount: a ? String(a.net_payable_amount || '') : '',
                        });
                      }}
                    >
                      <option value="">Select</option>
                      {auctions.map((a) => (
                        <option key={a.id} value={a.id}>
                          {a.group_name} · Period {a.period_number} (Pole {a.draw_number || 1}) · {a.winner_name} · {money(a.net_payable_amount)}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="field">
                    <label>Payout date *</label>
                    <input
                      type="date"
                      required
                      value={createForm.date}
                      onChange={(e) => setCreateForm({ ...createForm, date: e.target.value })}
                    />
                  </div>

                  <div className="field">
                    <label>Actual amount paid (₹) *</label>
                    <input
                      type="number"
                      step="0.01"
                      required
                      value={createForm.amount}
                      onChange={(e) => setCreateForm({ ...createForm, amount: e.target.value })}
                    />
                  </div>

                  <div className="field">
                    <label>Payment reference</label>
                    <input
                      value={createForm.ref}
                      onChange={(e) => setCreateForm({ ...createForm, ref: e.target.value })}
                      placeholder="UPI / Cheque / Cash receipt"
                    />
                  </div>

                  <div className="field">
                    <label>Payment status *</label>
                    <select
                      aria-label="Payment status"
                      value={createForm.status}
                      onChange={(e) => setCreateForm({ ...createForm, status: e.target.value })}
                    >
                      <option value="DISBURSED">Paid</option>
                      <option value="PENDING">Pending</option>
                    </select>
                  </div>
                </div>

                <div className="actions">
                  <button type="button" className="secondary" onClick={() => setShowCreateModal(false)}>Cancel</button>
                  <button type="submit" disabled={saving}>{saving ? 'Saving...' : 'Save Payout'}</button>
                </div>
              </form>
            </div>
          </div>
        </div>
      )}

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
