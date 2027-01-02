import React, { useState, useEffect, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AdminDashboard() {
  const navigate = useNavigate();
  const [data, setData] = useState(null);
  const [groups, setGroups] = useState([]);
  const [auctions, setAuctions] = useState([]);
  const [allTimeCollected, setAllTimeCollected] = useState(0);
  const [loading, setLoading] = useState(true);
  const [showCarryDetails, setShowCarryDetails] = useState(false);
  const [showAllTimeTotals, setShowAllTimeTotals] = useState(false);
  const [recentSearch, setRecentSearch] = useState('');
  const [carrySearch, setCarrySearch] = useState('');

  const fetchDashboard = async () => {
    try {
      const ovP = api.get('/admin/overview').then((res) => {
        if (res.data?.success) {
          setData(res.data.data);
        }
      });
      const repP = api.get('/admin/reports', { params: { period: 'ALL', groupId: 'ALL' } }).then((res) => {
        if (res.data?.success) {
          setAllTimeCollected(Number(res.data.data?.summary?.totalCollected || 0));
        }
      });
      const grpP = api.get('/admin/groups').then((res) => {
        if (res.data?.success) {
          setGroups(Array.isArray(res.data.data) ? res.data.data : []);
        }
      });
      const aucP = api.get('/admin/auctions').then((res) => {
        if (res.data?.success) {
          setAuctions(Array.isArray(res.data.data) ? res.data.data : []);
        }
      });
      await Promise.allSettled([ovP, repP, grpP, aucP]);
    } catch (err) {
      console.error('Failed to load dashboard overview:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchDashboard();
  }, []);

  useRealtimeSync(['collections', 'auctions', 'groups', 'members', 'agents', 'day_submissions', 'leaves'], () => {
    fetchDashboard();
  });

  const carryRows = useMemo(() => {
    return groups
      .map((ch) => {
        if (ch.current_carry_balance !== undefined && ch.current_carry_balance !== null) {
          return { ch, carry: Number(ch.current_carry_balance) };
        }
        const chAucs = auctions.filter((a) => Number(a.group_id) === Number(ch.id));
        if (chAucs.length === 0) {
          return { ch, carry: Number(ch.reserved_amount || 0) };
        }
        const draw1Periods = new Set(
          chAucs.filter((a) => Number(a.draw_number || 1) === 1).map((a) => a.period_number)
        ).size;
        const poolTotal = draw1Periods * Number(ch.total_pool_amount || 0);
        const allocatedTotal = chAucs.reduce(
          (s, a) =>
            s +
            Number(a.net_payable_amount || 0) +
            Number(a.foreman_commission || 0) +
            Number(a.total_dividend || 0),
          0
        );
        const computedCarry = Math.max(0, Math.round((poolTotal - allocatedTotal) * 100) / 100);
        return { ch, carry: Number(ch.reserved_amount ?? computedCarry) };
      })
      .sort((a, b) => b.carry - a.carry);
  }, [groups, auctions]);

  const carryBalanceTotal =
    groups.length > 0
      ? carryRows.reduce((s, r) => s + r.carry, 0)
      : Number(data?.totalCarryBalance || 0);

  const totalGroups = Number(data?.totalGroups ?? groups.length ?? 0);
  const totalMembers = Number(data?.totalMembers || 0);
  const totalAgents = Number(data?.totalAgents || 0);
  const todayYmd = getServerYMD();
  const todayCollections = Number(data?.todayTotal || 0);
  const todayPayouts = Number(
    data?.todayPayoutsPaid ??
      auctions
        .filter(
          (a) =>
            (a.payout_status === 'DISBURSED' || a.payout_status === 'PAID') &&
            String(a.auction_date || '').slice(0, 10) === todayYmd
        )
        .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0)
  );
  const todayCommission = Number(
    data?.todayCommissionEarned ??
      auctions
        .filter((a) => String(a.auction_date || '').slice(0, 10) === todayYmd)
        .reduce((s, a) => s + Number(a.foreman_commission || 0), 0)
  );
  const totalCollected = allTimeCollected || Number(data?.totalCollectedAllTime || 0);
  const paidPayouts = Number(
    data?.totalPayoutsPaid ??
      auctions
        .filter((a) => a.payout_status === 'DISBURSED' || a.payout_status === 'PAID')
        .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0)
  );
  const totalAuctionOutflow = useMemo(
    () =>
      auctions.reduce((s, a) => s + Number(a.net_payable_amount || 0), 0) ||
      Number(data?.totalPrizeMoneyDisbursed || 0),
    [auctions, data]
  );
  const liveAmountInHand = Math.round((totalCollected - totalAuctionOutflow) * 100) / 100;
  const earnedCommission = Number(
    data?.totalCommissionEarned ??
      auctions.reduce((s, a) => s + Number(a.foreman_commission || 0), 0)
  );

  const recentActivity = useMemo(() => {
    const cols = (Array.isArray(data?.recentCollections) ? data.recentCollections : []).map((x) => ({
      id: `c-${x.id}`,
      date: x.collection_date || x.created_at || '',
      type: 'Collection',
      detail: `${x.member_name || 'Member'} · ${x.group_name || ''}`,
      amount: x.amount_paid || x.amount || 0,
    }));
    const aucs = auctions.slice(0, 8).map((a) => ({
      id: `a-${a.id}`,
      date: a.auction_date || a.created_at || '',
      type: a.payout_status === 'DISBURSED' ? 'Payout' : 'Auction',
      detail: `${a.winner_name || 'Winner'} · ${a.group_name || ''}`,
      amount: a.net_payable_amount || 0,
    }));
    return [...cols, ...aucs]
      .sort((a, b) => String(b.date).localeCompare(String(a.date)))
      .slice(0, 8);
  }, [data, auctions]);

  const filteredRecentActivity = useMemo(() => {
    const q = recentSearch.trim().toLowerCase();
    if (!q) return recentActivity;
    return recentActivity.filter(
      (x) =>
        String(x.type || '').toLowerCase().includes(q) ||
        String(x.detail || '').toLowerCase().includes(q) ||
        String(formatDate(x.date) || '').toLowerCase().includes(q)
    );
  }, [recentActivity, recentSearch]);

  const filteredCarryRows = useMemo(() => {
    const q = carrySearch.trim().toLowerCase();
    if (!q) return carryRows;
    return carryRows.filter(({ ch }) => String(ch.group_name || '').toLowerCase().includes(q));
  }, [carryRows, carrySearch]);

  const carryPg = usePagination(filteredCarryRows, 10, carrySearch);

  // Carry Balance Details Subpage (matching showCarryBalanceDetails in chit_manager_redesigned.html)
  if (showCarryDetails) {
    return (
      <div className="panel carry-detail-workspace">
        <div className="panelhead">
          <div>
            <span className="eyebrow">CHIT-WISE BREAKDOWN</span>
            <h2 style={{ margin: '5px 0' }}>Total Carry Balance</h2>
            <div className="muted">See how much unused auction balance is held in each chit group.</div>
          </div>
          <button type="button" className="secondary" onClick={() => setShowCarryDetails(false)}>
            ← Back to Dashboard
          </button>
        </div>

        <div className="carry-detail-total">
          <span>Total carry balance across all chits</span>
          <strong>{money(carryBalanceTotal)}</strong>
          <small>{carryRows.filter((x) => x.carry > 0).length} chit groups currently holding a balance</small>
        </div>

        <div className="panelhead" style={{ marginTop: 12 }}>
          <h3>Chit-wise carry balance ({filteredCarryRows.length})</h3>
          <div className="cm-panel-search">
            <input
              type="search"
              value={carrySearch}
              onChange={(e) => setCarrySearch(e.target.value)}
              placeholder="Search chit group..."
            />
          </div>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Chit group</th>
                <th>Chit value</th>
                <th>Current carry balance</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {filteredCarryRows.length === 0 ? (
                <tr><td colSpan={4} className="empty">No matching chit groups</td></tr>
              ) : (
                carryPg.paginatedItems.map(({ ch, carry }) => (
                  <tr key={ch.id}>
                    <td><b>{ch.group_name}</b></td>
                    <td>{money(ch.total_pool_amount)}</td>
                    <td><b className={carry > 0 ? 'positive' : ''}>{money(carry)}</b></td>
                    <td>
                      <button
                        type="button"
                        className="secondary"
                        onClick={() => navigate(`/admin/chit-groups?view=${ch.id}`)}
                      >
                        View chit
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={carryPg.currentPage}
          totalItems={carryPg.totalItems}
          pageSize={carryPg.pageSize}
          onPageChange={carryPg.setCurrentPage}
          onPageSizeChange={carryPg.setPageSize}
        />
      </div>
    );
  }

  return (
    <>
      <div className="cards dashboard-balance-cards">
        <div className="card balance-highlight">
          <span className="card-scope today">Live</span>
          <small>◈ Live Amount in Hand</small>
          <div className={`metric ${liveAmountInHand < 0 ? 'negative' : ''}`}>{loading ? '...' : money(liveAmountInHand)}</div>
          <span className="muted">
            Collected {money(totalCollected)} − Auctions {money(totalAuctionOutflow)}
          </span>
        </div>

        <button
          type="button"
          className="card carry-highlight carry-card-button"
          onClick={() => setShowCarryDetails(true)}
          aria-label="Open chit-wise carry balance details"
        >
          <span className="card-scope">Total</span>
          <small>↗ Total Carry Balance</small>
          <div className="metric">{loading ? '...' : money(carryBalanceTotal)}</div>
          <span className="muted">
            Click to view chit-wise breakdown <span aria-hidden="true">↗</span>
          </span>
        </button>
      </div>

      <div className="cards">
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Total Chit Groups</small>
          <div className="metric">{loading ? '...' : totalGroups}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Members</small>
          <div className="metric">{loading ? '...' : totalMembers}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Total Agents</small>
          <div className="metric">{loading ? '...' : totalAgents}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>Today Collections</small>
          <div className="metric">{loading ? '...' : money(todayCollections)}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>Today Payouts Paid</small>
          <div className="metric">{loading ? '...' : money(todayPayouts)}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>Admin Commission Earned</small>
          <div className="metric">{loading ? '...' : money(todayCommission)}</div>
        </div>
      </div>

      <div style={{ display: 'flex', justifyContent: 'flex-end', margin: '-6px 0 12px' }}>
        <button
          type="button"
          id="toggleAllTimeTotalsBtn"
          className="secondary"
          style={{ fontSize: 12, padding: '6px 12px', minHeight: 32 }}
          aria-expanded={showAllTimeTotals}
          onClick={() => setShowAllTimeTotals((prev) => !prev)}
        >
          {showAllTimeTotals ? 'Hide all-time totals ▴' : 'Show all-time totals ▾'}
        </button>
      </div>

      {showAllTimeTotals && (
        <div className="cards" id="allTimeTotalsCards" style={{ marginTop: 0 }}>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total Collections</small>
            <div className="metric">{loading ? '...' : money(totalCollected)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total Payouts Paid</small>
            <div className="metric">{loading ? '...' : money(paidPayouts)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Admin Commission Earned</small>
            <div className="metric">{loading ? '...' : money(earnedCommission)}</div>
          </div>
        </div>
      )}

      <section className="action-hub">
        <div className="action-hub-head">
          <div>
            <span className="eyebrow">WORKSPACE SHORTCUTS</span>
            <h2>What would you like to do?</h2>
            <p>Start a new chit, manage people, record an auction or check a member account.</p>
          </div>
          <span className="hub-mark">✦</span>
        </div>

        <div className="quick-actions">
          <button
            className="quick-action primary-action"
            type="button"
            style={{ gridColumn: 'span 1' }}
            onClick={() => navigate('/admin/chit-groups')}
          >
            <span className="qa-icon">＋</span>
            <span className="qa-copy">
              <b>Create chit</b>
              <small>Set up a new chit group and choose members</small>
            </span>
            <span className="qa-arrow">↗</span>
          </button>

          <button
            className="quick-action"
            type="button"
            style={{
              gridColumn: 'span 1',
              background: 'linear-gradient(180deg, #3478df, #2463c7)',
              borderColor: '#2463c7',
              color: '#ffffff',
            }}
            onClick={() => navigate('/admin/collections')}
          >
            <span className="qa-icon" style={{ background: '#ffffff24', color: '#ffffff' }}>＋</span>
            <span className="qa-copy">
              <b>Add collection</b>
              <small style={{ color: '#dce8ff' }}>Record daily or monthly instalment receipt</small>
            </span>
            <span className="qa-arrow" style={{ color: '#ffffff' }}>↗</span>
          </button>

          <button
            className="quick-action"
            type="button"
            onClick={() => navigate('/admin/members')}
          >
            <span className="qa-icon mint">♙</span>
            <span className="qa-copy">
              <b>Add member</b>
              <small>Register a member and contact details</small>
            </span>
            <span className="qa-arrow">↗</span>
          </button>

          <button
            className="quick-action"
            type="button"
            onClick={() => navigate('/admin/users')}
          >
            <span className="qa-icon violet">♧</span>
            <span className="qa-copy">
              <b>Add agent</b>
              <small>Create an agent login and profile</small>
            </span>
            <span className="qa-arrow">↗</span>
          </button>

          <button
            className="quick-action"
            type="button"
            onClick={() => navigate('/admin/auctions')}
          >
            <span className="qa-icon amber">◉</span>
            <span className="qa-copy">
              <b>Record auction</b>
              <small>Enter winners, bids and carry-forward</small>
            </span>
            <span className="qa-arrow">↗</span>
          </button>

          <button
            className="quick-action"
            type="button"
            onClick={() => navigate('/admin/passbook')}
          >
            <span className="qa-icon blue">▤</span>
            <span className="qa-copy">
              <b>View passbook</b>
              <small>Check member-wise payments and balance</small>
            </span>
            <span className="qa-arrow">↗</span>
          </button>
        </div>
      </section>

      <div className="panel">
        <div className="panelhead">
          <h3>Recent activity</h3>
          <div className="cm-panel-search">
            <input
              type="search"
              value={recentSearch}
              onChange={(e) => setRecentSearch(e.target.value)}
              placeholder="Search activity, member, chit..."
            />
          </div>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Type</th>
                <th>Details</th>
                <th>Amount</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={4} className="empty">Loading recent activity...</td>
                </tr>
              ) : filteredRecentActivity.length === 0 ? (
                <tr>
                  <td colSpan={4} className="empty">No matching activity found</td>
                </tr>
              ) : (
                filteredRecentActivity.map((x) => (
                  <tr key={x.id}>
                    <td>{formatDate(x.date)}</td>
                    <td>{x.type}</td>
                    <td>{x.detail}</td>
                    <td><b>{money(x.amount)}</b></td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
}
