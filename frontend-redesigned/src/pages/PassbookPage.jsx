import React, { useState, useEffect } from 'react';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import UserAvatar from '../components/UserAvatar';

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
      if (res.data?.success) setMembers(res.data.data || []);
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
  const enrolled = passbookData?.enrolledGroups || [];
  const cols = passbookData?.collections || [];
  const auctions = passbookData?.auctionsWon || [];
  const dividends = passbookData?.dividendsLedger || [];
  const sum = passbookData?.summary || {};
  const net = Number(sum.netPosition || 0);

  return (
    <div className="panel">
      <div className="panelhead">
        <div>
          <h3>Member passbook</h3>
          <div className="muted">Choose a member to open their full chit ledger, payouts, and receipts</div>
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
              <small>Total instalments paid</small>
              <div className="metric positive">{money(sum.totalPaid)}</div>
            </div>
            <div className="card">
              <small>Total prize received</small>
              <div className="metric">{money(sum.totalPrizeMoneyWon)}</div>
            </div>
            <div className="card">
              <small>Total dividends credited</small>
              <div className="metric positive">{money(sum.totalDividendsEarned)}</div>
            </div>
            <div className="card">
              <small>Pending liability</small>
              <div className="metric negative">{money(passbookData.totalPendingSchemeLiability)}</div>
            </div>
          </div>

          <div className="panel">
            <div className="panelhead">
              <div>
                <h3>Profit / loss snapshot</h3>
                <div className="muted">Prize payouts + dividends − instalments paid</div>
              </div>
              <span className={`pill ${net >= 0 ? 'positive' : 'negative'}`}>
                {net >= 0 ? 'Net received' : 'Instalments paid exceed receipts'}
              </span>
            </div>
            <div className={`metric ${net >= 0 ? 'positive' : 'negative'}`}>
              {net >= 0 ? '+' : ''}{money(net)}
            </div>
          </div>

          <h3>Chit-wise balances &amp; dividends</h3>
          {enrolled.length === 0 ? (
            <div className="empty">This member is not assigned to any chit yet.</div>
          ) : (
            enrolled.map((x) => (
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
                    <small>Pending balance</small>
                    <div className="metric negative">{money(x.pending_scheme_balance)}</div>
                  </div>
                  <div className="card">
                    <small>Advance credit</small>
                    <div className="metric">{money(x.advance_balance)}</div>
                  </div>
                </div>
              </div>
            ))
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
