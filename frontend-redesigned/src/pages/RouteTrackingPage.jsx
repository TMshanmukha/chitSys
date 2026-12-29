import React, { useState, useEffect } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function RouteTrackingPage() {
  const [overview, setOverview] = useState(null);
  const [ledger, setLedger] = useState(null);
  const [mode, setMode] = useState('DAILY');
  const [date, setDate] = useState(getServerYMD());
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const loadAll = async () => {
    try {
      const [ovRes, legRes] = await Promise.allSettled([
        api.get('/admin/tracking/overview'),
        api.get('/admin/tracking/agents-daily', {
          params: mode === 'ALL_TIME' ? { mode: 'ALL_TIME' } : { mode: 'DAILY', date },
        }),
      ]);
      if (ovRes.status === 'fulfilled' && ovRes.value.data?.success) {
        setOverview(ovRes.value.data.data);
      }
      if (legRes.status === 'fulfilled' && legRes.value.data?.success) {
        setLedger(legRes.value.data.data);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load route tracking.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadAll();
  }, [mode, date]);

  useRealtimeSync(['collections', 'day_submissions', 'agents', 'groups'], () => {
    loadAll();
  });

  const routes = Array.isArray(overview?.routes) ? overview.routes : [];
  const agents = Array.isArray(ledger?.agents) ? ledger.agents : [];

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

      <div className="cards">
        <div className="card">
          <small>Active Routes</small>
          <div className="metric">{loading ? '...' : routes.length}</div>
        </div>
        <div className="card">
          <small>Agents Tracked</small>
          <div className="metric">{loading ? '...' : agents.length}</div>
        </div>
        <div className="card">
          <small>Total Collections</small>
          <div className="metric positive">
            {money(agents.reduce((s, a) => s + Number(a.totalCollected ?? a.total_collected ?? 0), 0))}
          </div>
        </div>
        <div className="card">
          <small>Cash Collected</small>
          <div className="metric">
            {money(agents.reduce((s, a) => s + Number(a.cashCollected ?? a.cash_collected ?? 0), 0))}
          </div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Agent performance ledger</h3>
            <div className="muted">Daily and cumulative collection totals per field agent</div>
          </div>
          <button type="button" className="secondary" onClick={loadAll}>Refresh</button>
        </div>

        <div className="toolbar">
          <select value={mode} onChange={(e) => setMode(e.target.value)}>
            <option value="DAILY">Daily View</option>
            <option value="ALL_TIME">All-Time Totals</option>
          </select>
          {mode === 'DAILY' && (
            <input type="date" value={date} onChange={(e) => setDate(e.target.value)} />
          )}
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Agent</th>
                <th>Phone</th>
                <th>Receipts</th>
                <th>Cash</th>
                <th>UPI / Bank</th>
                <th>Total collected</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={7} className="empty">Loading agent ledger...</td></tr>
              ) : agents.length === 0 ? (
                <tr><td colSpan={7} className="empty">No agent activity found</td></tr>
              ) : (
                agents.map((a) => (
                  <tr key={a.agentId || a.agent_id || a.id}>
                    <td><b>{a.fullName || a.full_name || a.agent_name}</b></td>
                    <td>{a.phone || '—'}</td>
                    <td>{a.receiptsCount ?? a.receipts_count ?? a.total_receipts ?? 0}</td>
                    <td>{money(a.cashCollected ?? a.cash_collected)}</td>
                    <td>{money(a.onlineCollected ?? a.upi_collected ?? a.online_collected)}</td>
                    <td className="positive"><b>{money(a.totalCollected ?? a.total_collected)}</b></td>
                    <td>
                      <span className="pill">
                        {a.isOnLeave ? 'On Leave' : a.isActive === false ? 'Inactive' : 'Active'}
                      </span>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      <div className="panel">
        <h3>Chit routes overview ({routes.length})</h3>
        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Chit scheme</th>
                <th>Location</th>
                <th>Frequency</th>
                <th>Assigned agent(s)</th>
                <th>Stops / Visited</th>
              </tr>
            </thead>
            <tbody>
              {routes.length === 0 ? (
                <tr><td colSpan={5} className="empty">No active routes</td></tr>
              ) : (
                routes.map((r) => (
                  <tr key={r.id}>
                    <td><b>{r.group_name}</b></td>
                    <td>{r.location_name || 'Main Route'}</td>
                    <td>{r.frequency}</td>
                    <td>{r.assignedAgent?.name || r.assigned_agents || 'Open Pool'}</td>
                    <td>
                      <span className="pill">
                        {r.stats?.visitedStops ?? 0} / {r.stats?.totalStops ?? r.total_stops ?? 0}
                      </span>
                    </td>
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
