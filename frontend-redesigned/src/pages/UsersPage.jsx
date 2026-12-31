import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, formatDateTime } from '../utils/dateUtils';
import ConfirmModal from '../components/ConfirmModal';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import PhotoPickerField from '../components/PhotoPickerField';
import UserAvatar from '../components/UserAvatar';
import TrendChart from '../components/TrendChart';
import Pagination, { usePagination } from '../components/Pagination';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function UsersPage() {
  const [users, setUsers] = useState([]);
  const [allCollections, setAllCollections] = useState([]);
  const [loading, setLoading] = useState(true);
  const [filterMode, setFilterMode] = useState('ACTIVE');
  const [searchQuery, setSearchQuery] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Create / Edit modal state
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [showEditModal, setShowEditModal] = useState(false);
  const [selectedUser, setSelectedUser] = useState(null);
  const [userToToggleStatus, setUserToToggleStatus] = useState(null);
  const [submitting, setSubmitting] = useState(false);

  // Agent Profile View state
  const [profileAgent, setProfileAgent] = useState(null);
  const [profileData, setProfileData] = useState({ cols: [], leaves: [], closes: [] });
  const [profileLoading, setProfileLoading] = useState(false);
  const [profileLeaveSearch, setProfileLeaveSearch] = useState('');
  const [profileColSearch, setProfileColSearch] = useState('');
  const [profileCloseSearch, setProfileCloseSearch] = useState('');

  const [createForm, setCreateForm] = useState({
    full_name: '',
    username: '',
    phone: '',
    password: '',
    role: 'COLLECTION_AGENT',
    photo_url: '',
    gender: '',
  });
  const [createPhotoUploading, setCreatePhotoUploading] = useState(false);

  const [editForm, setEditForm] = useState({
    full_name: '',
    username: '',
    phone: '',
    password: '',
    is_active: 1,
    photo_url: '',
    gender: '',
  });
  const [editPhotoUploading, setEditPhotoUploading] = useState(false);

  const loadData = async () => {
    try {
      const [usersRes, colsRes] = await Promise.all([
        api.get('/admin/users'),
        api.get('/admin/collections'),
      ]);
      if (usersRes.data?.success) setUsers(usersRes.data.data || []);
      if (colsRes.data?.success) setAllCollections(colsRes.data.data || []);
    } catch (err) {
      console.error('Failed to load users:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  useRealtimeSync(['agents', 'users', 'groups', 'collections'], () => {
    loadData();
  });

  const openAgentProfile = async (agent) => {
    setProfileAgent(agent);
    setProfileLoading(true);
    try {
      const [cRes, lRes, dRes] = await Promise.all([
        api.get('/admin/collections', { params: { agentId: agent.id } }),
        api.get('/admin/leaves'),
        api.get('/admin/day-submissions'),
      ]);
      const colsRaw = cRes.data?.data;
      const leavesRaw = lRes.data?.leaves;
      const closesRaw = dRes.data?.data?.submissions ?? dRes.data?.submissions ?? dRes.data?.data;
      const cols = Array.isArray(colsRaw) ? colsRaw : [];
      const leaves = (Array.isArray(leavesRaw) ? leavesRaw : []).filter((l) => Number(l.agent_id) === Number(agent.id));
      const closes = (Array.isArray(closesRaw) ? closesRaw : []).filter((d) => Number(d.agent_id) === Number(agent.id));
      setProfileData({ cols, leaves, closes });
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load agent profile.'));
    } finally {
      setProfileLoading(false);
    }
  };

  const handleOpenEdit = (u) => {
    setSelectedUser(u);
    setEditForm({
      full_name: u.full_name || '',
      username: u.username || '',
      phone: u.phone || '',
      password: '',
      is_active: u.is_active ? 1 : 0,
      photo_url: u.photo_url || '',
      gender: u.gender || '',
    });
    setError('');
    setShowEditModal(true);
  };

  const handleCreateSubmit = async (e) => {
    e.preventDefault();
    if (createPhotoUploading) return;
    setError('');
    setSuccess('');
    setSubmitting(true);
    try {
      const res = await api.post('/admin/users', createForm);
      setSuccess(res.data?.message || 'Agent account created successfully.');
      setShowCreateModal(false);
      setCreateForm({
        full_name: '',
        username: '',
        phone: '',
        password: '',
        role: 'COLLECTION_AGENT',
        photo_url: '',
        gender: '',
      });
      loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to create account.'));
    } finally {
      setSubmitting(false);
    }
  };

  const handleEditSubmit = async (e) => {
    e.preventDefault();
    if (editPhotoUploading) return;
    setError('');
    setSuccess('');
    setSubmitting(true);
    try {
      const payload = {
        full_name: editForm.full_name,
        username: editForm.username,
        phone: editForm.phone,
        is_active: Boolean(editForm.is_active),
        photo_url: editForm.photo_url,
        gender: editForm.gender,
      };
      if (editForm.password && editForm.password.trim().length >= 4) {
        payload.password = editForm.password.trim();
      }
      const res = await api.put(`/admin/users/${selectedUser.id}`, payload);
      setSuccess(res.data?.message || 'Account updated successfully.');
      setShowEditModal(false);
      loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update account.'));
    } finally {
      setSubmitting(false);
    }
  };

  const executeToggleStatus = async () => {
    if (!userToToggleStatus) return;
    setSubmitting(true);
    try {
      await api.put(`/admin/users/${userToToggleStatus.id}/status`, { is_active: !userToToggleStatus.is_active });
      setSuccess(`Account status updated for ${userToToggleStatus.full_name}.`);
      setUserToToggleStatus(null);
      await loadData();
    } catch (err) {
      setUserToToggleStatus(null);
      setError(getFriendlyErrorMessage(err, 'Failed to update account status.'));
    } finally {
      setSubmitting(false);
    }
  };

  const agentStatsMap = useMemo(() => {
    const map = {};
    allCollections.forEach((c) => {
      const aid = c.agent_id;
      if (!aid) return;
      if (!map[aid]) map[aid] = { memberIds: new Set(), total: 0 };
      if (c.member_id) map[aid].memberIds.add(c.member_id);
      map[aid].total += Number(c.amount || 0);
    });
    return map;
  }, [allCollections]);

  const activeCount = useMemo(() => users.filter((u) => Boolean(u.is_active)).length, [users]);
  const inactiveCount = users.length - activeCount;

  const filteredUsers = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return users.filter((u) => {
      const active = Boolean(u.is_active);
      if (filterMode === 'ACTIVE' && !active) return false;
      if (filterMode === 'INACTIVE' && active) return false;
      if (filterMode === 'COLLECTION_AGENT' && (!active || u.role !== 'COLLECTION_AGENT')) return false;
      if (filterMode === 'ADMIN' && (!active || (u.role !== 'ADMIN' && u.role !== 'SUPER_ADMIN'))) return false;
      if (!q) return true;
      return (
        String(u.full_name || '').toLowerCase().includes(q) ||
        String(u.username || '').toLowerCase().includes(q) ||
        String(u.phone || '').toLowerCase().includes(q)
      );
    });
  }, [users, filterMode, searchQuery]);

  const totalAgentsCount = users.filter((u) => u?.role === 'COLLECTION_AGENT' && Boolean(u?.is_active)).length;
  const adminCount = users.filter((u) => (u?.role === 'ADMIN' || u?.role === 'SUPER_ADMIN') && Boolean(u?.is_active)).length;

  const filteredProfileLeaves = useMemo(() => {
    const q = profileLeaveSearch.trim().toLowerCase();
    const list = profileData.leaves || [];
    if (!q) return list;
    return list.filter(
      (l) =>
        String(l.reason || '').toLowerCase().includes(q) ||
        String(l.status || '').toLowerCase().includes(q) ||
        String(formatDate(l.leave_date) || '').toLowerCase().includes(q)
    );
  }, [profileData.leaves, profileLeaveSearch]);

  const filteredProfileCols = useMemo(() => {
    const q = profileColSearch.trim().toLowerCase();
    const list = profileData.cols || [];
    if (!q) return list;
    return list.filter(
      (c) =>
        String(c.member_name || '').toLowerCase().includes(q) ||
        String(c.group_name || '').toLowerCase().includes(q) ||
        String(c.payment_reference || c.receipt_number || c.notes || '').toLowerCase().includes(q) ||
        String(formatDate(c.collection_date || c.created_at) || '').toLowerCase().includes(q)
    );
  }, [profileData.cols, profileColSearch]);

  const filteredProfileCloses = useMemo(() => {
    const q = profileCloseSearch.trim().toLowerCase();
    const list = profileData.closes || [];
    if (!q) return list;
    return list.filter(
      (d) =>
        String(d.status || '').toLowerCase().includes(q) ||
        String(d.admin_notes || '').toLowerCase().includes(q) ||
        String(formatDate(d.work_date) || '').toLowerCase().includes(q)
    );
  }, [profileData.closes, profileCloseSearch]);

  const usersPg = usePagination(filteredUsers, 10, `${filterMode}|${searchQuery}`);
  const profileColsPg = usePagination(filteredProfileCols, 10, profileColSearch);
  const profileLeavesPg = usePagination(filteredProfileLeaves, 8, profileLeaveSearch);
  const profileClosesPg = usePagination(filteredProfileCloses, 8, profileCloseSearch);

  // Agent Profile view matching viewAgentProfile() in chit_manager_redesigned.html
  if (profileAgent) {
    const { cols, leaves, closes } = profileData;
    const sum = cols.reduce((s, x) => s + Number(x.amount || 0), 0);
    const approved = closes
      .filter((x) => x.status === 'APPROVED')
      .reduce((s, x) => s + Number(x.total_collected || (Number(x.cash_collected || 0) + Number(x.upi_collected || 0))), 0);
    const cashWithAgent = Math.max(0, sum - approved);
    const progress = sum > 0 ? Math.min(100, Math.round((approved / sum) * 100)) : 0;
    const todayYmd = new Date().toISOString().slice(0, 10);
    const todayTotal = cols
      .filter((x) => String(x.collection_date || x.created_at || '').slice(0, 10) === todayYmd)
      .reduce((s, x) => s + Number(x.amount || 0), 0);

    const dailyKeys = [...new Set([
      ...cols.map((x) => String(x.collection_date || x.created_at || '').slice(0, 10)),
      ...closes.filter((x) => x.status === 'APPROVED').map((x) => String(x.work_date || '').slice(0, 10)),
    ])].filter(Boolean).sort();
    const dailyCollected = dailyKeys.map((d) =>
      cols.filter((x) => String(x.collection_date || x.created_at || '').slice(0, 10) === d).reduce((v, x) => v + Number(x.amount || 0), 0)
    );
    const dailyOutstanding = [];
    let outstandingRun = 0;
    dailyKeys.forEach((d, idx) => {
      outstandingRun += dailyCollected[idx] || 0;
      outstandingRun -= closes
        .filter((x) => x.status === 'APPROVED' && String(x.work_date || '').slice(0, 10) === d)
        .reduce((v, x) => v + Number(x.total_collected || (Number(x.cash_collected || 0) + Number(x.upi_collected || 0))), 0);
      dailyOutstanding.push(Math.max(0, outstandingRun));
    });

    return (
      <>
        <div className="panel">
          <div className="panelhead">
            <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
              <UserAvatar photoUrl={profileAgent.photo_url} name={profileAgent.full_name} gender={profileAgent.gender} size={42} />
              <div>
                <h3>{profileAgent.full_name}</h3>
                <div className="muted">@{profileAgent.username} · {profileAgent.phone || 'No phone'}</div>
              </div>
            </div>
            <button type="button" className="secondary" onClick={() => setProfileAgent(null)}>
              ← Back to agents
            </button>
          </div>

          <div className="cards">
            <div className="card cash-card">
              <span className="card-scope today">Pending</span>
              <small>💵 Cash with agent (not yet approved)</small>
              <div className="metric">{profileLoading ? '...' : money(cashWithAgent)}</div>
              <div className="muted">Collected minus approved handovers</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Total collections</small>
              <div className="metric">{profileLoading ? '...' : money(sum)}</div>
            </div>
            <div className="card">
              <span className="card-scope today">Today</span>
              <small>Today&apos;s collections</small>
              <div className="metric">{profileLoading ? '...' : money(todayTotal)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Approved handovers</small>
              <div className="metric positive">{profileLoading ? '...' : money(approved)}</div>
            </div>
          </div>

          <TrendChart
            title="Agent collection & cash trend"
            labels={dailyKeys.map((d) => d.slice(5))}
            valueMode="sum"
            badgeText="Daily Collections"
            series={[
              { name: 'Daily collections', values: dailyCollected, color: '#2463c7' },
              { name: 'Cash not yet handed over', values: dailyOutstanding, color: '#64748b' },
            ]}
          />

          <div className="work-progress">
            <div className="progress-head">
              <b>Work progress · Cash handover</b>
              <strong>{progress}%</strong>
            </div>
            <div className="progress-track">
              <div className="progress-fill" style={{ '--progress': `${progress}%` }} />
            </div>
            <div className="progress-foot">
              <span>{money(approved)} approved</span>
              <span>{money(cashWithAgent)} awaiting handover / approval</span>
            </div>
          </div>

          <div className="cards">
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Collection entries</small>
              <div className="metric">{cols.length}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Leave requests</small>
              <div className="metric">{leaves.length}</div>
            </div>
            <div className="card">
              <span className="card-scope">Open</span>
              <small>Pending / mismatch handovers</small>
              <div className="metric">{closes.filter((x) => x.status !== 'APPROVED').length}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Approved handover days</small>
              <div className="metric">{closes.filter((x) => x.status === 'APPROVED').length}</div>
            </div>
          </div>
          <div className="muted">
            Cash with agent includes all recorded collections not yet covered by an admin-approved day close. A mismatch remains outstanding until approval.
          </div>
        </div>

        <div className="panel">
          <div className="panelhead">
            <h3>Leave history ({filteredProfileLeaves.length})</h3>
            <div className="cm-panel-search">
              <input
                type="search"
                value={profileLeaveSearch}
                onChange={(e) => setProfileLeaveSearch(e.target.value)}
                placeholder="Search date, reason, status..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Reason</th>
                  <th>Status</th>
                  <th>Admin note</th>
                </tr>
              </thead>
              <tbody>
                {filteredProfileLeaves.length === 0 ? (
                  <tr><td colSpan={4} className="empty">{leaves.length === 0 ? 'No leave requests' : 'No matching leave requests'}</td></tr>
                ) : (
                  profileLeavesPg.paginatedItems.map((l) => (
                    <tr key={l.id}>
                      <td>{formatDate(l.leave_date)}</td>
                      <td>{l.reason || '—'}</td>
                      <td><span className="pill">{l.status}</span></td>
                      <td>{l.admin_notes || l.admin_note || '—'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={profileLeavesPg.currentPage}
            totalItems={profileLeavesPg.totalItems}
            pageSize={profileLeavesPg.pageSize}
            onPageChange={profileLeavesPg.setCurrentPage}
          />
        </div>

        <div className="panel">
          <div className="panelhead">
            <h3>Collections by chit ({filteredProfileCols.length})</h3>
            <div className="cm-panel-search">
              <input
                type="search"
                value={profileColSearch}
                onChange={(e) => setProfileColSearch(e.target.value)}
                placeholder="Search member, chit, ref..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Chit group</th>
                  <th>Member</th>
                  <th className="right">Amount</th>
                  <th>Collected by</th>
                  <th>Reference</th>
                </tr>
              </thead>
              <tbody>
                {filteredProfileCols.length === 0 ? (
                  <tr><td colSpan={6} className="empty">{cols.length === 0 ? 'No collections recorded' : 'No matching collections'}</td></tr>
                ) : (
                  profileColsPg.paginatedItems.map((c) => (
                    <tr key={c.id}>
                      <td>{formatDate(c.collection_date || c.created_at)}</td>
                      <td>{c.group_name}</td>
                      <td><b>{c.member_name}</b></td>
                      <td className="right positive"><b>{money(c.amount)}</b></td>
                      <td>{c.agent_name || profileAgent.full_name}</td>
                      <td>{c.payment_reference || c.receipt_number || c.notes || '—'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={profileColsPg.currentPage}
            totalItems={profileColsPg.totalItems}
            pageSize={profileColsPg.pageSize}
            onPageChange={profileColsPg.setCurrentPage}
            onPageSizeChange={profileColsPg.setPageSize}
          />
        </div>

        <div className="panel">
          <div className="panelhead">
            <h3>Day close submissions ({filteredProfileCloses.length})</h3>
            <div className="cm-panel-search">
              <input
                type="search"
                value={profileCloseSearch}
                onChange={(e) => setProfileCloseSearch(e.target.value)}
                placeholder="Search date, status, note..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Collection entries</th>
                  <th>Calculated amount</th>
                  <th>Status</th>
                  <th>Admin note</th>
                </tr>
              </thead>
              <tbody>
                {filteredProfileCloses.length === 0 ? (
                  <tr><td colSpan={5} className="empty">{closes.length === 0 ? 'No day close submissions' : 'No matching submissions'}</td></tr>
                ) : (
                  profileClosesPg.paginatedItems.map((d) => (
                    <tr key={d.id}>
                      <td>{formatDate(d.work_date)}</td>
                      <td>{d.total_receipts || 0}</td>
                      <td><b>{money(d.total_collected || (Number(d.cash_collected || 0) + Number(d.upi_collected || 0)))}</b></td>
                      <td><span className="pill">{d.status}</span></td>
                      <td>{d.admin_notes || '—'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={profileClosesPg.currentPage}
            totalItems={profileClosesPg.totalItems}
            pageSize={profileClosesPg.pageSize}
            onPageChange={profileClosesPg.setCurrentPage}
          />
        </div>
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
            <h3>Agent profiles ({filteredUsers.length})</h3>
            <div className="muted">View agent performance, edit details, or manage access</div>
          </div>
          <button type="button" onClick={() => { setError(''); setShowCreateModal(true); }}>
            + Add agent
          </button>
        </div>

        <div className="toolbar">
          <input
            type="search"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search agent name, phone, or username..."
          />
          <select aria-label="Filter agents and users" value={filterMode} onChange={(e) => setFilterMode(e.target.value)}>
            <option value="ACTIVE">Active ({activeCount})</option>
            <option value="COLLECTION_AGENT">Collection Agents ({totalAgentsCount})</option>
            <option value="ADMIN">Administrators ({adminCount})</option>
            <option value="INACTIVE">Inactive ({inactiveCount})</option>
            <option value="ALL">All ({users.length})</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Agent</th>
                <th>Phone</th>
                <th>Members served</th>
                <th>Collections total</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={5} className="empty">Loading accounts...</td></tr>
              ) : filteredUsers.length === 0 ? (
                <tr><td colSpan={5} className="empty">No records yet</td></tr>
              ) : (
                usersPg.paginatedItems.map((u) => {
                  const stats = agentStatsMap[u.id];
                  const membersServed = stats ? stats.memberIds.size : 0;
                  const collectionsTotal = stats ? stats.total : 0;
                  return (
                    <tr key={u.id}>
                      <td>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                          <UserAvatar photoUrl={u.photo_url} name={u.full_name} gender={u.gender} size={34} />
                          <div>
                            <b>{u.full_name || 'Unnamed'}</b>
                            {!u.is_active && (
                              <span className="pill" style={{ marginLeft: 8, background: '#f1f4f8', color: '#64748b', borderColor: '#e2e8f0' }}>
                                INACTIVE
                              </span>
                            )}
                            {u.assigned_group_names && (
                              <div className="muted" style={{ fontSize: 11 }}>{u.assigned_group_names}</div>
                            )}
                          </div>
                        </div>
                      </td>
                      <td>{u.phone || '—'}</td>
                      <td>{membersServed}</td>
                      <td className="positive"><b>{money(collectionsTotal)}</b></td>
                      <td>
                        <div className="actions">
                          <button
                            type="button"
                            className="secondary"
                            title="View agent profile"
                            onClick={() => openAgentProfile(u)}
                          >
                            ◉ View
                          </button>
                          <button type="button" className="secondary" onClick={() => handleOpenEdit(u)}>
                            Edit
                          </button>
                          {u.is_active ? (
                            <button type="button" className="danger" onClick={() => setUserToToggleStatus(u)}>
                              Remove
                            </button>
                          ) : (
                            <button type="button" className="secondary" onClick={() => setUserToToggleStatus(u)}>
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
      </div>

      {/* Create Agent Modal matching #modal .modal > .dialog */}
      {showCreateModal && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowCreateModal(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowCreateModal(false)}>✕</button>
              <h2>Add Agent</h2>
            {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

            <form onSubmit={handleCreateSubmit}>
              <div className="formgrid">
                <div className="field full">
                  <PhotoPickerField
                    label="Agent / Staff Photo"
                    compact
                    value={createForm.photo_url}
                    name={createForm.full_name}
                    gender={createForm.gender}
                    folder="chitsys/chitfund/agents"
                    onChange={(url) => setCreateForm((prev) => ({ ...prev, photo_url: url }))}
                    onGenderChange={(g) => setCreateForm((prev) => ({ ...prev, gender: g }))}
                    onError={setError}
                    onUploadingChange={setCreatePhotoUploading}
                  />
                </div>

                <div className="field">
                  <label>Full name *</label>
                  <input
                    required
                    value={createForm.full_name}
                    onChange={(e) => setCreateForm({ ...createForm, full_name: e.target.value })}
                    placeholder="e.g. S. Venkatesh"
                  />
                </div>

                <div className="field">
                  <label>Username (Login ID) *</label>
                  <input
                    required
                    value={createForm.username}
                    onChange={(e) => setCreateForm({ ...createForm, username: e.target.value })}
                    placeholder="e.g. venkatesh"
                  />
                </div>

                <div className="field">
                  <label>Phone number *</label>
                  <input
                    required
                    value={createForm.phone}
                    onChange={(e) => setCreateForm({ ...createForm, phone: e.target.value })}
                    placeholder="10-digit mobile number"
                  />
                </div>

                <div className="field">
                  <label>Password / PIN *</label>
                  <input
                    type="password"
                    required
                    value={createForm.password}
                    onChange={(e) => setCreateForm({ ...createForm, password: e.target.value })}
                    placeholder="Enter login password"
                  />
                </div>

                <div className="field">
                  <label>Role *</label>
                  <select
                    aria-label="Account role"
                    value={createForm.role}
                    onChange={(e) => setCreateForm({ ...createForm, role: e.target.value })}
                  >
                    <option value="COLLECTION_AGENT">Collection Agent</option>
                    <option value="ADMIN">Administrator</option>
                  </select>
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={submitting || createPhotoUploading}>
                  {submitting ? 'Creating...' : 'Create account'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowCreateModal(false)}>
                  Cancel
                </button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      {/* Edit Agent Modal matching #modal .modal > .dialog */}
      {showEditModal && selectedUser && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowEditModal(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowEditModal(false)}>✕</button>
              <h2>Edit Agent · {selectedUser.full_name}</h2>
            {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}

            <form onSubmit={handleEditSubmit}>
              <div className="formgrid">
                <div className="field full">
                  <PhotoPickerField
                    label="Agent / Staff Photo"
                    compact
                    value={editForm.photo_url}
                    name={editForm.full_name}
                    gender={editForm.gender}
                    folder="chitsys/chitfund/agents"
                    onChange={(url) => setEditForm((prev) => ({ ...prev, photo_url: url }))}
                    onGenderChange={(g) => setEditForm((prev) => ({ ...prev, gender: g }))}
                    onError={setError}
                    onUploadingChange={setEditPhotoUploading}
                  />
                </div>

                <div className="field">
                  <label>Full name *</label>
                  <input
                    required
                    value={editForm.full_name}
                    onChange={(e) => setEditForm({ ...editForm, full_name: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Username *</label>
                  <input
                    required
                    value={editForm.username}
                    onChange={(e) => setEditForm({ ...editForm, username: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>Phone number</label>
                  <input
                    value={editForm.phone}
                    onChange={(e) => setEditForm({ ...editForm, phone: e.target.value })}
                  />
                </div>

                <div className="field">
                  <label>New password (leave blank to keep current)</label>
                  <input
                    type="password"
                    value={editForm.password}
                    onChange={(e) => setEditForm({ ...editForm, password: e.target.value })}
                    placeholder="Optional new password"
                  />
                </div>
              </div>

              <div className="actions">
                <button type="submit" disabled={submitting || editPhotoUploading}>
                  {submitting ? 'Saving...' : 'Save changes'}
                </button>
                <button type="button" className="secondary" onClick={() => setShowEditModal(false)}>
                  Cancel
                </button>
              </div>
            </form>
            </div>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(userToToggleStatus)}
        onClose={() => setUserToToggleStatus(null)}
        onConfirm={executeToggleStatus}
        isLoading={submitting}
        variant={userToToggleStatus?.is_active ? 'danger' : 'primary'}
        title={userToToggleStatus?.is_active ? 'Remove Agent' : 'Activate Agent'}
        message={
          userToToggleStatus?.is_active
            ? `Mark "${userToToggleStatus?.full_name}" as inactive? Their login will be disabled while all collections and handover history remain saved. You can restore them anytime from the Inactive filter.`
            : `Restore "${userToToggleStatus?.full_name}" back to active accounts?`
        }
        confirmLabel={userToToggleStatus?.is_active ? 'Mark Inactive' : 'Activate'}
        cancelLabel="Cancel"
      />
    </>
  );
}
