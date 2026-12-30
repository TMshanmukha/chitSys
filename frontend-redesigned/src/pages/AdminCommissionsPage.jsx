import React, { useState, useEffect } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AdminCommissionsPage() {
  const [data, setData] = useState({});
  const [duesItems, setDuesItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [tab, setTab] = useState('COMMISSIONS'); // COMMISSIONS | ADVANCES | PAYMENTS | SECURITY
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const [recoverTarget, setRecoverTarget] = useState(null);
  const [pwForm, setPwForm] = useState({ current_password: '', new_password: '' });
  const [savingPw, setSavingPw] = useState(false);

  const loadData = async () => {
    try {
      const [res, duesRes] = await Promise.allSettled([
        api.get('/admin/commissions'),
        api.get('/admin/pending-dues'),
      ]);
      if (res.status === 'fulfilled' && res.value.data?.success) {
        setData(res.value.data.data || {});
      }
      if (duesRes.status === 'fulfilled' && duesRes.value.data?.success) {
        setDuesItems(duesRes.value.data.data?.items || []);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load admin profile data.'));
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['collections', 'auctions', 'advances'], () => {
    loadData();
  });

  const handleRecover = async (adv) => {
    try {
      await api.post('/admin/pending-dues/recover', {
        advance_id: adv.advance_id || adv.id,
        group_id: adv.group_id,
        member_id: adv.member_id,
        recovered_amount: adv.advance_amount,
        notes: 'Repaid and confirmed on Admin Profile',
      });
      setRecoverTarget(null);
      setSuccess(`Recorded repayment of ${money(adv.advance_amount)} from ${adv.member_name}.`);
      await loadData();
    } catch (err) {
      setRecoverTarget(null);
      setError(getFriendlyErrorMessage(err, 'Failed to mark advance recovered.'));
    }
  };

  const handleChangePassword = async (e) => {
    e.preventDefault();
    setSavingPw(true);
    setError('');
    setSuccess('');
    try {
      await api.put('/admin/security/password', pwForm);
      setSuccess('Password updated successfully.');
      setPwForm({ current_password: '', new_password: '' });
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update password.'));
    } finally {
      setSavingPw(false);
    }
  };

  const overview = data.financialOverview || {};
  const user = data.adminUser || {};
  const auctionLedger = data.auctionLedger || [];
  const paymentsLedger = data.paymentsLedger || [];
  const adminAdvances = data.adminAdvances?.length ? data.adminAdvances : duesItems;
  const totalPendingDues = duesItems.reduce((s, d) => s + Number(d.advance_amount || d.pendingAmount || 0), 0);

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Commission Earned</small>
          <div className="metric positive">{loading ? '...' : money(overview.totalForemanCommission)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Total</span>
          <small>Total Inflows</small>
          <div className="metric">{loading ? '...' : money(overview.totalCollectionsReceived)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Open</span>
          <small>Pending Recoveries</small>
          <div className="metric negative">{loading ? '...' : money(overview.pendingAdvancesAmount || totalPendingDues)}</div>
        </div>
        <div className="card">
          <span className="card-scope">Profile</span>
          <small>Account</small>
          <div className="metric" style={{ fontSize: 18 }}>{user.full_name || 'Administrator'}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Admin profile &amp; earnings</h3>
            <div className="muted">Commission register, pending recoveries, and security</div>
          </div>
          <div className="actions">
            <button type="button" className={tab === 'COMMISSIONS' ? '' : 'secondary'} onClick={() => setTab('COMMISSIONS')}>
              Commissions ({auctionLedger.length})
            </button>
            <button type="button" className={tab === 'ADVANCES' ? '' : 'secondary'} onClick={() => setTab('ADVANCES')}>
              Recoveries ({adminAdvances.length})
            </button>
            <button type="button" className={tab === 'PAYMENTS' ? '' : 'secondary'} onClick={() => setTab('PAYMENTS')}>
              Payments ({paymentsLedger.length})
            </button>
            <button type="button" className={tab === 'SECURITY' ? '' : 'secondary'} onClick={() => setTab('SECURITY')}>
              Security
            </button>
          </div>
        </div>

        {tab === 'COMMISSIONS' && (
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Chit group</th>
                  <th>Round</th>
                  <th>Winner</th>
                  <th>Pool</th>
                  <th>Commission</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {auctionLedger.length === 0 ? (
                  <tr><td colSpan={7} className="empty">No commission entries yet</td></tr>
                ) : (
                  auctionLedger.map((a) => (
                    <tr key={a.id}>
                      <td>{formatDate(a.auction_date)}</td>
                      <td><b>{a.group_name}</b></td>
                      <td>Period {a.period_number}</td>
                      <td>{a.winner_name || '—'}</td>
                      <td>{money(a.total_pool_amount)}</td>
                      <td className="positive"><b>{money(a.foreman_commission)}</b></td>
                      <td><span className="pill">{a.payout_status || 'PENDING'}</span></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}

        {tab === 'ADVANCES' && (
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Member</th>
                  <th>Chit group</th>
                  <th>Amount</th>
                  <th>Status</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {adminAdvances.length === 0 ? (
                  <tr><td colSpan={6} className="empty">No pending advances</td></tr>
                ) : (
                  adminAdvances.map((adv) => (
                    <tr key={adv.id}>
                      <td>{formatDate(adv.advance_date)}</td>
                      <td><b>{adv.member_name}</b></td>
                      <td>{adv.group_name}</td>
                      <td className="negative"><b>{money(adv.advance_amount)}</b></td>
                      <td><span className="pill">{adv.status || 'PENDING'}</span></td>
                      <td>
                        {adv.status !== 'RECOVERED' ? (
                          <button type="button" className="secondary" onClick={() => setRecoverTarget(adv)}>
                            Mark recovered
                          </button>
                        ) : (
                          'Recovered'
                        )}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}

        {tab === 'PAYMENTS' && (
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Member</th>
                  <th>Chit group</th>
                  <th>Mode</th>
                  <th>Collected by</th>
                  <th className="right">Amount</th>
                </tr>
              </thead>
              <tbody>
                {paymentsLedger.length === 0 ? (
                  <tr><td colSpan={6} className="empty">No payments recorded</td></tr>
                ) : (
                  paymentsLedger.slice(0, 100).map((p) => (
                    <tr key={p.id}>
                      <td>{formatDate(p.collection_date)}</td>
                      <td><b>{p.member_name}</b></td>
                      <td>{p.group_name}</td>
                      <td><span className="pill">{p.payment_method || 'CASH'}</span></td>
                      <td>{p.agent_name || 'Administrator'}</td>
                      <td className="right positive"><b>{money(p.amount)}</b></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        )}

        {tab === 'SECURITY' && (
          <form onSubmit={handleChangePassword}>
            <div className="formgrid">
              <div className="field">
                <label>Current password *</label>
                <input
                  type="password"
                  required
                  value={pwForm.current_password}
                  onChange={(e) => setPwForm({ ...pwForm, current_password: e.target.value })}
                />
              </div>
              <div className="field">
                <label>New password *</label>
                <input
                  type="password"
                  required
                  value={pwForm.new_password}
                  onChange={(e) => setPwForm({ ...pwForm, new_password: e.target.value })}
                />
              </div>
            </div>
            <div className="actions" style={{ marginTop: 14 }}>
              <button type="submit" disabled={savingPw}>
                {savingPw ? 'Updating...' : 'Update password'}
              </button>
            </div>
          </form>
        )}
      </div>

      <ConfirmModal
        isOpen={Boolean(recoverTarget)}
        onClose={() => setRecoverTarget(null)}
        onConfirm={() => handleRecover(recoverTarget)}
        title="Confirm Advance Recovery"
        message={`Mark ${money(recoverTarget?.advance_amount)} from ${recoverTarget?.member_name} as recovered?`}
        confirmLabel="Mark Recovered"
      />
    </>
  );
}
