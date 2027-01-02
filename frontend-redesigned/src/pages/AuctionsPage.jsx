import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import SearchableSelect from '../components/SearchableSelect';
import WhatsAppNotifyModal from '../components/WhatsAppNotifyModal';
import Pagination, { usePagination } from '../components/Pagination';
import { buildAuctionResultWhatsAppText } from '../utils/whatsappUtils';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AuctionsPage() {
  const [auctions, setAuctions] = useState([]);
  const [groups, setGroups] = useState([]);
  const [summary, setSummary] = useState({});
  const [schemeMembers, setSchemeMembers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [groupFilter, setGroupFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [distSearch, setDistSearch] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Full-page Auction Workspace state (matching openAuctionPage in chit_manager_redesigned.html)
  const [showEntry, setShowEntry] = useState(false);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    group_id: '',
    period_number: '1',
    auction_date: getServerYMD(),
    auction_type: 'AUCTION',
    opening_carry: '0',
    winning_member_id: '',
    winning_ticket_number: '1',
    bid_amount: '',
    pole1_rate: '5',
    enable_pole2: false,
    pole2_member_id: '',
    pole2_ticket_number: '1',
    pole2_bid_amount: '',
    pole2_rate: '0',
    distribute_balance: false,
    notes: '',
  });

  // Payout modal state
  const [payoutTarget, setPayoutTarget] = useState(null);
  const [payoutRef, setPayoutRef] = useState('');
  const [savingPayout, setSavingPayout] = useState(false);
  const [waRecipients, setWaRecipients] = useState([]);

  const loadData = async () => {
    try {
      const [aRes, gRes, sRes] = await Promise.all([
        api.get('/admin/auctions'),
        api.get('/admin/groups'),
        api.get('/admin/auctions/summary'),
      ]);
      if (aRes.data?.success) setAuctions(Array.isArray(aRes.data.data) ? aRes.data.data : []);
      if (gRes.data?.success) setGroups(Array.isArray(gRes.data.data) ? gRes.data.data : []);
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
    const draw1Periods = new Set(
      existingForGroup.filter((a) => Number(a.draw_number || 1) === 1).map((a) => a.period_number)
    ).size;
    const netCarry = existingForGroup.length
      ? Math.max(
          0,
          Math.round(
            (draw1Periods * Number(grp?.total_pool_amount || 0) -
              existingForGroup.reduce(
                (s, a) =>
                  s +
                  Number(a.net_payable_amount || 0) +
                  Number(a.foreman_commission || 0) +
                  Number(a.total_dividend || 0),
                0
              )) *
              100
          ) / 100
        )
      : 0;
    const latestReserve = Number(grp?.reserved_amount ?? netCarry);

    setForm((prev) => ({
      ...prev,
      group_id: gid,
      period_number: String(nextPeriod),
      auction_type: grp?.chit_type === 'DOUBLE_CHIT' ? 'DOUBLE_CHIT_DRAW' : 'AUCTION',
      opening_carry: String(latestReserve),
      pole1_rate: String(grp?.foreman_commission_percent ?? 5),
      pole2_rate: String(grp?.foreman_commission_percent ?? 0),
      winning_member_id: '',
      pole2_member_id: '',
      bid_amount: '',
      pole2_bid_amount: '',
    }));

    if (!gid) {
      setSchemeMembers([]);
      return;
    }
    try {
      const res = await api.get(`/admin/groups/${gid}`);
      if (res.data?.success) {
        setSchemeMembers(Array.isArray(res.data.data?.members) ? res.data.data.members : []);
      }
    } catch {
      setSchemeMembers([]);
    }
  };

  const openEntryWorkspace = () => {
    setError('');
    const firstActive = groups.find((g) => g.status === 'ACTIVE') || groups[0];
    setShowEntry(true);
    if (firstActive) {
      handleGroupChange(String(firstActive.id));
    }
  };

  // Live dynamic calculation matching openAuctionPage() in chit_manager_redesigned.html
  const selectedChit = groups.find((g) => String(g.id) === String(form.group_id));
  const chitPrize = Number(selectedChit?.total_pool_amount || 0);
  const openingCarry = Number(form.opening_carry || 0);
  const available = chitPrize + openingCarry;
  const bid1 = Number(form.bid_amount || 0);
  const rate1 = Number(form.pole1_rate || 0);
  const fee1 = (bid1 * rate1) / 100;
  const net1 = Math.max(0, bid1 - fee1);
  const after1 = Math.max(0, available - bid1);

  const bid2 = form.enable_pole2 ? Number(form.pole2_bid_amount || 0) : 0;
  const rate2 = form.enable_pole2 ? Number(form.pole2_rate || 0) : 0;
  const fee2 = (bid2 * rate2) / 100;
  const net2 = Math.max(0, bid2 - fee2);
  const remaining = Math.max(0, after1 - bid2);

  const perMemberShare = schemeMembers.length ? remaining / schemeMembers.length : 0;
  const carryForward = form.distribute_balance ? 0 : remaining;

  const pole1Exceeds = form.bid_amount !== '' && bid1 > available;
  const pole2Exceeds = form.enable_pole2 && form.pole2_bid_amount !== '' && bid2 > after1;

  const memberOptions = useMemo(
    () =>
      schemeMembers.map((m) => ({
        value: String(m.member_id || m.id),
        label: m.full_name || 'Member',
        sublabel: m.phone || '',
      })),
    [schemeMembers]
  );

  const handleConductSubmit = async (e) => {
    e.preventDefault();
    setError('');
    if (!form.winning_member_id) {
      setError('Please select a Pole 1 winner from the member list.');
      return;
    }
    if (pole1Exceeds) {
      setError(`Pole 1 winning amount (${money(bid1)}) cannot exceed the available balance (${money(available)}).`);
      return;
    }
    if (form.enable_pole2 && form.pole2_bid_amount && !form.pole2_member_id) {
      setError('Please select a Pole 2 winner from the member list.');
      return;
    }
    if (pole2Exceeds) {
      setError(`Pole 2 winning amount (${money(bid2)}) cannot exceed the remaining balance (${money(after1)}).`);
      return;
    }
    setSaving(true);
    try {
      const winner1 = schemeMembers.find((m) => Number(m.member_id || m.id) === Number(form.winning_member_id));
      const winner2 = schemeMembers.find((m) => Number(m.member_id || m.id) === Number(form.pole2_member_id));
      const bidDiscount1 = Math.max(0, chitPrize - bid1);

      const payload = {
        group_id: Number(form.group_id),
        period_number: parseInt(form.period_number, 10) || 1,
        draw_number: 1,
        auction_type: form.auction_type,
        winning_member_id: Number(form.winning_member_id),
        winning_ticket_number: parseInt(winner1?.ticket_number || form.winning_ticket_number || '1', 10),
        bid_discount: bidDiscount1,
        auction_date: form.auction_date,
        pool_source: openingCarry > 0 ? 'REGULAR_PLUS_RESERVE' : 'REGULAR',
        custom_pool_amount: available,
        custom_commission_percent: rate1,
        custom_foreman_commission: Math.round(fee1 * 100) / 100,
        custom_net_payable: Math.round(net1 * 100) / 100,
        custom_total_dividend: form.distribute_balance ? Math.round(remaining * 100) / 100 : 0,
        custom_dividend_per_member: form.distribute_balance ? Math.round(perMemberShare * 100) / 100 : 0,
        custom_double_chit_reserve: Math.round(carryForward * 100) / 100,
        confirm_admin_shortfall: true,
        cover_shortfall_by_admin: true,
        notes: form.notes.trim() || null,
        conduct_draw2: Boolean(form.enable_pole2 && form.pole2_member_id),
        draw2: form.enable_pole2 && form.pole2_member_id
          ? {
              winning_member_id: Number(form.pole2_member_id),
              winning_ticket_number: parseInt(winner2?.ticket_number || form.pole2_ticket_number || '1', 10),
              pool_amount: after1,
              bid_discount: Math.max(0, after1 - bid2),
              custom_commission_percent: rate2,
              custom_foreman_commission: Math.round(fee2 * 100) / 100,
              custom_net_payable: Math.round(net2 * 100) / 100,
              custom_double_chit_reserve: Math.round(carryForward * 100) / 100,
              notes: form.notes.trim() || null,
            }
          : null,
      };

      await api.post('/admin/auctions', payload);
      setSuccess('Auction recorded successfully.');
      const prepared = schemeMembers
        .filter((m) => String(m.phone || '').replace(/\D/g, '').length >= 10)
        .map((m) => ({
          key: String(m.member_id || m.id),
          name: m.full_name,
          phone: m.phone,
          message: buildAuctionResultWhatsAppText({
            memberName: m.full_name,
            groupName: selectedChit?.group_name || 'Your chit',
            periodNumber: payload.period_number,
            auctionDate: payload.auction_date,
            winner1Name: winner1?.full_name || 'Winner',
            bid1Amount: bid1,
            prize1Amount: net1,
            winner2Name: form.enable_pole2 && winner2 ? winner2.full_name : '',
            bid2Amount: bid2,
            prize2Amount: net2,
          }),
        }));
      if (prepared.length > 0) setWaRecipients(prepared);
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
      setSuccess('Auction payout marked as Paid.');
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

  const groupedAuctions = useMemo(() => {
    const grouped = [];
    const map = new Map();
    filteredAuctions.forEach((a) => {
      const key = `${a.group_id}-${a.period_number}`;
      if (!map.has(key)) {
        const entry = { key, p1: null, p2: null };
        map.set(key, entry);
        grouped.push(entry);
      }
      const item = map.get(key);
      if (Number(a.draw_number || 1) === 2) item.p2 = a;
      else if (!item.p1) item.p1 = a;
      else item.p2 = a;
    });
    return grouped;
  }, [filteredAuctions]);

  const filteredSchemeMembers = useMemo(() => {
    const q = distSearch.trim().toLowerCase();
    if (!q) return schemeMembers;
    return schemeMembers.filter(
      (m) =>
        String(m.full_name || '').toLowerCase().includes(q) ||
        String(m.phone || '').toLowerCase().includes(q)
    );
  }, [schemeMembers, distSearch]);

  const aucPg = usePagination(groupedAuctions, 10, `${search}|${groupFilter}`);
  const distMembersPg = usePagination(filteredSchemeMembers, 10, distSearch);

  // Full-page Auction Workspace matching openAuctionPage() in chit_manager_redesigned.html
  if (showEntry) {
    return (
      <div className="auction-workspace">
        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>New auction</h3>
              <div className="muted">Enter Pole 1 first. Add Pole 2 only when you want to use the remaining balance.</div>
            </div>
            <span className="pill">Auction entry</span>
          </div>

          {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

          <form id="auctionPageForm" onSubmit={handleConductSubmit}>
            <div className="section-title">
              <span className="section-number">1</span> Auction details
            </div>
            <div className="formgrid">
              <div className="field">
                <label>Chit group</label>
                <select
                  aria-label="Chit group"
                  required
                  value={form.group_id}
                  onChange={(e) => handleGroupChange(e.target.value)}
                >
                  <option value="">Select</option>
                  {groups.filter((g) => g.status === 'ACTIVE').map((g) => (
                    <option key={g.id} value={g.id}>{g.group_name}</option>
                  ))}
                </select>
              </div>

              <div className="field">
                <label>Auction number</label>
                <input
                  type="number"
                  min="1"
                  required
                  value={form.period_number}
                  onChange={(e) => setForm({ ...form, period_number: e.target.value })}
                />
              </div>

              <div className="field">
                <label>Auction date</label>
                <input
                  type="date"
                  required
                  value={form.auction_date}
                  onChange={(e) => setForm({ ...form, auction_date: e.target.value })}
                />
              </div>

              <div className="field">
                <label>Previous auction balance (₹)</label>
                <input
                  type="number"
                  min="0"
                  step="0.01"
                  value={form.opening_carry}
                  readOnly
                />
              </div>
            </div>
          </form>
        </div>

        <div className="auction-balance">
          <div style={{ fontWeight: 750 }}>TOTAL AVAILABLE BEFORE POLE 1</div>
          <div className="metric">{money(available)}</div>
          <div className="muted">Chit value + previous auction balance</div>
        </div>

        <div className="panel">
          <div className="section-title">
            <span className="section-number">2</span> Pole 1
          </div>
          <div className="formgrid">
            <div className="field">
              <label>Select winner</label>
              <SearchableSelect
                options={memberOptions}
                value={form.winning_member_id}
                onChange={(val) => setForm({ ...form, winning_member_id: val })}
                placeholder="Type member name or phone..."
                emptyMessage="No matching member in this chit"
              />
            </div>

            <div className="field">
              <label>Winning amount (₹)</label>
              <input
                form="auctionPageForm"
                type="number"
                min="0"
                step="0.01"
                required
                placeholder="Enter amount"
                value={form.bid_amount}
                onChange={(e) => setForm({ ...form, bid_amount: e.target.value })}
                style={pole1Exceeds ? { borderColor: '#e5989b', background: '#fff9f9' } : undefined}
              />
              {pole1Exceeds && (
                <div style={{ fontSize: 11, fontWeight: 600, color: '#d05353', marginTop: 4 }}>
                  Entered amount ({money(bid1)}) exceeds available balance ({money(available)}).
                </div>
              )}
            </div>

            <div className="field">
              <label>Commission (%)</label>
              <input
                form="auctionPageForm"
                type="number"
                min="0"
                max="100"
                step="0.01"
                required
                placeholder="Enter %"
                value={form.pole1_rate}
                onChange={(e) => setForm({ ...form, pole1_rate: e.target.value })}
              />
            </div>
          </div>

          <div className="auction-calc">
            Commission: <b>{money(fee1)}</b> ({rate1 || 0}%) · Winner receives: <b>{money(net1)}</b>
          </div>
        </div>

        {form.enable_pole2 && (
          <div className="auction-balance">
            <div style={{ fontWeight: 750 }}>BALANCE LEFT AFTER POLE 1 · AVAILABLE FOR POLE 2</div>
            <div className="metric">{money(after1)}</div>
            <div className="muted">This updates automatically after you enter Pole 1.</div>
          </div>
        )}

        <div className="panel">
          <label style={{ display: 'flex', alignItems: 'center', gap: 10, fontWeight: 750, color: '#2457d6', cursor: 'pointer' }}>
            <input
              type="checkbox"
              style={{ width: 18, height: 18 }}
              checked={form.enable_pole2}
              onChange={(e) =>
                setForm({
                  ...form,
                  enable_pole2: e.target.checked,
                  ...(e.target.checked ? {} : { pole2_member_id: '', pole2_bid_amount: '', pole2_rate: '0' }),
                })
              }
            />
            Add Pole 2 (second winner)
          </label>

          {form.enable_pole2 && (
            <div style={{ marginTop: 18 }}>
              <div className="section-title">
                <span className="section-number">3</span> Pole 2
              </div>
              <div className="formgrid">
                <div className="field">
                  <label>Select second winner</label>
                  <SearchableSelect
                    options={memberOptions}
                    value={form.pole2_member_id}
                    onChange={(val) => setForm({ ...form, pole2_member_id: val })}
                    placeholder="Type member name or phone..."
                    emptyMessage="No matching member in this chit"
                  />
                </div>

                <div className="field">
                  <label>Winning amount (₹)</label>
                  <input
                    form="auctionPageForm"
                    type="number"
                    min="0"
                    step="0.01"
                    placeholder="Enter amount"
                    value={form.pole2_bid_amount}
                    onChange={(e) => setForm({ ...form, pole2_bid_amount: e.target.value })}
                    style={pole2Exceeds ? { borderColor: '#e5989b', background: '#fff9f9' } : undefined}
                  />
                  {pole2Exceeds && (
                    <div style={{ fontSize: 11, fontWeight: 600, color: '#d05353', marginTop: 4 }}>
                      Entered amount ({money(bid2)}) exceeds remaining balance ({money(after1)}).
                    </div>
                  )}
                </div>

                <div className="field">
                  <label>Commission (%)</label>
                  <input
                    form="auctionPageForm"
                    type="number"
                    min="0"
                    max="100"
                    step="0.01"
                    value={form.pole2_rate}
                    onChange={(e) => setForm({ ...form, pole2_rate: e.target.value })}
                  />
                </div>
              </div>

              <div className="auction-calc">
                Commission: <b>{money(fee2)}</b> ({rate2 || 0}%) · Second winner receives: <b>{money(net2)}</b>
              </div>

              <button
                type="button"
                className="secondary"
                style={{ marginTop: 12 }}
                onClick={() => setForm({ ...form, enable_pole2: true, pole2_bid_amount: String(after1) })}
              >
                Use full balance for Pole 2
              </button>
            </div>
          )}
        </div>

        <div className="panel">
          <div style={{ border: '1px solid #dce7f5', background: '#f7faff', borderRadius: 12, padding: 16, marginBottom: 16 }}>
            <label style={{ display: 'flex', alignItems: 'center', gap: 11, fontWeight: 800, color: '#244fc0', fontSize: 14, cursor: 'pointer' }}>
              <input
                type="checkbox"
                style={{ width: 19, height: 19 }}
                checked={form.distribute_balance}
                onChange={(e) => setForm({ ...form, distribute_balance: e.target.checked })}
              />
              Divide remaining balance equally among all chit members
            </label>
            <div className="muted" style={{ margin: '7px 0 0 30px' }}>
              Optional. If selected, the amount left after Pole 1 and Pole 2 will be divided equally among every member in this chit. If not selected, it carries forward to the next auction.
            </div>
            <div className="auction-calc" style={{ marginTop: 12 }}>
              {form.distribute_balance ? (
                <>
                  <b>Equal distribution preview</b>
                  <br />
                  Remaining amount: {money(remaining)} ÷ {schemeMembers.length} members = <b>{money(perMemberShare)} per member</b>
                  <div style={{ marginTop: 8 }}>
                    {schemeMembers.length > 0 && (
                      <div className="cm-panel-search" style={{ marginBottom: 8 }}>
                        <input
                          type="search"
                          value={distSearch}
                          onChange={(e) => setDistSearch(e.target.value)}
                          placeholder="Search member share..."
                          style={{ width: '100%' }}
                        />
                      </div>
                    )}
                    {filteredSchemeMembers.length === 0
                      ? (schemeMembers.length === 0 ? 'No members are assigned to this chit.' : 'No matching member found.')
                      : distMembersPg.paginatedItems.map((m) => (
                          <div
                            key={m.member_id || m.id}
                            style={{ display: 'flex', justifyContent: 'space-between', padding: '4px 0', borderBottom: '1px solid #e6ebf2' }}
                          >
                            <span>{m.full_name}</span>
                            <b>{money(perMemberShare)}</b>
                          </div>
                        ))}
                    <Pagination
                      currentPage={distMembersPg.currentPage}
                      totalItems={distMembersPg.totalItems}
                      pageSize={distMembersPg.pageSize}
                      onPageChange={distMembersPg.setCurrentPage}
                    />
                  </div>
                </>
              ) : (
                "Enable this option to preview each member's share."
              )}
            </div>
          </div>

          <div className="field">
            <label>Optional note</label>
            <input
              form="auctionPageForm"
              value={form.notes}
              onChange={(e) => setForm({ ...form, notes: e.target.value })}
              placeholder="Optional"
            />
          </div>

          <div className="auction-calc">
            {form.distribute_balance ? (
              <>
                <b>Carry forward to next auction: {money(0)}</b>
                <br />
                <span className="positive">{money(remaining)} will be divided among {schemeMembers.length} chit members.</span>
              </>
            ) : (
              <>Balance carried to the next auction in this chit: <b>{money(carryForward)}</b></>
            )}
          </div>

          <div className="auction-footer">
            <button type="button" className="secondary" onClick={() => setShowEntry(false)}>
              Cancel
            </button>
            <button type="submit" form="auctionPageForm" disabled={saving}>
              {saving ? 'Saving auction...' : 'Save auction'}
            </button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Auctions Conducted</small>
          <div className="metric">{summary.totalAuctionsCount || 0}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Dividends Distributed</small>
          <div className="metric positive">{money(summary.totalDividendsGenerated)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Prize Money Awarded</small>
          <div className="metric">{money(summary.totalPrizeMoneyDisbursed)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Current</span>
          <small>Chit Pool Reserve</small>
          <div className="metric">{money(summary.totalDoubleChitReserve)}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Auction register</h3>
            <div className="muted">Double-pole auctions with independent manual commission rates and carry-forward balance.</div>
          </div>
          <button type="button" onClick={openEntryWorkspace}>
            + Record auction
          </button>
        </div>

        <div className="note">
          Available prize = chit value + previous carry-forward. Pole 1 and Pole 2 each have their own winner and commission percentage. Unused balance carries forward to the next auction in the same chit group, even if it is on a different date.
        </div>

        <div className="toolbar">
          <select aria-label="Filter auctions by chit group" value={groupFilter} onChange={(e) => setGroupFilter(e.target.value)}>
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
                <th>Available</th>
                <th>Pole 1</th>
                <th>Pole 1 fee</th>
                <th>Pole 2</th>
                <th>Pole 2 fee</th>
                <th>Carry forward</th>
                <th>Payouts</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={10} className="empty">Loading auctions...</td></tr>
              ) : groupedAuctions.length === 0 ? (
                <tr><td colSpan={10} className="empty">No records yet</td></tr>
              ) : (
                aucPg.paginatedItems.map(({ key, p1, p2 }) => {
                  const main = p1 || p2;
                  const paid1 = p1?.payout_status === 'DISBURSED' || p1?.payout_status === 'PAID';
                  const paid2 = p2?.payout_status === 'DISBURSED' || p2?.payout_status === 'PAID';
                  const poolAvailable = Number(main.total_pool_amount || 0);
                  return (
                    <tr key={key}>
                      <td>{formatDate(main.auction_date)}</td>
                      <td><b>{main.group_name}</b><div className="muted" style={{ fontSize: 11 }}>Period {main.period_number}</div></td>
                      <td>{money(poolAvailable)}</td>
                      <td>{p1 ? <><b>{p1.winner_name || '—'}</b><br />{money(p1.net_payable_amount)}</> : '—'}</td>
                      <td>{p1 ? money(p1.foreman_commission) : '—'}</td>
                      <td>{p2 ? <><b>{p2.winner_name || '—'}</b><br />{money(p2.net_payable_amount)}</> : '—'}</td>
                      <td>{p2 ? money(p2.foreman_commission) : '—'}</td>
                      <td>
                        <b>{money((p2 || p1)?.double_chit_reserve || 0)}</b>
                        {Number(main.total_dividend || 0) > 0 && (
                          <>
                            <br />
                            <span className="positive">Distributed: {money(main.total_dividend)} ({money(main.dividend_per_member)} each)</span>
                          </>
                        )}
                      </td>
                      <td>
                        {p1 && <div>{paid1 ? 'Pole 1 paid' : 'Pole 1 pending'}</div>}
                        {p2 && <div>{paid2 ? 'Pole 2 paid' : 'Pole 2 pending'}</div>}
                      </td>
                      <td>
                        <div className="actions">
                          {p1 && !paid1 && (
                            <button
                              type="button"
                              className="secondary"
                              onClick={() => { setPayoutTarget(p1); setPayoutRef(''); }}
                            >
                              Pole 1 payout
                            </button>
                          )}
                          {p2 && !paid2 && (
                            <button
                              type="button"
                              className="secondary"
                              onClick={() => { setPayoutTarget(p2); setPayoutRef(''); }}
                            >
                              Pole 2 payout
                            </button>
                          )}
                          {(!p1 || paid1) && (!p2 || paid2) && <span className="positive">Settled</span>}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={aucPg.currentPage}
          totalItems={aucPg.totalItems}
          pageSize={aucPg.pageSize}
          onPageChange={aucPg.setCurrentPage}
          onPageSizeChange={aucPg.setPageSize}
        />
      </div>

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

      <WhatsAppNotifyModal
        isOpen={waRecipients.length > 0}
        onClose={() => setWaRecipients([])}
        recipients={waRecipients}
      />
    </>
  );
}
