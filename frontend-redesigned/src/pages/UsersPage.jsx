import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, formatDateTime } from '../utils/dateUtils';
import ConfirmModal from '../components/ConfirmModal';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import PhotoPickerField from '../components/PhotoPickerField';
import UserAvatar from '../components/UserAvatar';
import TrendChart from '../components/TrendChart';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function UsersPage() {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [roleFilter, setRoleFilter] = useState('ALL');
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
      const usersRes = await api.get('/admin/users');
      if (usersRes.data?.success) setUsers(usersRes.data.data || []);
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

  const filteredUsers = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return users.filter((u) => {
      if (roleFilter === 'COLLECTION_AGENT' && u.role !== 'COLLECTION_AGENT') return false;
      if (roleFilter === 'ADMIN' && u.role !== 'ADMIN' && u.role !== 'SUPER_ADMIN') return false;
      if (!q) return true;
      return (
        String(u.full_name || '').toLowerCase().includes(q) ||
        String(u.username || '').toLowerCase().includes(q) ||
        String(u.phone || '').toLowerCase().includes(q)
      );
    });
  }, [users, roleFilter, searchQuery]);

  const totalAgentsCount = users.filter((u) => u?.role === 'COLLECTION_AGENT').length;
  const activeAgentsCount = users.filter((u) => u?.role === 'COLLECTION_AGENT' && Boolean(u?.is_active)).length;
  const adminCount = users.filter((u) => u?.role === 'ADMIN' || u?.role === 'SUPER_ADMIN').length;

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
              <small>💵 Cash with agent (not yet approved)</small>
              <div className="metric">{profileLoading ? '...' : money(cashWithAgent)}</div>
              <div className="muted">Collected minus approved handovers</div>
            </div>
            <div className="card">
              <small>Total collections</small>
              <div className="metric">{profileLoading ? '...' : money(sum)}</div>
            </div>
            <div className="card">
              <small>Today&apos;s collections</small>
              <div className="metric">{profileLoading ? '...' : money(todayTotal)}</div>
            </div>
            <div className="card">
              <small>Approved handovers</small>
              <div className="metric positive">{profileLoading ? '...' : money(approved)}</div>
            </div>
          </div>

          <TrendChart
            title="Agent collection & cash trend"
            labels={dailyKeys.map((d) => d.slice(5))}
            series={[
              { name: 'Daily collections', values: dailyCollected, color: '#3268c8' },
              { name: 'Cash not yet handed over', values: dailyOutstanding, color: '#e18a35' },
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
              <small>Collection entries</small>
              <div className="metric">{cols.length}</div>
            </div>
            <div className="card">
              <small>Leave requests</small>
              <div className="metric">{leaves.length}</div>
            </div>
            <div className="card">
              <small>Pending / mismatch handovers</small>
              <div className="metric">{closes.filter((x) => x.status !== 'APPROVED').length}</div>
            </div>
            <div className="card">
              <small>Approved handover days</small>
              <div className="metric">{closes.filter((x) => x.status === 'APPROVED').length}</div>
            </div>
          </div>
          <div className="muted">
            Cash with agent includes all recorded collections not yet covered by an admin-approved day close. A mismatch remains outstanding until approval.
          </div>
        </div>

        <div className="panel">
          <h3>Leave history ({leaves.length})</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Reason</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {leaves.length === 0 ? (
                  <tr><td colSpan={3} className="empty">No leave requests</td></tr>
                ) : (
                  leaves.map((l) => (
                    <tr key={l.id}>
                      <td>{formatDate(l.leave_date)}</td>
                      <td>{l.reason || '—'}</td>
                      <td><span className="pill">{l.status}</span></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <h3>Recent collections ({cols.length})</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Chit group</th>
                  <th>Member</th>
                  <th>Mode</th>
                  <th className="right">Amount</th>
                </tr>
              </thead>
              <tbody>
                {cols.length === 0 ? (
                  <tr><td colSpan={5} className="empty">No collections recorded</td></tr>
                ) : (
                  cols.slice(0, 50).map((c) => (
                    <tr key={c.id}>
                      <td>{formatDate(c.collection_date || c.created_at)}</td>
                      <td>{c.group_name}</td>
                      <td><b>{c.member_name}</b></td>
                      <td><span className="pill">{c.payment_method || 'CASH'}</span></td>
                      <td className="right positive"><b>{money(c.amount)}</b></td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <h3>Day close submissions ({closes.length})</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Entries</th>
                  <th>Total</th>
                  <th>Status</th>
                  <th>Admin note</th>
                </tr>
              </thead>
              <tbody>
                {closes.length === 0 ? (
                  <tr><td colSpan={5} className="empty">No day close submissions</td></tr>
                ) : (
                  closes.map((d) => (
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
        </div>
      </>
    );
  }

  return (
    <>
      {error && <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>{error}</div>}
      {success && <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>{success}</div>}

      <div className="cards">
        <div className="card">
          <small>Total Collection Agents</small>
          <div className="metric">{loading ? '...' : totalAgentsCount}</div>
        </div>
        <div className="card">
          <small>Active Accounts</small>
          <div className="metric positive">{loading ? '...' : activeAgentsCount}</div>
        </div>
        <div className="card">
          <small>Administrators</small>
          <div className="metric">{loading ? '...' : adminCount}</div>
        </div>
        <div className="card">
          <small>Total Staff</small>
          <div className="metric">{loading ? '...' : users.length}</div>
        </div>
      </div>

      <div className="panel">
        <div className="panelhead">
          <div>
            <h3>Agent profiles ({filteredUsers.length})</h3>
            <div className="muted">Create agent logins, view profiles, and manage access</div>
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
            placeholder="Search name, username, phone..."
          />
          <select value={roleFilter} onChange={(e) => setRoleFilter(e.target.value)}>
            <option value="ALL">All Accounts ({users.length})</option>
            <option value="COLLECTION_AGENT">Collection Agents ({totalAgentsCount})</option>
            <option value="ADMIN">Administrators ({adminCount})</option>
          </select>
        </div>

        <div className="tablewrap">
          <table>
            <thead>
              <tr>
                <th>Agent / Staff</th>
                <th>Username</th>
                <th>Role</th>
                <th>Phone</th>
                <th>Today&apos;s Collections</th>
                <th>Last Login</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={8} className="empty">Loading accounts...</td></tr>
              ) : filteredUsers.length === 0 ? (
                <tr><td colSpan={8} className="empty">No records yet</td></tr>
              ) : (
                filteredUsers.map((u) => (
                  <tr key={u.id}>
                    <td>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                        <UserAvatar photoUrl={u.photo_url} name={u.full_name} gender={u.gender} size={34} />
                        <div>
                          <b>{u.full_name || 'Unnamed'}</b>
                          <div className="muted" style={{ fontSize: 11 }}>Added {formatDate(u.created_at)}</div>
                        </div>
                      </div>
                    </td>
                    <td>@{u.username}</td>
                    <td><span className="pill">{u.role === 'COLLECTION_AGENT' ? 'Route Agent' : u.role}</span></td>
                    <td>{u.phone || '—'}</td>
                    <td>
                      {u.role === 'COLLECTION_AGENT'
                        ? Number(u.today_total || 0) > 0
                          ? `Cash: ${money(u.today_cash)} · UPI: ${money(u.today_upi || u.today_online)}`
                          : 'Open Pool'
                        : 'All Schemes'}
                    </td>
                    <td>{u.last_login_at ? formatDateTime(u.last_login_at) : 'Never'}</td>
                    <td>
                      <button
                        type="button"
                        className={u.is_active ? 'secondary' : 'danger'}
                        onClick={() => setUserToToggleStatus(u)}
                      >
                        {u.is_active ? 'Active' : 'Disabled'}
                      </button>
                    </td>
                    <td>
                      <div className="actions">
                        {u.role === 'COLLECTION_AGENT' && (
                          <button type="button" className="secondary" onClick={() => openAgentProfile(u)}>
                            ◉ View
                          </button>
                        )}
                        <button type="button" className="secondary" onClick={() => handleOpenEdit(u)}>
                          Edit
                        </button>
                      </div>
                    </td>
                  </tr>
                ))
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
        title="Change Account Status"
        message={`${userToToggleStatus?.is_active ? 'Disable' : 'Activate'} account for ${userToToggleStatus?.full_name}?`}
        confirmLabel="Confirm"
      />
    </>
  );
}
