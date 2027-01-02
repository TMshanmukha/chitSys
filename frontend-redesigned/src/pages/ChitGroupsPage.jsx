import React, { useState, useEffect, useMemo } from 'react';
import { useSearchParams } from 'react-router-dom';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import ConfirmModal from '../components/ConfirmModal';
import WhatsAppNotifyModal from '../components/WhatsAppNotifyModal';
import Pagination, { usePagination } from '../components/Pagination';
import { buildChitEnrolmentWhatsAppText } from '../utils/whatsappUtils';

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
  const [searchParams, setSearchParams] = useSearchParams();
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

  // Chit Details view state & table searches
  const [detailGroup, setDetailGroup] = useState(null);
  const [detailCollections, setDetailCollections] = useState([]);
  const [detailLoading, setDetailLoading] = useState(false);
  const [instSearch, setInstSearch] = useState('');
  const [rosterSearch, setRosterSearch] = useState('');
  const [detailColSearch, setDetailColSearch] = useState('');
  const [detailAucSearch, setDetailAucSearch] = useState('');
  const [detailPayoutSearch, setDetailPayoutSearch] = useState('');

  // Confirm dialogs
  const [confirmToggle, setConfirmToggle] = useState(null);
  const [confirmComplete, setConfirmComplete] = useState(null);
  const [confirmDelete, setConfirmDelete] = useState(null);
  const [waRecipients, setWaRecipients] = useState([]);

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
      if (gRes.data?.success) setGroups(Array.isArray(gRes.data.data) ? gRes.data.data : []);
      if (mRes.data?.success) setMembers(Array.isArray(mRes.data.data) ? mRes.data.data : []);
      if (uRes.data?.success) {
        setAgents((Array.isArray(uRes.data.data) ? uRes.data.data : []).filter((u) => u.role === 'COLLECTION_AGENT' && u.is_active));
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

  useEffect(() => {
    const viewId = searchParams.get('view');
    if (viewId) {
      openChitDetails(viewId);
    }
  }, [searchParams]);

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
      const firstAgentId =
        String(g.assigned_agent_ids || '').split(',')[0]?.trim() ||
        String(detail?.agents?.[0]?.agent_id || detail?.agents?.[0]?.id || '').trim() ||
        '';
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
    setInstSearch('');
    setRosterSearch('');
    setDetailColSearch('');
    setDetailAucSearch('');
    setDetailPayoutSearch('');
    try {
      const [gRes, cRes] = await Promise.all([
        api.get(`/admin/groups/${groupId}`),
        api.get('/admin/collections', { params: { groupId } }),
      ]);
      if (gRes.data?.success) {
        setDetailGroup(gRes.data.data);
      }
      if (cRes.data?.success) {
        setDetailCollections(Array.isArray(cRes.data.data) ? cRes.data.data : []);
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
        const chosen = members.filter((m) => selectedMemberIds.includes(Number(m.id)));
        const prepared = chosen
          .filter((m) => String(m.phone || '').replace(/\D/g, '').length >= 10)
          .map((m) => ({
            key: String(m.id),
            name: m.full_name,
            phone: m.phone,
            message: buildChitEnrolmentWhatsAppText({
              memberName: m.full_name,
              groupName: payload.group_name,
              totalValue: payload.total_pool_amount,
              installmentAmount: payload.installment_amount,
              frequency: payload.frequency,
            }),
          }));
        if (prepared.length > 0) setWaRecipients(prepared);
      }
      setShowForm(false);
      await loadData();
      if (detailGroup && editingGroupId === (detailGroup.group?.id || detailGroup.id)) {
        openChitDetails(editingGroupId);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save chit group.'));
    } finally {
      setSaving(false);
    }
  };

  const handleToggleStatus = async (group) => {
    const nextStatus = group.status === 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    try {
      await api.put(`/admin/groups/${group.id}/status`, { status: nextStatus });
      setConfirmToggle(null);
      setSuccess(`Chit group ${nextStatus === 'INACTIVE' ? 'paused' : 'activated'}.`);
      loadData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to update status.'));
      setConfirmToggle(null);
    }
  };

  const handleDeleteGroup = async (group) => {
    try {
      await api.delete(`/admin/groups/${group.id}`);
      setConfirmDelete(null);
      setSuccess(`Chit group "${group.group_name}" removed.`);
      await loadData();
    } catch (err) {
      setConfirmDelete(null);
      setError(getFriendlyErrorMessage(err, 'Could not remove chit group.'));
    }
  };

  const handleCompleteGroup = async (group) => {
    try {
      await api.post(`/admin/groups/${group.id}/complete`);
      setConfirmComplete(null);
      setSuccess(`Chit group "${group.group_name}" marked Completed.`);
      loadData();
      if (detailGroup?.group?.id === group.id || detailGroup?.id === group.id) {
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

  const groupsPg = usePagination(filteredGroups, 10, `${search}|${statusFilter}`);
  const pickerPg = usePagination(filteredPickerMembers, 15, memberSearch);
  const detailEnrolledList = useMemo(
    () =>
      (Array.isArray(detailGroup?.members) ? detailGroup.members : []).map((m, idx) => ({
        ...m,
        _chitSerial: Number(m.ticket_number || idx + 1),
      })),
    [detailGroup]
  );
  const filteredInstMembers = useMemo(() => {
    const q = instSearch.trim().toLowerCase();
    if (!q) return detailEnrolledList;
    return detailEnrolledList.filter(
      (m) =>
        `#${m._chitSerial}`.includes(q) ||
        String(m._chitSerial).includes(q) ||
        String(m.full_name || '').toLowerCase().includes(q) ||
        String(m.phone || '').toLowerCase().includes(q)
    );
  }, [detailEnrolledList, instSearch]);
  const filteredRosterMembers = useMemo(() => {
    const q = rosterSearch.trim().toLowerCase();
    if (!q) return detailEnrolledList;
    return detailEnrolledList.filter(
      (m) =>
        `#${m._chitSerial}`.includes(q) ||
        String(m._chitSerial).includes(q) ||
        String(m.full_name || '').toLowerCase().includes(q) ||
        String(m.phone || '').toLowerCase().includes(q)
    );
  }, [detailEnrolledList, rosterSearch]);
  const detailColsAll = useMemo(() => {
    if (Array.isArray(detailGroup?.collections) && detailGroup.collections.length > 0) {
      return detailGroup.collections;
    }
    return detailCollections;
  }, [detailGroup, detailCollections]);
  const filteredDetailCols = useMemo(() => {
    const q = detailColSearch.trim().toLowerCase();
    if (!q) return detailColsAll;
    return detailColsAll.filter(
      (c) =>
        String(c.member_name || '').toLowerCase().includes(q) ||
        String(c.agent_name || '').toLowerCase().includes(q) ||
        String(c.payment_reference || c.notes || c.receipt_number || '').toLowerCase().includes(q) ||
        String(formatDate(c.collection_date || c.created_at) || '').toLowerCase().includes(q)
    );
  }, [detailColsAll, detailColSearch]);
  const detailRecentAuctions = useMemo(
    () => (Array.isArray(detailGroup?.auctions) ? detailGroup.auctions : []),
    [detailGroup]
  );
  const filteredDetailAuctions = useMemo(() => {
    const q = detailAucSearch.trim().toLowerCase();
    if (!q) return detailRecentAuctions;
    return detailRecentAuctions.filter(
      (a) =>
        String(a.winner_name || '').toLowerCase().includes(q) ||
        String(a.period_number || '').toLowerCase().includes(q)
    );
  }, [detailRecentAuctions, detailAucSearch]);
  const filteredDetailPayouts = useMemo(() => {
    const q = detailPayoutSearch.trim().toLowerCase();
    if (!q) return detailRecentAuctions;
    return detailRecentAuctions.filter(
      (a) =>
        String(a.winner_name || '').toLowerCase().includes(q) ||
        String(a.payout_reference || '').toLowerCase().includes(q) ||
        String(a.payout_status || '').toLowerCase().includes(q)
    );
  }, [detailRecentAuctions, detailPayoutSearch]);
  const instSummaryPg = usePagination(filteredInstMembers, 10, instSearch);
  const detailRosterPg = usePagination(filteredRosterMembers, 10, rosterSearch);
  const detailColsPg = usePagination(filteredDetailCols, 10, detailColSearch);
  const detailPayoutsPg = usePagination(filteredDetailPayouts, 10, detailPayoutSearch);

  // Complete 8-section Chit Details view matching openChitDetails() in chit_manager_redesigned.html
  if (detailGroup) {
    const g = detailGroup.group || detailGroup || {};
    const enrolled = Array.isArray(detailGroup.members) ? detailGroup.members : [];
    const recentAuctions = Array.isArray(detailGroup.auctions) ? detailGroup.auctions : [];
    const colsList = Array.isArray(detailGroup.collections) && detailGroup.collections.length > 0
      ? detailGroup.collections
      : detailCollections;
    const totalCollected =
      Number(detailGroup.financials?.totalCollected ?? 0) ||
      colsList.reduce((s, c) => s + Number(c.amount || 0), 0);
    const totalPaid =
      Number(detailGroup.financials?.totalPrizeDisbursed ?? 0) ||
      recentAuctions
        .filter((a) => a.payout_status === 'DISBURSED' || a.payout_status === 'PAID')
        .reduce((s, a) => s + Number(a.net_payable_amount || 0), 0);
    const commission = recentAuctions.reduce((s, a) => s + Number(a.foreman_commission || 0), 0);
    const draw1Periods = new Set(
      recentAuctions.filter((a) => Number(a.draw_number || 1) === 1).map((a) => a.period_number)
    ).size;
    const totalPoolContributed = draw1Periods * Number(g.total_pool_amount || 0);
    const totalAllocatedFromPool = recentAuctions.reduce(
      (s, a) =>
        s +
        Number(a.net_payable_amount || 0) +
        Number(a.foreman_commission || 0) +
        Number(a.total_dividend || 0),
      0
    );
    const computedCarry = Math.max(0, Math.round((totalPoolContributed - totalAllocatedFromPool) * 100) / 100);
    const carry =
      detailGroup.financials?.totalDoubleChitReserve !== undefined
        ? Number(detailGroup.financials.totalDoubleChitReserve)
        : computedCarry;
    const installment = Number(g.installment_amount || 0);
    const duration = Number(g.duration_periods || 0);
    const expected = installment * duration * enrolled.length;
    const balance = Math.max(0, expected - totalCollected);
    const dividendAuctions = recentAuctions.filter((a) => Number(a.total_dividend || 0) > 0);

    return (
      <>
        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>{g.group_name}</h3>
              <div className="muted">Complete chit group overview · {g.status === 'INACTIVE' ? 'Paused' : (g.status || 'Active')}</div>
            </div>
            <div className="actions no-print">
              <button
                type="button"
                className="secondary"
                onClick={() => {
                  setDetailGroup(null);
                  if (searchParams.get('view')) setSearchParams({});
                }}
              >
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
            </div>
          </div>

          <div className="cards">
            <div className="card">
              <span className="card-scope">Scheme</span>
              <small>Chit value</small>
              <div className="metric">{money(g.total_pool_amount)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Period</span>
              <small>Installment</small>
              <div className="metric">{money(installment)}</div>
              <small>{g.frequency || ''} · {duration} instalments</small>
            </div>
            <div className="card">
              <span className="card-scope">Enrolled</span>
              <small>Members</small>
              <div className="metric">{enrolled.length}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Total collections</small>
              <div className="metric">{money(totalCollected)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Paid payouts</small>
              <div className="metric">{money(totalPaid)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Current</span>
              <small>Carry-forward balance</small>
              <div className="metric">{money(carry)}</div>
            </div>
          </div>
        </div>

        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Member installment summary ({filteredInstMembers.length})</h3>
              <div className="muted">Paid and pending periods for every member in this chit.</div>
            </div>
            <div className="cm-panel-search">
              <input
                type="search"
                value={instSearch}
                onChange={(e) => setInstSearch(e.target.value)}
                placeholder="Search #id, member name, phone..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Members</th>
                  <th>Total Periods</th>
                  <th>Paid Periods</th>
                  <th>Periods Left</th>
                  <th>Paid Amount</th>
                  <th>Pending Amount</th>
                </tr>
              </thead>
              <tbody>
                {filteredInstMembers.length === 0 ? (
                  <tr><td colSpan={7} className="empty">{enrolled.length === 0 ? 'No members enrolled yet' : 'No matching members found'}</td></tr>
                ) : (
                  instSummaryPg.paginatedItems.map((m) => {
                    const mid = Number(m.member_id || m.id);
                    const paid = Number(m.total_paid_in_group ?? 0) || colsList
                      .filter((c) => Number(c.member_id) === mid || String(c.member_name) === String(m.full_name))
                      .reduce((s, c) => s + Number(c.amount || 0), 0);
                    const paidPeriods = installment > 0 ? Math.min(duration, Math.floor((paid + 0.005) / installment)) : 0;
                    const pending = Math.max(0, duration * installment - paid);
                    return (
                      <tr key={mid}>
                        <td><span className="pill">#{m._chitSerial}</span></td>
                        <td><b>{m.full_name}</b></td>
                        <td>{duration}</td>
                        <td>{paidPeriods}</td>
                        <td>{Math.max(0, duration - paidPeriods)}</td>
                        <td>{money(paid)}</td>
                        <td>{money(pending)}</td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={instSummaryPg.currentPage}
            totalItems={instSummaryPg.totalItems}
            pageSize={instSummaryPg.pageSize}
            onPageChange={instSummaryPg.setCurrentPage}
            onPageSizeChange={instSummaryPg.setPageSize}
          />
        </div>

        <div className="panel">
          <h3>Chit information</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Field</th>
                  <th>Details</th>
                </tr>
              </thead>
              <tbody>
                <tr><td><b>Group name</b></td><td>{g.group_name}</td></tr>
                <tr><td><b>Status</b></td><td>{g.status || 'ACTIVE'}</td></tr>
                <tr><td><b>Prize / chit value</b></td><td>{money(g.total_pool_amount)}</td></tr>
                <tr><td><b>Installment amount</b></td><td>{money(installment)}</td></tr>
                <tr><td><b>Frequency</b></td><td>{g.frequency || ''}</td></tr>
                <tr><td><b>Duration</b></td><td>{duration}</td></tr>
                <tr><td><b>Start date</b></td><td>{g.start_date ? formatDate(g.start_date) : 'Not set'}</td></tr>
                <tr><td><b>Expected total instalments</b></td><td>{money(expected)}</td></tr>
                <tr><td><b>Total collected</b></td><td>{money(totalCollected)}</td></tr>
                <tr><td><b>Estimated unpaid instalments</b></td><td>{money(balance)}</td></tr>
                <tr><td><b>Admin commission recorded</b></td><td>{money(commission)}</td></tr>
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Members ({filteredRosterMembers.length})</h3>
              <div className="muted">Enrolled members in this chit group</div>
            </div>
            <div className="cm-panel-search">
              <input
                type="search"
                value={rosterSearch}
                onChange={(e) => setRosterSearch(e.target.value)}
                placeholder="Search #id, member name, phone..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Member</th>
                  <th>Phone</th>
                  <th>Collections paid</th>
                  <th>Remaining estimate</th>
                </tr>
              </thead>
              <tbody>
                {filteredRosterMembers.length === 0 ? (
                  <tr><td colSpan={5} className="empty">{enrolled.length === 0 ? 'No members enrolled yet' : 'No matching members found'}</td></tr>
                ) : (
                  detailRosterPg.paginatedItems.map((m) => {
                    const mid = Number(m.member_id || m.id);
                    const paid = Number(m.total_paid_in_group ?? 0) || colsList
                      .filter((c) => Number(c.member_id) === mid || String(c.member_name) === String(m.full_name))
                      .reduce((s, c) => s + Number(c.amount || 0), 0);
                    return (
                      <tr key={mid}>
                        <td><span className="pill">#{m._chitSerial}</span></td>
                        <td><b>{m.full_name}</b></td>
                        <td>{m.phone || '—'}</td>
                        <td>{money(paid)}</td>
                        <td>{money(Math.max(0, installment * duration - paid))}</td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={detailRosterPg.currentPage}
            totalItems={detailRosterPg.totalItems}
            pageSize={detailRosterPg.pageSize}
            onPageChange={detailRosterPg.setCurrentPage}
            onPageSizeChange={detailRosterPg.setPageSize}
          />
        </div>

        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Installments &amp; collections ({filteredDetailCols.length})</h3>
            </div>
            <div className="cm-panel-search">
              <input
                type="search"
                value={detailColSearch}
                onChange={(e) => setDetailColSearch(e.target.value)}
                placeholder="Search member, agent, reference..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Member</th>
                  <th>Amount</th>
                  <th>Collected by</th>
                  <th>Reference</th>
                </tr>
              </thead>
              <tbody>
                {filteredDetailCols.length === 0 ? (
                  <tr><td colSpan={5} className="empty">{colsList.length === 0 ? 'No collections recorded yet' : 'No matching collections found'}</td></tr>
                ) : (
                  detailColsPg.paginatedItems.map((c) => (
                    <tr key={c.id}>
                      <td>{formatDate(c.collection_date || c.created_at)}</td>
                      <td><b>{c.member_name}</b></td>
                      <td>{money(c.amount)}</td>
                      <td>{c.agent_name || 'Admin'}</td>
                      <td>{c.payment_reference || c.notes || c.receipt_number || '—'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={detailColsPg.currentPage}
            totalItems={detailColsPg.totalItems}
            pageSize={detailColsPg.pageSize}
            onPageChange={detailColsPg.setCurrentPage}
            onPageSizeChange={detailColsPg.setPageSize}
          />
        </div>

        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Auction poles &amp; prizes ({filteredDetailAuctions.length})</h3>
            </div>
            <div className="cm-panel-search">
              <input
                type="search"
                value={detailAucSearch}
                onChange={(e) => setDetailAucSearch(e.target.value)}
                placeholder="Search winner or period..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Auction</th>
                  <th>Date</th>
                  <th>Pole 1 winner</th>
                  <th>Bid</th>
                  <th>Commission</th>
                  <th>Pole 2 winner</th>
                  <th>Bid</th>
                  <th>Commission</th>
                  <th>Carry forward</th>
                  <th>Equal member distribution</th>
                </tr>
              </thead>
              <tbody>
                {filteredDetailAuctions.length === 0 ? (
                  <tr><td colSpan={10} className="empty">{recentAuctions.length === 0 ? 'No auctions recorded yet' : 'No matching auctions found'}</td></tr>
                ) : (
                  (() => {
                    const grouped = [];
                    const map = new Map();
                    filteredDetailAuctions.forEach((a) => {
                      const key = `${a.period_number}-${String(a.auction_date || '').slice(0, 10)}`;
                      if (!map.has(key)) {
                        const entry = { key, p1: null, p2: null };
                        map.set(key, entry);
                        grouped.push(entry);
                      }
                      const item = map.get(key);
                      if (Number(a.draw_number || 1) === 2) item.p2 = a;
                      else if (!item.p1) item.p1 = a;
                      else item.p2 = a;
                    });
                    return grouped.map(({ key, p1, p2 }) => {
                      const main = p1 || p2;
                      const p1Net = Number(p1?.net_payable_amount || 0);
                      const p1Comm = Number(p1?.foreman_commission || 0);
                      const p2Net = Number(p2?.net_payable_amount || 0);
                      const p2Comm = Number(p2?.foreman_commission || 0);
                      const periodDiv = Number(main?.total_dividend || 0);
                      const effectiveFromApi = (p2 || p1)?.effective_carry_forward;
                      const storedReserve = Number((p2 || p1)?.double_chit_reserve || 0);
                      const periodCarry =
                        effectiveFromApi !== undefined
                          ? Number(effectiveFromApi)
                          : periodDiv > 0
                            ? 0
                            : storedReserve > 0
                              ? storedReserve
                              : Math.max(
                                  0,
                                  Math.round(
                                    (Number(g.total_pool_amount || 0) - (p1Net + p1Comm + p2Net + p2Comm)) * 100
                                  ) / 100
                                );
                      return (
                        <tr key={key}>
                          <td>Period {main.period_number}</td>
                          <td>{formatDate(main.auction_date)}</td>
                          <td><b>{p1?.winner_name || '—'}</b></td>
                          <td>{p1 ? money(p1.net_payable_amount) : '—'}</td>
                          <td>{p1 ? money(p1.foreman_commission) : '—'}</td>
                          <td><b>{p2?.winner_name || '—'}</b></td>
                          <td>{p2 ? money(p2.net_payable_amount) : '—'}</td>
                          <td>{p2 ? money(p2.foreman_commission) : '—'}</td>
                          <td>{money(periodCarry)}</td>
                          <td>
                            {Number(main.total_dividend || 0) > 0
                              ? `${money(main.total_dividend)} total · ${money(main.dividend_per_member)} each`
                              : 'Not selected'}
                          </td>
                        </tr>
                      );
                    });
                  })()
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <h3>Dividend distribution ({dividendAuctions.length} auctions)</h3>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Auction</th>
                  <th>Date</th>
                  <th>Total distributed</th>
                  <th>Members</th>
                  <th>Per member</th>
                </tr>
              </thead>
              <tbody>
                {dividendAuctions.length === 0 ? (
                  <tr><td colSpan={5} className="empty">No dividend distributions recorded</td></tr>
                ) : (
                  dividendAuctions.map((a) => (
                    <tr key={a.id}>
                      <td>Period {a.period_number}</td>
                      <td>{formatDate(a.auction_date)}</td>
                      <td className="positive"><b>{money(a.total_dividend)}</b></td>
                      <td>{enrolled.length}</td>
                      <td>{money(a.dividend_per_member)}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Payouts ({filteredDetailPayouts.length})</h3>
            </div>
            <div className="cm-panel-search">
              <input
                type="search"
                value={detailPayoutSearch}
                onChange={(e) => setDetailPayoutSearch(e.target.value)}
                placeholder="Search member, status, reference..."
              />
            </div>
          </div>
          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Auction</th>
                  <th>Pole</th>
                  <th>Member</th>
                  <th>Amount</th>
                  <th>Status</th>
                  <th>Reference</th>
                </tr>
              </thead>
              <tbody>
                {filteredDetailPayouts.length === 0 ? (
                  <tr><td colSpan={7} className="empty">{recentAuctions.length === 0 ? 'No payouts yet' : 'No matching payouts found'}</td></tr>
                ) : (
                  detailPayoutsPg.paginatedItems.map((a) => (
                    <tr key={a.id}>
                      <td>{formatDate(a.auction_date)}</td>
                      <td>Period {a.period_number}</td>
                      <td>Pole {a.draw_number || 1}</td>
                      <td><b>{a.winner_name || '—'}</b></td>
                      <td>{money(a.net_payable_amount)}</td>
                      <td><span className="pill">{a.payout_status === 'DISBURSED' ? 'Paid' : (a.payout_status || 'Pending')}</span></td>
                      <td>{a.payout_reference || '—'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <Pagination
            currentPage={detailPayoutsPg.currentPage}
            totalItems={detailPayoutsPg.totalItems}
            pageSize={detailPayoutsPg.pageSize}
            onPageChange={detailPayoutsPg.setCurrentPage}
            onPageSizeChange={detailPayoutsPg.setPageSize}
          />
        </div>

        <div className="panel">
          <div className="panelhead">
            <h3>Chit report summary</h3>
            <button type="button" className="secondary no-print" onClick={() => window.print()}>
              Print chit report
            </button>
          </div>
          <div className="cards">
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Collections recorded</small>
              <div className="metric">{money(totalCollected)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Payouts paid</small>
              <div className="metric">{money(totalPaid)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Total</span>
              <small>Commission recorded</small>
              <div className="metric">{money(commission)}</div>
            </div>
            <div className="card">
              <span className="card-scope">Balance</span>
              <small>Outstanding instalments estimate</small>
              <div className="metric">{money(balance)}</div>
            </div>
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
          <select aria-label="Filter chit groups by status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
            <option value="ALL">All Statuses</option>
            <option value="ACTIVE">Active</option>
            <option value="INACTIVE">Paused</option>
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
                groupsPg.paginatedItems.map((x) => (
                  <tr key={x.id}>
                    <td><b>{x.group_name}</b></td>
                    <td>{money(x.total_pool_amount)}</td>
                    <td>{money(x.installment_amount)}</td>
                    <td>{x.frequency}</td>
                    <td>{x.duration_periods} periods</td>
                    <td>{x.enrolled_members || 0} / {x.total_members_limit || 20}</td>
                    <td><span className="pill">{x.status === 'INACTIVE' ? 'Paused' : (x.status || 'Active')}</span></td>
                    <td>
                      <div className="actions">
                        <button type="button" className="secondary" onClick={() => openChitDetails(x.id)}>
                          ◉ View
                        </button>
                        <button type="button" className="secondary" onClick={() => openEditForm(x)}>
                          Edit
                        </button>
                        {x.status !== 'COMPLETED' && (
                          <button type="button" className="secondary" onClick={() => setConfirmToggle(x)}>
                            {x.status === 'ACTIVE' ? 'Pause' : 'Activate'}
                          </button>
                        )}
                        <button type="button" className="danger" onClick={() => setConfirmDelete(x)}>
                          Remove
                        </button>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
        <Pagination
          currentPage={groupsPg.currentPage}
          totalItems={groupsPg.totalItems}
          pageSize={groupsPg.pageSize}
          onPageChange={groupsPg.setCurrentPage}
          onPageSizeChange={groupsPg.setPageSize}
        />
      </div>

      {/* Add / Edit Chit Modal matching chit_manager_redesigned.html #modal .modal > .dialog */}
      {showForm && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowForm(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowForm(false)}>✕</button>
              <h2>{isEditMode ? 'Edit Chit group' : 'Add Chit group'}</h2>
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
                      aria-label="Frequency"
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
                      aria-label="Scheme mechanism"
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
                      aria-label="Assigned agent"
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
                      {pickerPg.paginatedItems.map((m) => {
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
                    <Pagination
                      currentPage={pickerPg.currentPage}
                      totalItems={pickerPg.totalItems}
                      pageSize={pickerPg.pageSize}
                      onPageChange={pickerPg.setCurrentPage}
                    />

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
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(confirmToggle)}
        onClose={() => setConfirmToggle(null)}
        onConfirm={() => handleToggleStatus(confirmToggle)}
        title="Change Chit Status"
        message={`Change status of "${confirmToggle?.group_name}" to ${confirmToggle?.status === 'ACTIVE' ? 'Paused' : 'Active'}?`}
        confirmLabel="Confirm"
      />

      <ConfirmModal
        isOpen={Boolean(confirmDelete)}
        onClose={() => setConfirmDelete(null)}
        onConfirm={() => handleDeleteGroup(confirmDelete)}
        title="Remove Chit Group"
        message={`Remove "${confirmDelete?.group_name}" permanently? Only chit groups without recorded collections or auctions can be removed.`}
        confirmLabel="Remove"
        variant="danger"
      />

      <WhatsAppNotifyModal
        isOpen={waRecipients.length > 0}
        onClose={() => setWaRecipients([])}
        recipients={waRecipients}
      />
    </>
  );
}
