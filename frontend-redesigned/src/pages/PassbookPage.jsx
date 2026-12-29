import React, { useState, useEffect, useMemo } from 'react';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import UserAvatar from '../components/UserAvatar';
import TrendChart from '../components/TrendChart';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function PassbookPage() {
  const [members, setMembers] = useState([]);
  const [selectedMemberId, setSelectedMemberId] = useState('');
  const [selectedGroupId, setSelectedGroupId] = useState('ALL');
  const [passbookData, setPassbookData] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    api.get('/admin/members').then((res) => {
      if (res.data?.success) setMembers(Array.isArray(res.data.data) ? res.data.data : []);
    }).catch(() => {});
  }, []);

  const loadPassbook = async (memberId, groupId = 'ALL') => {
    setSelectedMemberId(memberId);
    setSelectedGroupId(groupId);
    if (!memberId) {
      setPassbookData(null);
      return;
    }
    setLoading(true);
    setError('');
    try {
      const params = groupId && groupId !== 'ALL' ? { groupId } : {};
      const res = await api.get(`/admin/members/${memberId}/passbook`, { params });
      if (res.data?.success) setPassbookData(res.data.data);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load member passbook.'));
    } finally {
      setLoading(false);
    }
  };

  const exportCsv = () => {
    if (!passbookData) return;
    const m = passbookData.member || {};
    const rows = [
      ['Date', 'Type', 'Chit Group', 'Mode', 'Amount', 'Reference'],
      ...(passbookData.collections || []).map((c) => [
        formatDate(c.collection_date || c.created_at),
        'Instalment Paid',
        c.group_name || '',
        c.payment_method || 'CASH',
        Number(c.amount || 0),
        c.payment_reference || c.receipt_number || '',
      ]),
      ...(passbookData.auctionsWon || []).map((a) => [
        formatDate(a.auction_date),
        'Prize Payout',
        a.group_name || '',
        a.payout_status || '',
        Number(a.net_payable_amount || 0),
        a.payout_reference || '',
      ]),
    ];
    const csv = rows.map((r) => r.map((v) => `"${String(v ?? '').replace(/"/g, '""')}"`).join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${(m.full_name || 'member').replace(/\s+/g, '_')}_passbook.csv`;
    a.click();
  };

  const m = passbookData?.member || {};
  const enrolled = Array.isArray(passbookData?.enrolledGroups) ? passbookData.enrolledGroups : [];
  const cols = Array.isArray(passbookData?.collections) ? passbookData.collections : [];
  const auctions = Array.isArray(passbookData?.auctionsWon) ? passbookData.auctionsWon : [];
  const dividends = Array.isArray(passbookData?.dividendsLedger) ? passbookData.dividendsLedger : [];
  const sum = passbookData?.summary || {};
  const totalPayable = enrolled.reduce((s, eg) => s + Number(eg.total_chit_value || 0), 0);
  const net = Number(sum.netPosition || 0);
  const netPct = totalPayable > 0 ? Math.min(100, (Math.abs(net) / totalPayable) * 100) : 0;

  const { trendLabels, trendValues } = useMemo(() => {
    const allTx = [
      ...cols.map((c) => ({ date: String(c.collection_date || c.created_at || '').slice(0, 10), delta: -Number(c.amount || 0) })),
      ...auctions.map((a) => ({ date: String(a.auction_date || '').slice(0, 10), delta: Number(a.net_payable_amount || 0) })),
      ...dividends.map((d) => ({ date: String(d.credited_date || '').slice(0, 10), delta: Number(d.dividend_amount || 0) })),
    ].sort((a, b) => a.date.localeCompare(b.date));
    let running = 0;
    const labels = [];
    const values = [];
    allTx.forEach((t) => {
      running += t.delta;
      labels.push(t.date.slice(5) || 'Entry');
      values.push(running);
    });
    return { trendLabels: labels, trendValues: values };
  }, [cols, auctions, dividends]);

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Member passbook</h3>
          <div className="muted">Only confirmed payouts &amp; receipts appear here.</div>
        </div>
      </div>

      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

      <div className="toolbar no-print">
        <select
          id="passMember"
          value={selectedMemberId}
          onChange={(e) => loadPassbook(e.target.value, 'ALL')}
        >
          <option value="">Select member</option>
          {members.map((x) => (
            <option key={x.id} value={x.id}>
              {x.full_name} · {x.phone}
            </option>
          ))}
        </select>

        {passbookData && enrolled.length > 0 && (
          <select
            value={selectedGroupId}
            onChange={(e) => loadPassbook(selectedMemberId, e.target.value)}
          >
            <option value="ALL">All Chit Groups</option>
            {enrolled.map((eg) => (
              <option key={eg.group_id} value={eg.group_id}>{eg.group_name}</option>
            ))}
          </select>
        )}
      </div>

      {loading ? (
        <div className="empty">Loading member passbook...</div>
      ) : !passbookData ? (
        <div className="empty">Choose a member to open their passbook.</div>
      ) : (
        <div id="passbookBody">
          <div className="passbook-head">
            <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
              <UserAvatar photoUrl={m.photo_url} name={m.full_name} gender={m.gender} size={44} />
              <div>
                <h3>{m.full_name}</h3>
                <div className="muted">{m.phone} · {enrolled.length} chit group(s)</div>
              </div>
            </div>
            <div className="actions no-print">
              <button type="button" className="secondary" onClick={() => window.print()}>
                Print passbook
              </button>
              <button type="button" className="secondary" onClick={exportCsv}>
                Export CSV
              </button>
            </div>
          </div>

          <div className="cards">
            <div className="card">
              <small>Total payable across chits</small>
              <div className="metric">{money(totalPayable)}</div>
            </div>
            <div className="card">
              <small>Total instalments paid</small>
              <div className="metric positive">{money(sum.totalPaid)}</div>
            </div>
            <div className="card">
              <small>Total pending across chits</small>
              <div className="metric negative">{money(passbookData.totalPendingSchemeLiability)}</div>
            </div>
            <div className="card">
              <small>Total prize received</small>
              <div className="metric">{money(sum.totalPrizeMoneyWon)}</div>
            </div>
            <div className="card">
              <small>Total dividends received</small>
              <div className="metric positive">{money(sum.totalDividendsEarned)}</div>
            </div>
          </div>

          <TrendChart
            title="Member profit / loss movement"
            labels={trendLabels}
            series={[{ name: 'Net cash position', values: trendValues, color: '#3268c8' }]}
          />

          <div className="panel">
            <div className="panelhead">
              <div>
                <h3>Profit / loss snapshot</h3>
                <div className="muted">Prize payouts + dividends − instalments paid. This is a cash-flow snapshot, not final chit profit while future instalments remain.</div>
              </div>
              <span className={`pill ${net >= 0 ? 'positive' : 'negative'}`}>
                {net > 0.005 ? 'Net received exceeds instalments' : net < -0.005 ? 'Instalments exceed received amount' : 'Break-even so far'}
              </span>
            </div>
            <div className={`metric ${net >= 0 ? 'positive' : 'negative'}`}>
              {net >= 0 ? '+' : ''}{money(net)}
            </div>
            <div className="net-track" style={{ height: 14, background: '#edf1f7', borderRadius: 20, overflow: 'hidden', marginTop: 12 }}>
              <div
                style={{
                  height: '100%',
                  width: `${netPct}%`,
                  background: net >= 0 ? 'linear-gradient(90deg,#27a66b,#7bd6a7)' : 'linear-gradient(90deg,#d45b5b,#f2a0a0)',
                  borderRadius: 20,
                  animation: 'progressGrow 1.2s ease-out',
                }}
              />
            </div>
            <div className="muted" style={{ marginTop: 7 }}>
              {net >= 0 ? 'Received so far is higher than instalments paid.' : 'Instalments paid are higher than prize and dividend receipts so far.'}
            </div>
          </div>

          <div className="note">
            Each chit has its own independent balance. Dividends and prize payouts do not reduce instalment pending.
          </div>

          <h3>Chit-wise balances &amp; dividends</h3>
          {enrolled.length === 0 ? (
            <div className="empty">This member is not assigned to any chit yet.</div>
          ) : (
            enrolled.map((x) => {
              const groupDivs = dividends.filter((d) => Number(d.group_id) === Number(x.group_id));
              return (
                <div className="panel" key={x.group_id}>
                  <div className="panelhead">
                    <h3>{x.group_name}</h3>
                    <span className="pill">{x.is_prized ? 'Prized' : 'Eligible'}</span>
                  </div>
                  <div className="cards">
                    <div className="card">
                      <small>Chit payable</small>
                      <div className="metric">{money(x.total_chit_value)}</div>
                    </div>
                    <div className="card">
                      <small>Paid in this chit</small>
                      <div className="metric positive">{money(x.total_paid_in_group)}</div>
                    </div>
                    <div className="card">
                      <small>Pending in this chit</small>
                      <div className="metric negative">{money(x.pending_scheme_balance)}</div>
                    </div>
                    <div className="card">
                      <small>Prize received</small>
                      <div className="metric">{money(auctions.filter((a) => Number(a.group_id) === Number(x.group_id)).reduce((s, a) => s + Number(a.net_payable_amount || 0), 0))}</div>
                    </div>
                    <div className="card">
                      <small>Dividend received</small>
                      <div className="metric positive">{money(groupDivs.reduce((s, d) => s + Number(d.dividend_amount || 0), 0))}</div>
                    </div>
                  </div>
                  {groupDivs.length > 0 ? (
                    <>
                      <h4>Dividend history</h4>
                      <div className="tablewrap">
                        <table>
                          <thead>
                            <tr>
                              <th>Date</th>
                              <th>Auction</th>
                              <th>Dividend received</th>
                            </tr>
                          </thead>
                          <tbody>
                            {groupDivs.map((d) => (
                              <tr key={d.id}>
                                <td>{formatDate(d.credited_date)}</td>
                                <td>Period {d.period_number}</td>
                                <td className="positive"><b>{money(d.dividend_amount)}</b></td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      </div>
                    </>
                  ) : (
                    <div className="muted">No dividend distribution recorded for this chit.</div>
                  )}
                </div>
              );
            })
          )}

          <div className="panel">
            <h3>All transactions ({cols.length + auctions.length + dividends.length})</h3>
            <div className="tablewrap">
              <table>
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Transaction</th>
                    <th>Chit group</th>
                    <th>Details</th>
                    <th className="right">Amount</th>
                  </tr>
                </thead>
                <tbody>
                  {cols.length === 0 && auctions.length === 0 && dividends.length === 0 ? (
                    <tr><td colSpan={5} className="empty">No records yet</td></tr>
                  ) : (
                    <>
                      {cols.map((c) => (
                        <tr key={`c-${c.id}`}>
                          <td>{formatDate(c.collection_date || c.created_at)}</td>
                          <td>Instalment paid</td>
                          <td>{c.group_name}</td>
                          <td>{c.agent_name || 'Administrator'} · {c.payment_method || 'CASH'}</td>
                          <td className="right positive"><b>{money(c.amount)}</b></td>
                        </tr>
                      ))}
                      {auctions.map((a) => (
                        <tr key={`a-${a.id}`}>
                          <td>{formatDate(a.auction_date)}</td>
                          <td>Prize payout ({a.payout_status})</td>
                          <td>{a.group_name}</td>
                          <td>Period {a.period_number} {a.payout_reference ? `· ${a.payout_reference}` : ''}</td>
                          <td className="right"><b>{money(a.net_payable_amount)}</b></td>
                        </tr>
                      ))}
                      {dividends.map((d) => (
                        <tr key={`d-${d.id}`}>
                          <td>{formatDate(d.credited_date)}</td>
                          <td>Dividend received</td>
                          <td>{d.group_name}</td>
                          <td>Period {d.period_number}</td>
                          <td className="right positive"><b>{money(d.dividend_amount)}</b></td>
                        </tr>
                      ))}
                    </>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
