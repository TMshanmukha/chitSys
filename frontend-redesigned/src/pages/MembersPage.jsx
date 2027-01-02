import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import PhotoPickerField from '../components/PhotoPickerField';
import UserAvatar from '../components/UserAvatar';
import TrendChart from '../components/TrendChart';
import ConfirmModal from '../components/ConfirmModal';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function MembersPage() {
  const [members, setMembers] = useState([]);
  const [groups, setGroups] = useState([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ACTIVE');
  const [statusConfirm, setStatusConfirm] = useState(null);
  const [statusUpdating, setStatusUpdating] = useState(false);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Add / Edit Member modal state
  const [showForm, setShowForm] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [saving, setSaving] = useState(false);
  const [photoUploading, setPhotoUploading] = useState(false);
  const [form, setForm] = useState({
    full_name: '',
    phone: '',
    alternate_phone: '',
    address: '',
    kyc_type: 'Aadhaar',
    kyc_number: '',
    photo_url: '',
    gender: '',
    enroll_group_id: '',
  });

  // Member Passbook state
  const [passbookData, setPassbookData] = useState(null);
  const [passbookLoading, setPassbookLoading] = useState(false);
  const [passbookGroupId, setPassbookGroupId] = useState('ALL');
  const [pbColSearch, setPbColSearch] = useState('');

  const loadData = async () => {
    try {
      const [mRes, gRes] = await Promise.all([
        api.get('/admin/members'),
        api.get('/admin/groups'),
      ]);
      if (mRes.data?.success) setMembers(mRes.data.data || []);
      if (gRes.data?.success) setGroups(gRes.data.data || []);
    } catch (err) {
      console.error('Failed to load members:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['members', 'collections', 'groups', 'auctions'], () => {
    loadData();
  });

  const openAddForm = () => {
    setEditingId(null);
    setError('');
    setForm({
      full_name: '',
      phone: '',
      alternate_phone: '',
      address: '',
      kyc_type: 'Aadhaar',
      kyc_number: '',
      photo_url: '',
      gender: '',
      enroll_group_id: '',
    });
    setShowForm(true);
  };

  const openEditForm = (m) => {
    setEditingId(m.id);
    setError('');
    setForm({
      full_name: m.full_name || '',
      phone: m.phone || '',
      alternate_phone: m.alternate_phone || '',
      address: m.address || '',
      kyc_type: m.kyc_type || 'Aadhaar',
      kyc_number: m.kyc_number || '',
      photo_url: m.photo_url || '',
      gender: m.gender || '',
      enroll_group_id: '',
    });
    setShowForm(true);
  };

  const handleSaveMember = async (e) => {
    e.preventDefault();
    if (photoUploading) {
      setError('Please wait for photo upload to finish.');
      return;
    }
    setError('');
    setSaving(true);
    try {
      const payload = {
        full_name: form.full_name.trim(),
        phone: form.phone.trim(),
        alternate_phone: form.alternate_phone.trim() || null,
        address: form.address.trim() || null,
        kyc_type: form.kyc_type || 'Aadhaar',
        kyc_number: form.kyc_number.trim() || null,
        photo_url: form.photo_url || null,
        gender: form.gender || null,
      };

      if (editingId) {
        await api.put(`/admin/members/${editingId}`, payload);
        setSuccess('Member details updated.');
      } else {
        const res = await api.post('/admin/members', payload);
        const newMemberId = res.data?.memberId;
        if (newMemberId && form.enroll_group_id) {
          await api.post('/admin/members/enroll', {
            group_id: Number(form.enroll_group_id),
            member_id: Number(newMemberId),
          });
        }
        setSuccess('Member registered successfully.');
      }
      setShowForm(false);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save member.'));
    } finally {
      setSaving(false);
    }
  };

  const openPassbook = async (memberId, groupId = 'ALL') => {
    setPassbookLoading(true);
    setPassbookGroupId(groupId);
    setError('');
    try {
      const params = groupId && groupId !== 'ALL' ? { groupId } : {};
      const res = await api.get(`/admin/members/${memberId}/passbook`, { params });
      if (res.data?.success) {
        setPassbookData(res.data.data);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to open member passbook.'));
    } finally {
      setPassbookLoading(false);
    }
  };

  const exportPassbookCsv = () => {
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
      ...(passbookData.dividendsLedger || []).map((d) => [
        formatDate(d.credited_date),
        'Dividend Credited',
        d.group_name || '',
        d.status || '',
        Number(d.dividend_amount || 0),
        '',
      ]),
    ];
    const csv = rows.map((r) => r.map((v) => `"${String(v ?? '').replace(/"/g, '""')}"`).join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${(m.full_name || 'member').replace(/\s+/g, '_')}_passbook.csv`;
    a.click();
  };

  const isMemberActive = (m) => m?.is_active !== 0 && m?.is_active !== false;

  const activeCount = useMemo(
    () => members.filter((m) => isMemberActive(m)).length,
    [members]
  );
  const inactiveCount = members.length - activeCount;

  const filteredMembers = useMemo(() => {
    const q = search.trim().toLowerCase();
    return members.filter((m) => {
      const active = isMemberActive(m);
      if (statusFilter === 'ACTIVE' && !active) return false;
      if (statusFilter === 'INACTIVE' && active) return false;
      if (!q) return true;
      return (
        String(m.full_name || '').toLowerCase().includes(q) ||
        String(m.phone || '').toLowerCase().includes(q) ||
        String(m.kyc_number || '').toLowerCase().includes(q)
      );
    });
  }, [members, search, statusFilter]);

  const membersPg = usePagination(filteredMembers, 10, `${search}|${statusFilter}`);
  const pbColsList = passbookData?.collections || [];
  const filteredPbCols = useMemo(() => {
    const q = pbColSearch.trim().toLowerCase();
    if (!q) return pbColsList;
    return pbColsList.filter(
      (c) =>
        String(c.group_name || '').toLowerCase().includes(q) ||
        String(c.agent_name || '').toLowerCase().includes(q) ||
        String(c.payment_method || '').toLowerCase().includes(q) ||
        String(c.payment_reference || c.notes || c.receipt_number || '').toLowerCase().includes(q) ||
        String(formatDate(c.collection_date || c.created_at) || '').toLowerCase().includes(q)
    );
  }, [pbColsList, pbColSearch]);
  const pbColsPg = usePagination(filteredPbCols, 10, pbColSearch);

  const handleConfirmMemberStatus = async () => {
    if (!statusConfirm?.member) return;
    const { member, nextActive } = statusConfirm;
    setStatusUpdating(true);
    setError('');
    setSuccess('');
    try {
      await api.put(`/admin/members/${member.id}`, { is_active: nextActive });
      setSuccess(
        nextActive
          ? `${member.full_name} restored to active members.`
          : `${member.full_name} marked as inactive. All past records remain saved.`
      );
      setStatusConfirm(null);
      await loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update member status.'));
      setStatusConfirm(null);
    } finally {
      setStatusUpdating(false);
    }
  };

  // Passbook View matching chit_manager_redesigned.html renderPassbook()
  if (passbookData) {
    const m = passbookData.member || {};
    const enrolled = passbookData.enrolledGroups || [];
    const cols = passbookData.collections || [];
    const auctions = passbookData.auctionsWon || [];
    const dividends = passbookData.dividendsLedger || [];
    const sum = passbookData.summary || {};
    const totalPayable = enrolled.reduce((s, eg) => s + Number(eg.total_payable_in_group || eg.total_chit_value || 0), 0);
    const net = Number(sum.netPosition || 0);
    const netPct = totalPayable > 0 ? Math.min(100, (Math.abs(net) / totalPayable) * 100) : 0;
    const allTx = [
      ...cols.map((c) => ({ date: String(c.collection_date || c.created_at || '').slice(0, 10), delta: -Number(c.amount || 0) })),
      ...auctions.map((a) => ({ date: String(a.auction_date || '').slice(0, 10), delta: Number(a.net_payable_amount || 0) })),
      ...dividends.map((d) => ({ date: String(d.credited_date || '').slice(0, 10), delta: Number(d.dividend_amount || 0) })),
    ].sort((a, b) => a.date.localeCompare(b.date));
    let running = 0;
    const trendLabels = [];
    const trendValues = [];
    allTx.forEach((t) => {
      running += t.delta;
      trendLabels.push(t.date.slice(5) || 'Entry');
      trendValues.push(running);
    });

    return (
      <div className="panel">
        <div className="panelhead">
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <UserAvatar photoUrl={m.photo_url} name={m.full_name} gender={m.gender} size={44} />
            <div>
              <h3>{m.full_name}</h3>
              <div className="muted">
                {m.phone} · {enrolled.length} chit group(s)
              </div>
            </div>
          </div>

          <div className="actions no-print">
            <select
              aria-label="Filter member passbook by chit group"
              value={passbookGroupId}
              onChange={(e) => openPassbook(m.id, e.target.value)}
              style={{ maxWidth: 220, border: '1px solid #dce3ed', borderRadius: 8, padding: '8px 10px' }}
            >
              <option value="ALL">All Chit Groups</option>
              {enrolled.map((eg) => (
                <option key={eg.group_id} value={eg.group_id}>{eg.group_name}</option>
              ))}
            </select>
            <button type="button" className="secondary" onClick={() => window.print()}>
              Print passbook
            </button>
            <button type="button" className="secondary" onClick={exportPassbookCsv}>
              Export CSV
            </button>
            <button type="button" className="secondary" onClick={() => setPassbookData(null)}>
              ← Back to members
            </button>
          </div>
        </div>

        <div className="cards">
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total payable across chits</small>
            <div className="metric">{money(totalPayable)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total instalments paid</small>
            <div className="metric positive">{money(sum.totalPaid)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Balance</span>
            <small>Total pending across chits</small>
            <div className="metric negative">{money(passbookData.totalPendingSchemeLiability)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total prize received</small>
            <div className="metric">{money(sum.totalPrizeMoneyWon)}</div>
          </div>
          <div className="card">
            <span className="card-scope">Total</span>
            <small>Total dividends received</small>
            <div className="metric positive">{money(sum.totalDividendsEarned)}</div>
          </div>
        </div>

        <TrendChart
          title="Member profit / loss movement"
          labels={trendLabels}
          valueMode="latest"
          badgeText="Net Cash Balance"
          subtext={`${trendLabels.length} transactions · Prize + Dividends − Paid`}
          series={[{ name: 'Net cash position', values: trendValues, color: '#2463c7' }]}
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

        <h3>Chit-wise balances ({enrolled.length})</h3>
        {enrolled.length === 0 ? (
          <div className="empty">This member is not assigned to any chit yet.</div>
        ) : (
          enrolled.map((eg) => (
            <div className="panel" key={eg.group_id}>
              <div className="panelhead">
                <h3>{eg.group_name}</h3>
                <span className="pill">{eg.is_prized ? 'Prized' : 'Unprized'}</span>
              </div>
              <div className="cards">
                <div className="card">
                  <small>Total Payable</small>
                  <div className="metric">{money(eg.total_payable_in_group || eg.total_chit_value)}</div>
                </div>
                <div className="card">
                  <small>Paid in this Chit</small>
                  <div className="metric positive">{money(eg.total_paid_in_group)}</div>
                </div>
                <div className="card">
                  <small>Pending Balance</small>
                  <div className="metric negative">{money(eg.pending_scheme_balance)}</div>
                </div>
                <div className="card">
                  <small>Advance Credit</small>
                  <div className="metric">{money(eg.advance_balance)}</div>
                </div>
              </div>
            </div>
          ))
        )}

        <div className="panel">
          <div className="panelhead">
            <h3>Payment &amp; Receipt Ledger ({filteredPbCols.length})</h3>
            <div className="cm-panel-search">
              <input
                type="search"
                value={pbColSearch}
                onChange={(e) => setPbColSearch(e.target.value)}
                placeholder="Search chit, agent, mode, note..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Chit Group</th>
                  <th>Mode</th>
                  <th>Collected By</th>
                  <th>Reference / Note</th>
                  <th className="right">Amount</th>
                </tr>
              </thead>
              <tbody>
                {filteredPbCols.length === 0 ? (
                  <tr><td colSpan={6} className="empty">{pbColsList.length === 0 ? 'No payments recorded yet' : 'No matching receipts found'}</td></tr>
                ) : (
                  pbColsPg.paginatedItems.map((c) => (
                    <tr key={c.id}>
                      <td>{formatDate(c.collection_date || c.created_at)}</td>
                      <td><b>{c.group_name}</b></td>
                      <td><span className="pill">{c.payment_method || 'CASH'}</span></td>
                      <td>{c.agent_name || 'Administrator'}</td>
                      <td>{c.payment_reference || c.notes || c.receipt_number || '—'}</td>
                      <td className="right positive"><b>{money(c.amount)}</b></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={pbColsPg.currentPage}
            totalItems={pbColsPg.totalItems}
            pageSize={pbColsPg.pageSize}
            onPageChange={pbColsPg.setCurrentPage}
            onPageSizeChange={pbColsPg.setPageSize}
          />
        </div>

        {(auctions.length > 0 || dividends.length > 0) && (
          <div className="panel">
            <h3>Prizes &amp; Dividends</h3>
            <div className="tablewrap">
              <table>
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Type</th>
                    <th>Chit Group</th>
                    <th>Period</th>
                    <th className="right">Amount</th>
                  </tr>
                </thead>
                <tbody>
                  {auctions.map((a) => (
                    <tr key={`auc-${a.id}`}>
                      <td>{formatDate(a.auction_date)}</td>
                      <td>Prize Won ({a.payout_status})</td>
                      <td><b>{a.group_name}</b></td>
                      <td>Period {a.period_number}</td>
                      <td className="right"><b>{money(a.net_payable_amount)}</b></td>
                    </tr>
                  ))}
                  {dividends.map((d) => (
                    <tr key={`div-${d.id}`}>
                      <td>{formatDate(d.credited_date)}</td>
                      <td>Dividend</td>
                      <td><b>{d.group_name}</b></td>
                      <td>Period {d.period_number}</td>
                      <td className="right positive"><b>{money(d.dividend_amount)}</b></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </div>
    );
  }

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Member directory ({filteredMembers.length})</h3>
            <div className="muted">Registered chit subscribers</div>
          </div>
          <button type="button" onClick={openAddForm}>
            + Add member
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search member name, phone, or KYC..."
          />
          <select
            aria-label="Filter members by status"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="ACTIVE">Active ({activeCount})</option>
            <option value="INACTIVE">Inactive ({inactiveCount})</option>
            <option value="ALL">All ({members.length})</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Member</th>
                <th>Phone</th>
                <th>KYC</th>
                <th>Chit groups</th>
                <th>Total paid</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading || passbookLoading ? (
                <tr><td colSpan={7} className="empty">Loading members...</td></tr>
              ) : filteredMembers.length === 0 ? (
                <tr>
                  <td colSpan={7} className="empty">
                    {statusFilter === 'INACTIVE' ? 'No inactive members' : 'No records yet'}
                  </td>
                </tr>
              ) : (
                membersPg.paginatedItems.map((x) => {
                  const active = isMemberActive(x);
                  return (
                    <tr key={x.id}>
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <UserAvatar photoUrl={x.photo_url} name={x.full_name} gender={x.gender} size={34} />
                          <div>
                            <b>{x.full_name}</b>
                            {x.address && <div className="muted" style={{ fontSize: 11 }}>{x.address}</div>}
                          </div>
                        </div>
                      </td>
                      <td>{x.phone}</td>
                      <td>{x.kyc_number ? `${x.kyc_type || 'ID'}: ${x.kyc_number}` : '—'}</td>
                      <td><span className="pill">{x.total_groups || 0} chit(s)</span></td>
                      <td className="positive"><b>{money(x.total_paid)}</b></td>
                      <td>
                        <span
                          className="pill"
                          style={
                            active
                              ? { background: '#effaf5', color: '#16845b', borderColor: '#cfe9dc' }
                              : { background: '#f1f4f8', color: '#64748b', borderColor: '#e2e8f0' }
                          }
                        >
                          {active ? 'ACTIVE' : 'INACTIVE'}
                        </span>
                      </td>
                      <td>
                        <div className="actions">
                          <button type="button" className="secondary" onClick={() => openPassbook(x.id)}>
                            Passbook
                          </button>
                          <button type="button" className="secondary" onClick={() => openEditForm(x)}>
                            Edit
                          </button>
                          {active ? (
                            <button
                              type="button"
                              className="danger"
                              onClick={() => setStatusConfirm({ member: x, nextActive: false })}
                            >
                              Remove
                            </button>
                          ) : (
                            <button
                              type="button"
                              className="secondary"
                              onClick={() => setStatusConfirm({ member: x, nextActive: true })}
                            >
                              Activate
                            </button>
                          )}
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
          currentPage={membersPg.currentPage}
          totalItems={membersPg.totalItems}
          pageSize={membersPg.pageSize}
          onPageChange={membersPg.setCurrentPage}
          onPageSizeChange={membersPg.setPageSize}
        />
      </div>

      {/* Add / Edit Member Modal matching chit_manager_redesigned.html #modal .modal > .dialog */}
      {showForm && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowForm(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowForm(false)}>✕</button>
              <h2>{editingId ? 'Edit Member' : 'Add Member'}</h2>
            {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

            <form onSubmit={handleSaveMember}>
              <div className="formgrid">
                <div className="field full">
                  <PhotoPickerField
                    label="Member Photo"
                    compact
                    value={form.photo_url}
                    name={form.full_name}
                    gender={form.gender}
                    folder="chitsys/chitfund/members"
                    onChange={(url) => setForm((prev) => ({ ...prev, photo_url: url }))}
                    onGenderChange={(g) => setForm((prev) => ({ ...prev, gender: g }))}
                    onError={setError}
                    onUploadingChange={setPhotoUploading}
                  />
                </div>

                <div className="field">
                  <label>Full name *</label>
                  <input
                    required
                    value={form.full_name}
                    onChange={(e) => setForm({ ...form, full_name: e.target.value })}
                    placeholder="Enter member full name"
                  />
                </div>

                <div className="field">
                  <label>Primary phone *</label>
                  <input
                    required
                    value={form.phone}
                    onChange={(e) => setForm({ ...form, phone: e.target.value })}
                    placeholder="10-digit mobile number"
                  />
                </div>

                <div className="field">
                  <label>Alternate phone</label>
                  <input
                    value={form.alternate_phone}
                    onChange={(e) => setForm({ ...form, alternate_phone: e.target.value })}
                    placeholder="Optional"
                  />
                </div>

                <div className="field">
                  <label>KYC type</label>
                  <select
                    aria-label="KYC type"
                    value={form.kyc_type}
                    onChange={(e) => setForm({ ...form, kyc_type: e.target.value })}
                  >
                    <option value="Aadhaar">Aadhaar</option>
                    <option value="PAN">PAN Card</option>
                    <option value="Voter ID">Voter ID</option>
                    <option value="Driving License">Driving License</option>
                  </select>
                </div>

                <div className="field">
                  <label>KYC number</label>
                  <input
                    value={form.kyc_number}
                    onChange={(e) => setForm({ ...form, kyc_number: e.target.value })}
                    placeholder="Document number"
                  />
                </div>

                {!editingId && (
                  <div className="field">
                    <label>Enroll into chit group (optional)</label>
                    <select
                      aria-label="Enroll into chit group"
                      value={form.enroll_group_id}
                      onChange={(e) => setForm({ ...form, enroll_group_id: e.target.value })}
                    >
                      <option value="">Select chit group later</option>
                      {groups.map((g) => (
                        <option key={g.id} value={g.id}>{g.group_name}</option>
                      ))}
                    </select>
                  </div>
                )}

                <div className="field full">
                  <label>Address</label>
                  <textarea
                    rows={2}
                    value={form.address}
                    onChange={(e) => setForm({ ...form, address: e.target.value })}
                    placeholder="Residential or shop address"
                  />
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={saving || photoUploading}>
                  {saving ? 'Saving...' : editingId ? 'Save changes' : 'Add member'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowForm(false)}>
                  Cancel
                </button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(statusConfirm)}
        onClose={() => !statusUpdating && setStatusConfirm(null)}
        onConfirm={handleConfirmMemberStatus}
        isLoading={statusUpdating}
        variant={statusConfirm?.nextActive ? 'primary' : 'danger'}
        title={statusConfirm?.nextActive ? 'Activate Member' : 'Remove Member'}
        message={
          statusConfirm?.nextActive
            ? `Restore "${statusConfirm?.member?.full_name}" back to active members?`
            : `Mark "${statusConfirm?.member?.full_name}" as inactive? All past collections, auctions, and passbook records remain safely saved, and you can view or restore this member anytime from the status filter.`
        }
        confirmLabel={statusConfirm?.nextActive ? 'Activate' : 'Mark Inactive'}
        cancelLabel="Cancel"
      />
    </>
  );
}
