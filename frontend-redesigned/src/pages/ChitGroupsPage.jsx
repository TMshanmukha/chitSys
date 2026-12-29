import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

function generateNextGroupCode(frequency = 'DAILY', chitType = 'AUCTION_CHIT', existingGroups = []) {
  const freqPrefix = frequency === 'MONTHLY' ? 'MTH' : 'DLY';
  const typePrefix = chitType === 'DOUBLE_CHIT' ? 'DBL' : chitType === 'AUCTION_CHIT' ? 'AUC' : 'DLY';
  const base = `${freqPrefix}-${typePrefix}`;
  let maxNum = 100;
  for (const g of existingGroups || []) {
    const m = String(g.group_code || '').match(/(\d+)$/);
    if (m) maxNum = Math.max(maxNum, parseInt(m[1], 10));
  }
  return `${base}-${maxNum + 1}`;
}

export default function ChitGroupsPage() {
  const [groups, setGroups] = useState([]);
  const [members, setMembers] = useState([]);
  const [agents, setAgents] = useState([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Form modal state
  const [showForm, setShowForm] = useState(false);
  const [isEditMode, setIsEditMode] = useState(false);
  const [editingGroupId, setEditingGroupId] = useState(null);
  const [saving, setSaving] = useState(false);
  const [selectedMemberIds, setSelectedMemberIds] = useState([]);
  const [memberSearch, setMemberSearch] = useState('');

  // Quick-add member inline state
  const [quickName, setQuickName] = useState('');
  const [quickPhone, setQuickPhone] = useState('');
  const [quickAddress, setQuickAddress] = useState('');
  const [quickSaving, setQuickSaving] = useState(false);

  // Chit Details view state
  const [detailGroup, setDetailGroup] = useState(null);
  const [detailLoading, setDetailLoading] = useState(false);

  // Confirm dialogs
  const [confirmToggle, setConfirmToggle] = useState(null);
  const [confirmComplete, setConfirmComplete] = useState(null);

  const [form, setForm] = useState({
    group_code: 'DLY-DBL-101',
    group_name: '',
    chit_type: 'DOUBLE_CHIT',
    route_category: 'DAILY_ROUTE',
    frequency: 'DAILY',
    location_name: '',
    installment_amount: '500',
    total_pool_amount: '10000',
    duration_periods: '50',
    total_members_limit: '20',
    foreman_commission_percent: '5.0',
    max_bid_percent: '35.0',
    start_date: getServerYMD(),
    assigned_agent_id: '',
  });

  const loadData = async () => {
    try {
      const [gRes, mRes, uRes] = await Promise.all([
        api.get('/admin/groups'),
        api.get('/admin/members'),
        api.get('/admin/users'),
      ]);
      if (gRes.data?.success) setGroups(gRes.data.data || []);
      if (mRes.data?.success) setMembers(mRes.data.data || []);
      if (uRes.data?.success) {
        setAgents((uRes.data.data || []).filter((u) => u.role === 'COLLECTION_AGENT' && u.is_active));
      }
    } catch (err) {
      console.error('Failed to load chit groups:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['groups', 'members', 'agents', 'collections', 'auctions'], () => {
    loadData();
  });

  const openCreateForm = () => {
    setIsEditMode(false);
    setEditingGroupId(null);
    setSelectedMemberIds([]);
    setMemberSearch('');
    setError('');
    setForm({
      group_code: generateNextGroupCode('DAILY', 'DOUBLE_CHIT', groups),
      group_name: '',
      chit_type: 'DOUBLE_CHIT',
      route_category: 'DAILY_ROUTE',
      frequency: 'DAILY',
      location_name: '',
      installment_amount: '500',
      total_pool_amount: '10000',
      duration_periods: '50',
      total_members_limit: '20',
      foreman_commission_percent: '5.0',
      max_bid_percent: '35.0',
      start_date: getServerYMD(),
      assigned_agent_id: '',
    });
    setShowForm(true);
  };

  const openEditForm = async (g) => {
    setError('');
    setIsEditMode(true);
    setEditingGroupId(g.id);
    setMemberSearch('');
    try {
      const res = await api.get(`/admin/groups/${g.id}`);
      const detail = res.data?.data;
      const existingMembers = (detail?.members || []).map((m) => Number(m.member_id || m.id));
      setSelectedMemberIds(existingMembers);
      const firstAgentId = String(g.assigned_agent_ids || '').split(',')[0]?.trim() || '';
      setForm({
        group_code: g.group_code || '',
        group_name: g.group_name || '',
        chit_type: g.chit_type || 'AUCTION_CHIT',
        route_category: g.route_category || (g.frequency === 'MONTHLY' ? 'MONTHLY_ROUTE' : 'DAILY_ROUTE'),
        frequency: g.frequency || 'DAILY',
        location_name: g.location_name || '',
        installment_amount: String(g.installment_amount || ''),
        total_pool_amount: String(g.total_pool_amount || ''),
        duration_periods: String(g.duration_periods || ''),
        total_members_limit: String(g.total_members_limit || 20),
        foreman_commission_percent: String(g.foreman_commission_percent ?? 5),
        max_bid_percent: String(g.max_bid_percent ?? 35),
        start_date: g.start_date ? String(g.start_date).slice(0, 10) : getServerYMD(),
        assigned_agent_id: firstAgentId,
      });
      setShowForm(true);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Could not load chit details.'));
    }
  };

  const openChitDetails = async (groupId) => {
    setDetailLoading(true);
    setError('');
    try {
      const res = await api.get(`/admin/groups/${groupId}`);
      if (res.data?.success) {
        setDetailGroup(res.data.data);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load chit details.'));
    } finally {
      setDetailLoading(false);
    }
  };

  const handleQuickAddMember = async () => {
    if (!quickName.trim() || quickPhone.trim().length < 10) {
      setError('Enter member full name and a valid 10-digit phone number.');
      return;
    }
    setQuickSaving(true);
    setError('');
    try {
      const res = await api.post('/admin/members', {
        full_name: quickName.trim(),
        phone: quickPhone.trim(),
        address: quickAddress.trim() || null,
      });
      if (res.data?.success) {
        const newId = Number(res.data.memberId);
        setQuickName('');
        setQuickPhone('');
        setQuickAddress('');
        await loadData();
        if (newId) {
          setSelectedMemberIds((prev) => (prev.includes(newId) ? prev : [...prev, newId]));
        }
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Could not add member.'));
    } finally {
      setQuickSaving(false);
    }
  };

  const handleSaveGroup = async (e) => {
    e.preventDefault();
    setError('');
    setSaving(true);
    try {
      const payload = {
        group_code: form.group_code.trim(),
        group_name: form.group_name.trim(),
        chit_type: form.chit_type,
        route_category: form.frequency === 'MONTHLY' ? 'MONTHLY_ROUTE' : 'DAILY_ROUTE',
        frequency: form.frequency,
        location_name: form.location_name.trim() || 'Main Route',
        installment_amount: Number(form.installment_amount),
        total_pool_amount: Number(form.total_pool_amount),
        duration_periods: parseInt(form.duration_periods, 10),
        total_members_limit: parseInt(form.total_members_limit, 10) || 20,
        foreman_commission_percent: Number(form.foreman_commission_percent || 5),
        max_bid_percent: Number(form.max_bid_percent || 35),
        start_date: form.start_date,
        assigned_agent_id: form.assigned_agent_id ? Number(form.assigned_agent_id) : null,
        member_ids: selectedMemberIds.map(Number),
      };

      if (isEditMode && editingGroupId) {
        await api.put(`/admin/groups/${editingGroupId}`, payload);
        setSuccess('Chit group updated successfully.');
      } else {
        await api.post('/admin/groups', payload);
        setSuccess('Chit group created successfully.');
      }
      setShowForm(false);
      await loadData();
      if (detailGroup && editingGroupId === detailGroup.group?.id) {
        openChitDetails(editingGroupId);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save chit group.'));
    } finally {
      setSaving(false);
    }
  };

  const handleToggleStatus = async (group) => {
    const nextStatus = group.status === 'ACTIVE' ? 'PAUSED' : 'ACTIVE';
    try {
      await api.put(`/admin/groups/${group.id}/status`, { status: nextStatus });
      setConfirmToggle(null);
      setSuccess(`Chit group marked ${nextStatus}.`);
      loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update status.'));
      setConfirmToggle(null);
    }
  };

  const handleCompleteGroup = async (group) => {
    try {
      await api.post(`/admin/groups/${group.id}/complete`);
      setConfirmComplete(null);
      setSuccess(`Chit group "${group.group_name}" marked Completed.`);
      loadData();
      if (detailGroup?.group?.id === group.id) {
        openChitDetails(group.id);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to complete chit group.'));
      setConfirmComplete(null);
    }
  };

  const filteredGroups = useMemo(() => {
    const q = search.trim().toLowerCase();
    return groups.filter((g) => {
      if (statusFilter !== 'ALL' && String(g.status || '').toUpperCase() !== statusFilter) return false;
      if (!q) return true;
      return (
        String(g.group_name || '').toLowerCase().includes(q) ||
        String(g.group_code || '').toLowerCase().includes(q) ||
        String(g.location_name || '').toLowerCase().includes(q) ||
        String(g.assigned_agents || '').toLowerCase().includes(q)
      );
    });
  }, [groups, search, statusFilter]);

  const filteredPickerMembers = useMemo(() => {
    const q = memberSearch.trim().toLowerCase();
    if (!q) return members;
    return members.filter(
      (m) =>
        String(m.full_name || '').toLowerCase().includes(q) ||
        String(m.phone || '').toLowerCase().includes(q)
    );
  }, [members, memberSearch]);

  // Chit Details view (matching reference openChitDetails)
  if (detailGroup) {
    const g = detailGroup.group || {};
    const enrolled = detailGroup.members || [];
    const recentAuctions = detailGroup.auctions || [];
    const totalCollected = Number(detailGroup.totalCollected || 0);
    const totalAuctionPayouts = recentAuctions.reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);

    return (
      <>
        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>{g.group_name}</h3>
              <div className="muted">
                {g.group_code} · {g.frequency} · {g.location_name || 'Main Route'} · Status: {g.status}
              </div>
            </div>
            <div className="actions no-print">
              <button type="button" className="secondary" onClick={() => setDetailGroup(null)}>
                ← Back to chit groups
              </button>
              <button type="button" className="secondary" onClick={() => openEditForm(g)}>
                Edit chit
              </button>
              {g.status === 'ACTIVE' && (
                <button type="button" className="secondary" onClick={() => setConfirmComplete(g)}>
                  Complete chit
                </button>
              )}
              <button type="button" className="secondary" onClick={() => window.print()}>
                Print summary
              </button>
            </div>
          </div>

          <div className="cards">
            <div className="card">
              <small>Total Chit Value</small>
              <div className="metric">{money(g.total_pool_amount)}</div>
            </div>
            <div className="card">
              <small>Instalment Amount</small>
              <div className="metric">{money(g.installment_amount)}</div>
            </div>
            <div className="card">
              <small>Total Collections</small>
              <div className="metric positive">{money(totalCollected)}</div>
            </div>
            <div className="card">
              <small>Auction Net Payouts</small>
              <div className="metric">{money(totalAuctionPayouts)}</div>
            </div>
          </div>

          <h3>Enrolled members ({enrolled.length})</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Ticket #</th>
                  <th>Member</th>
                  <th>Phone</th>
                  <th>Total Paid</th>
                  <th>Prize Status</th>
                </tr>
              </thead>
              <tbody>
                {enrolled.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="empty">No members enrolled yet</td>
                  </tr>
                ) : (
                  enrolled.map((m) => (
                    <tr key={m.member_id || m.id}>
                      <td><span className="pill">#{String(m.ticket_number || '').padStart(2, '0')}</span></td>
                      <td><b>{m.full_name}</b></td>
                      <td>{m.phone || '—'}</td>
                      <td className="positive"><b>{money(m.total_paid)}</b></td>
                      <td>
                        <span className="pill">{m.has_won_auction ? 'Prized' : 'Eligible'}</span>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <h3>Auctions &amp; Draws ({recentAuctions.length})</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Period / Draw</th>
                  <th>Winner</th>
                  <th>Bid Discount</th>
                  <th>Commission</th>
                  <th>Net Payout</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {recentAuctions.length === 0 ? (
                  <tr>
                    <td colSpan={7} className="empty">No auctions recorded yet</td>
                  </tr>
                ) : (
                  recentAuctions.map((a) => (
                    <tr key={a.id}>
                      <td>{formatDate(a.auction_date)}</td>
                      <td>Period {a.period_number} · Draw #{a.draw_number || 1}</td>
                      <td><b>{a.winner_name || '—'}</b></td>
                      <td>{money(a.bid_discount)}</td>
                      <td>{money(a.foreman_commission)}</td>
                      <td><b>{money(a.net_payable_amount)}</b></td>
                      <td><span className="pill">{a.payout_status || 'PENDING'}</span></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <ConfirmModal
          isOpen={Boolean(confirmComplete)}
          onClose={() => setConfirmComplete(null)}
          onConfirm={() => handleCompleteGroup(confirmComplete)}
          title="Complete Chit Group"
          message={`Mark "${confirmComplete?.group_name}" as COMPLETED?`}
          confirmLabel="Complete Chit"
        />
      </>
    );
  }

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>All chit groups ({filteredGroups.length})</h3>
            <div className="muted">Daily and monthly chit schemes</div>
          </div>
          <button type="button" onClick={openCreateForm}>
            + Create chit
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search chit name, code, route..."
          />
          <select value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="ACTIVE">Active</option>
            <option value="PAUSED">Paused</option>
            <option value="COMPLETED">Completed</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Chit name</th>
                <th>Total value</th>
                <th>Instalment</th>
                <th>Frequency</th>
                <th>Duration</th>
                <th>Members</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading || detailLoading ? (
                <tr>
                  <td colSpan={8} className="empty">Loading chit groups...</td>
                </tr>
              ) : filteredGroups.length === 0 ? (
                <tr>
                  <td colSpan={8} className="empty">No records yet</td>
                </tr>
              ) : (
                filteredGroups.map((x) => (
                  <tr key={x.id}>
                    <td>
                      <b>{x.group_name}</b>
                      <div className="muted" style={{ fontSize: 11 }}>{x.group_code} · {x.location_name || 'Main Route'}</div>
                    </td>
                    <td>{money(x.total_pool_amount)}</td>
                    <td>{money(x.installment_amount)}</td>
                    <td>{x.frequency}</td>
                    <td>{x.duration_periods} periods</td>
                    <td>{x.enrolled_members || 0} / {x.total_members_limit || 20}</td>
                    <td><span className="pill">{x.status || 'ACTIVE'}</span></td>
                    <td>
                      <div className="actions">
                        <button type="button" className="secondary" onClick={() => openChitDetails(x.id)}>
                          ◉ View
                        </button>
                        <button type="button" className="secondary" onClick={() => openEditForm(x)}>
                          Edit
                        </button>
                        {x.status !== 'COMPLETED' && (
                          <button type="button" className="danger" onClick={() => setConfirmToggle(x)}>
                            {x.status === 'ACTIVE' ? 'Pause' : 'Activate'}
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Add / Edit Chit Modal matching chit_manager_redesigned.html .modal > .dialog */}
      {showForm && (
        <div className="modal">
          <div className="dialog">
            <button type="button" className="close" onClick={() => setShowForm(false)}>✕ Close</button>
            <h2>{isEditMode ? 'Edit chit group' : 'Create chit group'}</h2>
            {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

            <form onSubmit={handleSaveGroup}>
              <div className="formgrid">
                <div className="field">
                  <label>Chit name *</label>
                  <input
                    required
                    value={form.group_name}
                    onChange={(e) => setForm({ ...form, group_name: e.target.value })}
                    placeholder="e.g. Market Daily Pool"
                  />
                </div>

                <div className="field">
                  <label>Scheme code *</label>
                  <input
                    required
                    value={form.group_code}
                    onChange={(e) => setForm({ ...form, group_code: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Frequency *</label>
                  <select
                    value={form.frequency}
                    onChange={(e) => {
                      const freq = e.target.value;
                      const ctype = freq === 'DAILY' ? 'DOUBLE_CHIT' : 'AUCTION_CHIT';
                      setForm({
                        ...form,
                        frequency: freq,
                        chit_type: ctype,
                        route_category: freq === 'MONTHLY' ? 'MONTHLY_ROUTE' : 'DAILY_ROUTE',
                        group_code: isEditMode ? form.group_code : generateNextGroupCode(freq, ctype, groups),
                      });
                    }}
                  >
                    <option value="DAILY">Daily</option>
                    <option value="MONTHLY">Monthly</option>
                  </select>
                </div>

                <div className="field">
                  <label>Scheme mechanism *</label>
                  <select
                    value={form.chit_type}
                    onChange={(e) => setForm({ ...form, chit_type: e.target.value })}
                  >
                    <option value="DOUBLE_CHIT">Double Chit (Dual Draw)</option>
                    <option value="AUCTION_CHIT">Auction Chit</option>
                    <option value="DAILY_CHIT">Daily Chit</option>
                  </select>
                </div>

                <div className="field">
                  <label>Total chit value (₹) *</label>
                  <input
                    type="number"
                    required
                    min="1"
                    value={form.total_pool_amount}
                    onChange={(e) => setForm({ ...form, total_pool_amount: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Instalment amount (₹) *</label>
                  <input
                    type="number"
                    required
                    min="1"
                    value={form.installment_amount}
                    onChange={(e) => setForm({ ...form, installment_amount: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Duration (periods) *</label>
                  <input
                    type="number"
                    required
                    min="1"
                    value={form.duration_periods}
                    onChange={(e) => setForm({ ...form, duration_periods: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Member capacity *</label>
                  <input
                    type="number"
                    required
                    min="1"
                    value={form.total_members_limit}
                    onChange={(e) => setForm({ ...form, total_members_limit: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Route location *</label>
                  <input
                    required
                    value={form.location_name}
                    onChange={(e) => setForm({ ...form, location_name: e.target.value })}
                    placeholder="e.g. Main Bazar"
                  />
                </div>

                <div className="field">
                  <label>Start date *</label>
                  <input
                    type="date"
                    required
                    value={form.start_date}
                    onChange={(e) => setForm({ ...form, start_date: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Commission %</label>
                  <input
                    type="number"
                    step="0.1"
                    min="0"
                    max="100"
                    value={form.foreman_commission_percent}
                    onChange={(e) => setForm({ ...form, foreman_commission_percent: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Assigned agent (optional)</label>
                  <select
                    value={form.assigned_agent_id}
                    onChange={(e) => setForm({ ...form, assigned_agent_id: e.target.value })}
                  >
                    <option value="">Open Pool (All Agents)</option>
                    {agents.map((a) => (
                      <option key={a.id} value={a.id}>{a.full_name}</option>
                    ))}
                  </select>
                </div>

                {/* Member Picker & Quick Add matching chit_manager_redesigned.html */}
                <div className="member-picker">
                  <div className="member-picker-top">
                    <input
                      type="search"
                      value={memberSearch}
                      onChange={(e) => setMemberSearch(e.target.value)}
                      placeholder="Search existing members to select..."
                    />
                    <span className="pill">{selectedMemberIds.length} selected</span>
                  </div>

                  <div className="member-picker-list">
                    {filteredPickerMembers.map((m) => {
                      const mid = Number(m.id);
                      const checked = selectedMemberIds.includes(mid);
                      return (
                        <label key={mid} className="member-option">
                          <input
                            type="checkbox"
                            checked={checked}
                            onChange={() => {
                              setSelectedMemberIds((prev) =>
                                prev.includes(mid) ? prev.filter((id) => id !== mid) : [...prev, mid]
                              );
                            }}
                          />
                          <span>
                            <b>{m.full_name}</b>
                            <small>{m.phone}</small>
                          </span>
                          {checked && <em>SELECTED</em>}
                        </label>
                      );
                    })}
                  </div>

                  <div className="quick-member">
                    <div>
                      <b>Quick add new member</b>
                      <small>Register a new member directly into this chit</small>
                    </div>
                    <div className="quick-member-fields">
                      <input
                        placeholder="Member full name"
                        value={quickName}
                        onChange={(e) => setQuickName(e.target.value)}
                      />
                      <input
                        placeholder="10-digit phone"
                        value={quickPhone}
                        onChange={(e) => setQuickPhone(e.target.value)}
                      />
                      <input
                        placeholder="Address (optional)"
                        value={quickAddress}
                        onChange={(e) => setQuickAddress(e.target.value)}
                      />
                      <button type="button" className="secondary" disabled={quickSaving} onClick={handleQuickAddMember}>
                        {quickSaving ? 'Adding...' : '+ Add & select member'}
                      </button>
                    </div>
                  </div>
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={saving}>
                  {saving ? 'Saving...' : isEditMode ? 'Save changes' : 'Create chit'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowForm(false)}>
                  Cancel
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(confirmToggle)}
        onClose={() => setConfirmToggle(null)}
        onConfirm={() => handleToggleStatus(confirmToggle)}
        title="Change Chit Status"
        message={`Change status of "${confirmToggle?.group_name}" to ${confirmToggle?.status === 'ACTIVE' ? 'PAUSED' : 'ACTIVE'}?`}
        confirmLabel="Confirm"
      />
    </>
  );
}
