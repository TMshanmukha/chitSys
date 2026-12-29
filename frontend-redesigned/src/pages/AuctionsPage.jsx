import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AuctionsPage() {
  const [auctions, setAuctions] = useState([]);
  const [groups, setGroups] = useState([]);
  const [summary, setSummary] = useState({});
  const [schemeMembers, setSchemeMembers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [groupFilter, setGroupFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Auction entry workspace state
  const [showEntry, setShowEntry] = useState(false);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    group_id: '',
    period_number: '1',
    auction_date: getServerYMD(),
    auction_type: 'AUCTION',
    custom_pool_amount: '',
    winning_member_id: '',
    winning_ticket_number: '1',
    bid_discount: '0',
    commission_percent: '5',
    enable_draw2: false,
    draw2_member_id: '',
    draw2_ticket_number: '1',
    draw2_bid_discount: '0',
    draw2_commission_percent: '5',
    notes: '',
  });

  // Payout modal state
  const [payoutTarget, setPayoutTarget] = useState(null);
  const [payoutRef, setPayoutRef] = useState('');
  const [savingPayout, setSavingPayout] = useState(false);

  const loadData = async () => {
    try {
      const [aRes, gRes, sRes] = await Promise.all([
        api.get('/admin/auctions'),
        api.get('/admin/groups'),
        api.get('/admin/auctions/summary'),
      ]);
      if (aRes.data?.success) setAuctions(aRes.data.data || []);
      if (gRes.data?.success) setGroups(gRes.data.data || []);
      if (sRes.data?.success) setSummary(sRes.data.data || {});
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load auctions.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['auctions', 'groups', 'members', 'collections'], () => {
    loadData();
  });

  const handleGroupChange = async (gid) => {
    const grp = groups.find((g) => String(g.id) === String(gid));
    const existingForGroup = auctions.filter((a) => String(a.group_id) === String(gid));
    const nextPeriod = existingForGroup.length
      ? Math.max(...existingForGroup.map((a) => Number(a.period_number || 0))) + 1
      : 1;

    setForm((prev) => ({
      ...prev,
      group_id: gid,
      period_number: String(nextPeriod),
      auction_type: grp?.chit_type === 'DOUBLE_CHIT' ? 'DOUBLE_CHIT_DRAW' : 'AUCTION',
      custom_pool_amount: String(grp?.total_pool_amount || ''),
      commission_percent: String(grp?.foreman_commission_percent ?? 5),
      draw2_commission_percent: String(grp?.foreman_commission_percent ?? 5),
      winning_member_id: '',
      draw2_member_id: '',
    }));

    if (!gid) {
      setSchemeMembers([]);
      return;
    }
    try {
      const res = await api.get(`/admin/groups/${gid}`);
      if (res.data?.success) {
        setSchemeMembers(res.data.data?.members || []);
      }
    } catch {
      setSchemeMembers([]);
    }
  };

  const openEntryWorkspace = () => {
    setError('');
    setForm({
      group_id: '',
      period_number: '1',
      auction_date: getServerYMD(),
      auction_type: 'AUCTION',
      custom_pool_amount: '',
      winning_member_id: '',
      winning_ticket_number: '1',
      bid_discount: '0',
      commission_percent: '5',
      enable_draw2: false,
      draw2_member_id: '',
      draw2_ticket_number: '1',
      draw2_bid_discount: '0',
      draw2_commission_percent: '5',
      notes: '',
    });
    setSchemeMembers([]);
    setShowEntry(true);
  };

  // Live dynamic calculation preview
  const poolAmt = Number(form.custom_pool_amount || 0);
  const bid1 = Number(form.bid_discount || 0);
  const rate1 = Number(form.commission_percent || 0);
  const comm1 = Math.round((poolAmt * rate1) / 100);
  const payout1 = Math.max(0, poolAmt - bid1 - comm1);
  const dividend1 = Math.max(0, bid1);

  const bid2 = Number(form.draw2_bid_discount || 0);
  const rate2 = Number(form.draw2_commission_percent || 0);
  const comm2 = form.enable_draw2 ? Math.round((poolAmt * rate2) / 100) : 0;
  const payout2 = form.enable_draw2 ? Math.max(0, poolAmt - bid2 - comm2) : 0;

  const handleConductSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setSaving(true);
    try {
      const winner1 = schemeMembers.find((m) => Number(m.member_id || m.id) === Number(form.winning_member_id));
      const winner2 = schemeMembers.find((m) => Number(m.member_id || m.id) === Number(form.draw2_member_id));

      const payload = {
        group_id: Number(form.group_id),
        period_number: parseInt(form.period_number, 10) || 1,
        draw_number: 1,
        auction_type: form.auction_type,
        winning_member_id: Number(form.winning_member_id),
        winning_ticket_number: parseInt(winner1?.ticket_number || form.winning_ticket_number || '1', 10),
        bid_discount: bid1,
        auction_date: form.auction_date,
        pool_source: 'REGULAR',
        custom_pool_amount: poolAmt,
        custom_commission_percent: rate1,
        custom_foreman_commission: comm1,
        custom_net_payable: payout1,
        notes: form.notes.trim() || null,
        conduct_draw2: Boolean(form.enable_draw2 && form.draw2_member_id),
        draw2: form.enable_draw2 && form.draw2_member_id
          ? {
              winning_member_id: Number(form.draw2_member_id),
              winning_ticket_number: parseInt(winner2?.ticket_number || form.draw2_ticket_number || '1', 10),
              pool_amount: poolAmt,
              bid_discount: bid2,
              custom_commission_percent: rate2,
              custom_foreman_commission: comm2,
              custom_net_payable: payout2,
              notes: form.notes.trim() || null,
            }
          : null,
      };

      await api.post('/admin/auctions', payload);
      setSuccess('Auction recorded successfully.');
      setShowEntry(false);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to record auction.'));
    } finally {
      setSaving(false);
    }
  };

  const handlePayoutSubmit = async (e) => {
    e.preventDefault();
    if (!payoutTarget) return;
    setSavingPayout(true);
    setError('');
    try {
      await api.put(`/admin/auctions/${payoutTarget.id}/payout`, {
        payout_status: 'DISBURSED',
        payout_reference: payoutRef.trim() || 'Paid',
      });
      setSuccess('Auction payout marked as Disbursed.');
      setPayoutTarget(null);
      setPayoutRef('');
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update payout status.'));
    } finally {
      setSavingPayout(false);
    }
  };

  const filteredAuctions = useMemo(() => {
    const q = search.trim().toLowerCase();
    return auctions.filter((a) => {
      if (groupFilter !== 'ALL' && String(a.group_id) !== String(groupFilter)) return false;
      if (!q) return true;
      return (
        String(a.group_name || '').toLowerCase().includes(q) ||
        String(a.winner_name || '').toLowerCase().includes(q)
      );
    });
  }, [auctions, groupFilter, search]);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <small>Auctions Conducted</small>
          <div className="metric">{summary.totalAuctionsCount || 0}</div>
        </div>
        <div className="card">
          <small>Dividends Distributed</small>
          <div className="metric positive">{money(summary.totalDividendsGenerated)}</div>
        </div>
        <div className="card">
          <small>Prize Money Awarded</small>
          <div className="metric">{money(summary.totalPrizeMoneyDisbursed)}</div>
        </div>
        <div className="card">
          <small>Chit Pool Reserve</small>
          <div className="metric">{money(summary.totalDoubleChitReserve)}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Auction register ({filteredAuctions.length})</h3>
            <div className="muted">Record single or double-pole draws with commission and payouts</div>
          </div>
          <button type="button" onClick={openEntryWorkspace}>
            + Record auction
          </button>
        </div>

        <div className="toolbar">
          <select value={groupFilter} onChange={(e) => setGroupFilter(e.target.value)}>
            <option value="ALL">All Chit Groups</option>
            {groups.map((g) => (
              <option key={g.id} value={g.id}>{g.group_name}</option>
            ))}
          </select>
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search winner or chit..."
          />
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Chit</th>
                <th>Round</th>
                <th>Winner</th>
                <th>Bid Discount</th>
                <th>Commission</th>
                <th>Net Payout</th>
                <th>Dividend / Reserve</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={10} className="empty">Loading auctions...</td></tr>
              ) : filteredAuctions.length === 0 ? (
                <tr><td colSpan={10} className="empty">No records yet</td></tr>
              ) : (
                filteredAuctions.map((x) => (
                  <tr key={x.id}>
                    <td>{formatDate(x.auction_date)}</td>
                    <td><b>{x.group_name}</b></td>
                    <td>Period {x.period_number} · Draw #{x.draw_number || 1}</td>
                    <td><b>{x.winner_name || '—'}</b></td>
                    <td>{money(x.bid_discount)}</td>
                    <td>{money(x.foreman_commission)}</td>
                    <td><b>{money(x.net_payable_amount)}</b></td>
                    <td>
                      {Number(x.total_dividend || 0) > 0
                        ? `Div: ${money(x.total_dividend)}`
                        : Number(x.double_chit_reserve || 0) > 0
                        ? `Res: ${money(x.double_chit_reserve)}`
                        : '—'}
                    </td>
                    <td><span className="pill">{x.payout_status || 'PENDING'}</span></td>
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
      </div>

      {/* Auction Entry Workspace matching chit_manager_redesigned.html .auction-workspace */}
      {showEntry && (
        <div className="modal">
          <div className="dialog">
            <div className="auction-workspace">
              <button type="button" className="close" onClick={() => setShowEntry(false)}>✕ Close</button>
              <h2>Record auction</h2>
              {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

              <form onSubmit={handleConductSubmit}>
                <div className="panel">
                  <h3 className="section-title">
                    <span className="section-number">1</span>
                    <span>Chit group &amp; pool setup</span>
                  </h3>
                  <div className="formgrid">
                    <div className="field">
                      <label>Chit group *</label>
                      <select
                        required
                        value={form.group_id}
                        onChange={(e) => handleGroupChange(e.target.value)}
                      >
                        <option value="">Select chit group</option>
                        {groups.filter((g) => g.status === 'ACTIVE').map((g) => (
                          <option key={g.id} value={g.id}>
                            {g.group_name} ({money(g.total_pool_amount)})
                          </option>
                        ))}
                      </select>
                    </div>

                    <div className="field">
                      <label>Auction date *</label>
                      <input
                        type="date"
                        required
                        value={form.auction_date}
                        onChange={(e) => setForm({ ...form, auction_date: e.target.value })}
                      />
                    </div>

                    <div className="field">
                      <label>Period / Round number *</label>
                      <input
                        type="number"
                        required
                        min="1"
                        value={form.period_number}
                        onChange={(e) => setForm({ ...form, period_number: e.target.value })}
                      />
                    </div>

                    <div className="field">
                      <label>Prize pool amount (₹) *</label>
                      <input
                        type="number"
                        required
                        min="0"
                        value={form.custom_pool_amount}
                        onChange={(e) => setForm({ ...form, custom_pool_amount: e.target.value })}
                      />
                    </div>
                  </div>
                </div>

                <div className="panel">
                  <h3 className="section-title">
                    <span className="section-number">2</span>
                    <span>Pole 1 &amp; Optional Pole 2</span>
                  </h3>
                  <div className="formgrid">
                    <div className="field">
                      <label>Pole 1 winner *</label>
                      <select
                        required
                        value={form.winning_member_id}
                        onChange={(e) => setForm({ ...form, winning_member_id: e.target.value })}
                      >
                        <option value="">Select member</option>
                        {schemeMembers.map((m) => (
                          <option key={m.member_id || m.id} value={m.member_id || m.id}>
                            {m.full_name} · #{m.ticket_number || 1}
                          </option>
                        ))}
                      </select>
                    </div>

                    <div className="field">
                      <label>Pole 1 bid discount (₹)</label>
                      <input
                        type="number"
                        min="0"
                        value={form.bid_discount}
                        onChange={(e) => setForm({ ...form, bid_discount: e.target.value })}
                      />
                    </div>

                    <div className="field">
                      <label>Pole 1 commission %</label>
                      <input
                        type="number"
                        step="0.1"
                        min="0"
                        max="100"
                        value={form.commission_percent}
                        onChange={(e) => setForm({ ...form, commission_percent: e.target.value })}
                      />
                    </div>

                    <div className="field">
                      <label>Include Pole 2 (Double draw)?</label>
                      <select
                        value={form.enable_draw2 ? 'YES' : 'NO'}
                        onChange={(e) => setForm({ ...form, enable_draw2: e.target.value === 'YES' })}
                      >
                        <option value="NO">No (Single draw)</option>
                        <option value="YES">Yes (Record Draw #2 too)</option>
                      </select>
                    </div>

                    {form.enable_draw2 && (
                      <>
                        <div className="field">
                          <label>Pole 2 winner *</label>
                          <select
                            required
                            value={form.draw2_member_id}
                            onChange={(e) => setForm({ ...form, draw2_member_id: e.target.value })}
                          >
                            <option value="">Select member</option>
                            {schemeMembers.map((m) => (
                              <option key={m.member_id || m.id} value={m.member_id || m.id}>
                                {m.full_name} · #{m.ticket_number || 1}
                              </option>
                            ))}
                          </select>
                        </div>

                        <div className="field">
                          <label>Pole 2 bid discount (₹)</label>
                          <input
                            type="number"
                            min="0"
                            value={form.draw2_bid_discount}
                            onChange={(e) => setForm({ ...form, draw2_bid_discount: e.target.value })}
                          />
                        </div>

                        <div className="field">
                          <label>Pole 2 commission %</label>
                          <input
                            type="number"
                            step="0.1"
                            min="0"
                            max="100"
                            value={form.draw2_commission_percent}
                            onChange={(e) => setForm({ ...form, draw2_commission_percent: e.target.value })}
                          />
                        </div>
                      </>
                    )}

                    <div className="field full">
                      <label>Notes</label>
                      <input
                        value={form.notes}
                        onChange={(e) => setForm({ ...form, notes: e.target.value })}
                        placeholder="Optional auction remarks"
                      />
                    </div>
                  </div>

                  <div className="auction-calc">
                    <b>Live calculation:</b> Pool {money(poolAmt)} · Pole 1 Commission {money(comm1)} · Pole 1 Net Payout <b>{money(payout1)}</b>
                    {dividend1 > 0 ? ` · Bid Discount ${money(dividend1)}` : ''}
                    {form.enable_draw2 ? ` | Pole 2 Commission ${money(comm2)} · Pole 2 Net Payout ${money(payout2)}` : ''}
                  </div>
                </div>

                <div className="auction-footer">
                  <button type="button" className="secondary" onClick={() => setShowEntry(false)}>
                    Cancel
                  </button>
                  <button type="submit" disabled={saving}>
                    {saving ? 'Saving auction...' : 'Save auction'}
                  </button>
                </div>
              </form>
            </div>
          </div>
        </div>
      )}

      {/* Payout Modal */}
      {payoutTarget && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">₹</div>
            <h3>Disburse Auction Prize</h3>
            <div className="app-dialog-message">
              Winner: {payoutTarget.winner_name} · Amount: {money(payoutTarget.net_payable_amount)}
            </div>
            <form onSubmit={handlePayoutSubmit}>
              <input
                value={payoutRef}
                onChange={(e) => setPayoutRef(e.target.value)}
                placeholder="Payment reference / Cheque / UPI ref"
              />
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setPayoutTarget(null)}>Cancel</button>
                <button type="submit" disabled={savingPayout}>
                  {savingPayout ? 'Updating...' : 'Confirm Paid'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
    </>
  );
}
