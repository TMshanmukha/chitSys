import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function ReportsPage() {
  const [reports, setReports] = useState(null);
  const [groups, setGroups] = useState([]);
  const [auctions, setAuctions] = useState([]);
  const [period, setPeriod] = useState('ALL');
  const [groupId, setGroupId] = useState('ALL');
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const loadReports = async () => {
    setError('');
    try {
      const [repRes, grpRes] = await Promise.all([
        api.get('/admin/reports', { params: { period, groupId } }),
        api.get('/admin/groups'),
      ]);
      if (repRes.data?.success) {
        setReports(repRes.data.data);
        setAuctions(Array.isArray(repRes.data.data?.auctions) ? repRes.data.data.auctions : []);
      }
      if (grpRes.data?.success) setGroups(grpRes.data.data || []);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load financial reports.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadReports();
  }, [period, groupId]);

  useRealtimeSync(['collections', 'auctions', 'groups', 'members'], () => {
    loadReports();
  });

  const summary = reports?.summary || {};
  const collections = reports?.collections || [];
  const reportAuctions = Array.isArray(reports?.auctions) ? reports.auctions : auctions;
  const totalCollected = Number(summary.totalCollected || 0);
  const totalPayouts = Number(
    summary.totalPrizeDisbursed ??
      reportAuctions
        .filter((a) => groupId === 'ALL' || String(a.group_id) === String(groupId))
        .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0)
  );
  const paidPayouts = Number(
    summary.paidPayouts ??
      reportAuctions
        .filter(
          (a) =>
            (groupId === 'ALL' || String(a.group_id) === String(groupId)) &&
            (a.payout_status === 'DISBURSED' || a.payout_status === 'PAID')
        )
        .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0)
  );
  const totalCommission = Number(
    summary.totalForemanCommission ??
      reportAuctions
        .filter((a) => groupId === 'ALL' || String(a.group_id) === String(groupId))
        .reduce((s, a) => s + Number(a.foreman_commission || 0), 0)
  );

  const chitRows = useMemo(() => {
    const q = search.trim().toLowerCase();
    return groups
      .filter((g) => groupId === 'ALL' || String(g.id) === String(groupId))
      .map((g) => {
        const cols = collections.filter((c) => Number(c.group_id) === Number(g.id));
        const gCollected = cols.reduce((s, c) => s + Number(c.amount || 0), 0);
        const gPayouts = reportAuctions
          .filter((a) => Number(a.group_id) === Number(g.id))
          .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);
        return {
          ...g,
          collected: gCollected,
          payouts: gPayouts,
        };
      })
      .filter((ch) => {
        if (!q) return true;
        return (
          String(ch.group_name || '').toLowerCase().includes(q) ||
          String(ch.group_code || '').toLowerCase().includes(q) ||
          String(ch.status || '').toLowerCase().includes(q)
        );
      });
  }, [groups, collections, reportAuctions, groupId, search]);

  const chitRowsPg = usePagination(chitRows, 10, `${search}|${period}|${groupId}`);

  const exportCsv = () => {
    const rows = [
      ['Date', 'Receipt #', 'Member', 'Chit Group', 'Mode', 'Collected By', 'Amount'],
      ...collections.map((c) => [
        formatDate(c.collection_date || c.created_at),
        c.receipt_number || '',
        c.member_name || '',
        c.group_name || '',
        c.payment_method || 'CASH',
        c.agent_name || 'Administrator',
        Number(c.amount || 0),
      ]),
    ];
    const csv = rows.map((r) => r.map((v) => `"${String(v ?? '').replace(/"/g, '""')}"`).join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `chit_financial_report_${period.toLowerCase()}.csv`;
    a.click();
  };

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Financial summary</h3>
          <div className="muted">Collections, auction payouts, and commission totals</div>
        </div>
        <div className="actions no-print">
          <button type="button" className="secondary" onClick={exportCsv}>
            Export CSV
          </button>
          <button type="button" className="secondary" onClick={() => window.print()}>
            Print report
          </button>
        </div>
      </div>

      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

      <div className="toolbar no-print">
        <input
          type="search"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Search chit name, code, or status..."
        />
        <select aria-label="Filter reports by period" value={period} onChange={(e) => setPeriod(e.target.value)}>
          <option value="ALL">All Time</option>
          <option value="MONTH">This Month</option>
          <option value="TODAY">Today</option>
        </select>
        <select aria-label="Filter reports by chit group" value={groupId} onChange={(e) => setGroupId(e.target.value)}>
          <option value="ALL">All Chit Groups</option>
          {groups.map((g) => (
            <option key={g.id} value={g.id}>{g.group_name}</option>
          ))}
        </select>
      </div>

      <div className="cards">
        <div className="card">
          <span className={`card-scope ${period === 'TODAY' ? 'today' : ''}`}>
            {period === 'TODAY' ? 'Today' : period === 'MONTH' ? 'Month' : 'Total'}
          </span>
          <small>Collections</small>
          <div className="metric positive">{loading ? '...' : money(totalCollected)}</div>
        </div>
        <div className="card">
          <span className={`card-scope ${period === 'TODAY' ? 'today' : ''}`}>
            {period === 'TODAY' ? 'Today' : period === 'MONTH' ? 'Month' : 'Total'}
          </span>
          <small>Auction net payouts</small>
          <div className="metric">{loading ? '...' : money(totalPayouts)}</div>
        </div>
        <div className="card">
          <span className={`card-scope ${period === 'TODAY' ? 'today' : ''}`}>
            {period === 'TODAY' ? 'Today' : period === 'MONTH' ? 'Month' : 'Total'}
          </span>
          <small>Paid payouts</small>
          <div className="metric">{loading ? '...' : money(paidPayouts)}</div>
        </div>
        <div className="card">
          <span className={`card-scope ${period === 'TODAY' ? 'today' : ''}`}>
            {period === 'TODAY' ? 'Today' : period === 'MONTH' ? 'Month' : 'Total'}
          </span>
          <small>Admin commission</small>
          <div className="metric">{loading ? '...' : money(totalCommission)}</div>
        </div>
      </div>

      <h3>Chit-wise collections</h3>
      <div className="tablewrap">
        <table>
          <thead>
            <tr>
              <th>Chit</th>
              <th>Members</th>
              <th>Collections</th>
              <th>Auction payouts</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={5} className="empty">Loading report...</td></tr>
            ) : chitRows.length === 0 ? (
              <tr><td colSpan={5} className="empty">No records yet</td></tr>
            ) : (
              chitRowsPg.paginatedItems.map((ch) => (
                <tr key={ch.id}>
                  <td><b>{ch.group_name}</b></td>
                  <td>{ch.enrolled_members || 0}</td>
                  <td className="positive"><b>{money(ch.collected)}</b></td>
                  <td>{money(ch.payouts)}</td>
                  <td><span className="pill">{ch.status || 'ACTIVE'}</span></td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
      <Pagination
        currentPage={chitRowsPg.currentPage}
        totalItems={chitRowsPg.totalItems}
        pageSize={chitRowsPg.pageSize}
        onPageChange={chitRowsPg.setCurrentPage}
        onPageSizeChange={chitRowsPg.setPageSize}
      />
    </div>
  );
}
