import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AdminDashboard() {
  const navigate = useNavigate();
  const [data, setData] = useState(null);
  const [allTimeCollected, setAllTimeCollected] = useState(0);
  const [loading, setLoading] = useState(true);

  const fetchDashboard = async () => {
    try {
      const [ovRes, repRes] = await Promise.allSettled([
        api.get('/admin/overview'),
        api.get('/admin/reports', { params: { period: 'ALL', groupId: 'ALL' } }),
      ]);
      if (ovRes.status === 'fulfilled' && ovRes.value.data?.success) {
        setData(ovRes.value.data.data);
      }
      if (repRes.status === 'fulfilled' && repRes.value.data?.success) {
        setAllTimeCollected(Number(repRes.value.data.data?.summary?.totalCollected || 0));
      }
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

  const todayTotal = Number(data?.todayTotal ?? data?.todayCollectionsTotal ?? 0);
  const todayCash = Number(data?.todayCash ?? data?.todayCashTotal ?? 0);
  const todayOnline = Number(data?.todayOnline ?? data?.todayOnlineTotal ?? 0);
  const pendingAdvances = Number(data?.totalPendingAdvances || 0);

  const totalGroups = Number(data?.totalGroups || 0);
  const totalMembers = Number(data?.totalMembers || 0);
  const totalAgents = Number(data?.totalAgents || 0);
  const totalCollected = allTimeCollected || Number(data?.totalCollectedAllTime || data?.totalCollected || 0);
  const totalAuctionsCount = Number(data?.totalAuctionsCount ?? data?.monthlyAuctionsCount ?? 0);

  const recentCollections = Array.isArray(data?.recentCollections) ? data.recentCollections.slice(0, 8) : [];

  return (
    <>
      <div className="cards dashboard-balance-cards">
        <div className="card balance-highlight">
          <small>◈ Today&apos;s Receipts</small>
          <div className="metric">{loading ? '...' : money(todayTotal)}</div>
          <span className="muted">
            Cash: {money(todayCash)} · UPI: {money(todayOnline)}
          </span>
        </div>

        <button
          type="button"
          className="card carry-highlight carry-card-button"
          onClick={() => navigate('/admin/reports')}
          aria-label="Open financial reports"
        >
          <small>↗ Pending Recoveries</small>
          <div className="metric">{loading ? '...' : money(pendingAdvances)}</div>
          <span className="muted">
            Click to view chit &amp; recovery reports <span aria-hidden="true">↗</span>
          </span>
        </button>
      </div>

      <div className="cards" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(180px, 1fr))' }}>
        <div className="card">
          <small>Total Chit Groups</small>
          <div className="metric">{loading ? '...' : totalGroups}</div>
        </div>
        <div className="card">
          <small>Members</small>
          <div className="metric">{loading ? '...' : totalMembers}</div>
        </div>
        <div className="card">
          <small>Route Agents</small>
          <div className="metric">{loading ? '...' : totalAgents}</div>
        </div>
        <div className="card">
          <small>Total Collections</small>
          <div className="metric">{loading ? '...' : money(totalCollected)}</div>
        </div>
        <div className="card">
          <small>Auctions Completed</small>
          <div className="metric">{loading ? '...' : totalAuctionsCount}</div>
        </div>
      </div>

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
          <button
            type="button"
            className="secondary"
            onClick={() => navigate('/admin/collections')}
          >
            View all →
          </button>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Date</th>
                <th>Member</th>
                <th>Chit Group</th>
                <th>Mode</th>
                <th>Collected By</th>
                <th className="right">Amount</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr>
                  <td colSpan={6} className="empty">Loading recent activity...</td>
                </tr>
              ) : recentCollections.length === 0 ? (
                <tr>
                  <td colSpan={6} className="empty">No records yet</td>
                </tr>
              ) : (
                recentCollections.map((c) => (
                  <tr key={c.id}>
                    <td>{formatDate(c.collection_date || c.created_at)}</td>
                    <td><b>{c.member_name || 'Member'}</b></td>
                    <td>{c.group_name || 'Chit Group'}</td>
                    <td><span className="pill">{c.payment_mode || 'CASH'}</span></td>
                    <td>{c.agent_name || 'Administrator'}</td>
                    <td className="right positive"><b>{money(c.amount_paid || c.amount)}</b></td>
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
