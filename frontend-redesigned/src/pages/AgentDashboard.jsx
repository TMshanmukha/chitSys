import React, { useState, useEffect, useMemo } from 'react';
import { useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import { formatDate, getServerDate, getServerYMD } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination, { usePagination } from '../components/Pagination';
import SearchableSelect from '../components/SearchableSelect';
import ConfirmModal from '../components/ConfirmModal';
import WhatsAppNotifyModal from '../components/WhatsAppNotifyModal';
import { getReceiptWhatsAppText } from '../utils/whatsappUtils';

const money = (n) => '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });

export default function AgentDashboard({ defaultTab = 'tasks' }) {
  const { user } = useAuth();
  const location = useLocation();

  const activeTab = useMemo(() => {
    if (location.pathname.includes('/agent/history')) return 'history';
    if (location.pathname.includes('/agent/routes')) return 'tasks';
    if (location.pathname.includes('/agent/pending-dues')) return 'tasks';
    if (location.pathname.includes('/agent/profile')) return 'tasks';
    if (location.pathname.includes('/agent/tasks')) return 'tasks';
    return defaultTab === 'history' ? 'history' : 'tasks';
  }, [location.pathname, defaultTab]);

  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [routesData, setRoutesData] = useState({ groups: [], members: [], summary: {} });
  const [recentCollections, setRecentCollections] = useState([]);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Filters for Collect & Chits table
  const [taskSearch, setTaskSearch] = useState('');
  const [taskStatus, setTaskStatus] = useState('ALL'); // ALL | PENDING | COMPLETED | ADMIN_PAID
  const [taskGroup, setTaskGroup] = useState('ALL');
  const [taskFreq, setTaskFreq] = useState('ALL');

  // Filters for My Collections history table
  const [histSearch, setHistSearch] = useState('');
  const [histDate, setHistDate] = useState('');
  const [histGroup, setHistGroup] = useState('ALL');
  const [histMode, setHistMode] = useState('ALL');

  // Record Collection modal
  const [showCollectModal, setShowCollectModal] = useState(false);
  const [showCollectConfirm, setShowCollectConfirm] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [collectError, setCollectError] = useState('');
  const [collectForm, setCollectForm] = useState({
    group_id: '',
    member_id: '',
    amount: '',
    collection_date: getServerYMD(),
    payment_method: 'CASH',
    payment_reference: '',
    notes: '',
  });

  // Receipt, Note, Info, Edit modals
  const [receiptModal, setReceiptModal] = useState(null);
  const [noteTarget, setNoteTarget] = useState(null);
  const [noteText, setNoteText] = useState('');
  const [savingNote, setSavingNote] = useState(false);
  const [infoTarget, setInfoTarget] = useState(null);
  const [waRecipients, setWaRecipients] = useState([]);

  const [requestEditModal, setRequestEditModal] = useState({
    isOpen: false,
    collectionId: null,
    group: null,
    member: null,
    currentAmount: 0,
    requestedAmount: '',
    requestedMethod: 'CASH',
    reason: '',
    submitting: false,
    error: '',
  });

  const [applyEditModal, setApplyEditModal] = useState({
    isOpen: false,
    collectionId: null,
    group: null,
    member: null,
    amount: '',
    paymentMethod: 'CASH',
    notes: '',
    adminNotes: '',
    submitting: false,
    error: '',
  });

  const loadAgentData = async ({ date = histDate, groupId = histGroup, paymentMethod = histMode } = {}) => {
    const token = localStorage.getItem('chit_token') || localStorage.getItem('token');
    if (!token) {
      setLoading(false);
      setRefreshing(false);
      return;
    }
    try {
      const collectionParams = {};
      if (date) collectionParams.date = date;
      if (groupId && groupId !== 'ALL') collectionParams.groupId = groupId;
      if (paymentMethod && paymentMethod !== 'ALL') collectionParams.paymentMethod = paymentMethod;

      const [routesRes, collRes] = await Promise.all([
        api.get('/agent/my-routes'),
        api.get('/agent/collections', { params: collectionParams }),
      ]);
      if (routesRes.data?.success && routesRes.data.data) {
        setRoutesData({
          groups: Array.isArray(routesRes.data.data.groups) ? routesRes.data.data.groups : [],
          members: Array.isArray(routesRes.data.data.members) ? routesRes.data.data.members : [],
          summary: routesRes.data.data.summary || {},
        });
      }
      if (collRes.data?.success) {
        setRecentCollections(Array.isArray(collRes.data.data) ? collRes.data.data : []);
      }
    } catch (err) {
      if (err?.response?.status !== 401) {
        setError(getFriendlyErrorMessage(err, 'Failed to load chit schemes and collections.'));
      }
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    loadAgentData();
  }, []);

  useRealtimeSync(['collections', 'groups', 'members', 'agents', 'day_closing', 'leaves', 'collection_edits'], () => {
    loadAgentData();
  });

  // Build normalized rows for all enrolled members across active schemes
  const groupMap = useMemo(() => {
    const m = new Map();
    (routesData.groups || []).forEach((g) => m.set(String(g.id), g));
    return m;
  }, [routesData.groups]);

  const allTasks = useMemo(() => {
    return (routesData.members || []).map((m, idx) => {
      const g = groupMap.get(String(m.group_id)) || {};
      const installmentAmt = Number(m.installment_amount ?? g.installment_amount ?? 0);
      const remaining = m.remaining_balance !== undefined && m.remaining_balance !== null
        ? Number(m.remaining_balance)
        : installmentAmt;
      const isPaid = Boolean(m.is_paid);
      const isPaidToAdmin = Boolean(m.is_paid_to_admin || m.task_deducted || m.collected_by_admin);
      const isCoveredByAdvance = Boolean(m.is_covered_by_advance);
      const isCollectedByOtherAgent = Boolean(m.is_collected_by_other_agent);
      const isCompleted = isPaid || isPaidToAdmin || isCoveredByAdvance || isCollectedByOtherAgent;
      const ticketNo = Number(m.ticket_number || idx + 1);

      return {
        key: `${m.group_id}-${m.member_id}`,
        groupId: m.group_id,
        memberId: m.member_id,
        ticketNo,
        memberName: m.full_name || m.customer_name || 'Member',
        phone: m.phone || '',
        groupName: g.group_name || 'Chit Scheme',
        frequency: g.frequency || m.cycle_type || 'DAILY',
        installmentAmt,
        collectedAmt: Number(m.collected_amount || 0),
        remainingAmt: remaining,
        isPaid,
        isPaidToAdmin,
        isCoveredByAdvance,
        isCollectedByOtherAgent,
        isCompleted,
        isPartial: Boolean(m.is_partial),
        statusLabel: m.status_label || (isCompleted ? 'Paid' : 'Pending'),
        note: m.today_notes || '',
        rawGroup: g,
        rawMember: m,
      };
    });
  }, [routesData.members, groupMap]);

  const filteredTasks = useMemo(() => {
    const q = taskSearch.trim().toLowerCase();
    return allTasks.filter((t) => {
      if (taskStatus === 'PENDING' && t.isCompleted) return false;
      if (taskStatus === 'COMPLETED' && !t.isCompleted) return false;
      if (taskStatus === 'ADMIN_PAID' && !t.isPaidToAdmin) return false;
      if (taskGroup !== 'ALL' && String(t.groupId) !== String(taskGroup)) return false;
      if (taskFreq !== 'ALL' && String(t.frequency).toUpperCase() !== taskFreq) return false;
      if (!q) return true;
      return (
        `#${t.ticketNo}`.includes(q) ||
        String(t.ticketNo).includes(q) ||
        t.memberName.toLowerCase().includes(q) ||
        t.phone.toLowerCase().includes(q) ||
        t.groupName.toLowerCase().includes(q)
      );
    });
  }, [allTasks, taskStatus, taskGroup, taskFreq, taskSearch]);

  const tasksPg = usePagination(filteredTasks, 12, `${taskStatus}|${taskGroup}|${taskFreq}|${taskSearch}`);

  const filteredHistory = useMemo(() => {
    const q = histSearch.trim().toLowerCase();
    return recentCollections.filter((c) => {
      if (histDate) {
        const rawDate = String(c.collection_date || c.created_at || '');
        let normalizedDate = '';
        if (/^\d{4}-\d{2}-\d{2}$/.test(rawDate)) {
          normalizedDate = rawDate;
        } else if (rawDate) {
          try {
            normalizedDate = new Date(rawDate).toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
          } catch {
            normalizedDate = rawDate.slice(0, 10);
          }
        }
        if (normalizedDate && normalizedDate !== histDate) return false;
      }
      if (histGroup !== 'ALL' && String(c.group_id) !== String(histGroup)) return false;
      if (histMode !== 'ALL' && String(c.payment_method || '').trim().toUpperCase() !== histMode) return false;
      if (!q) return true;
      return (
        String(c.member_name || '').toLowerCase().includes(q) ||
        String(c.group_name || '').toLowerCase().includes(q) ||
        String(c.receipt_number || '').toLowerCase().includes(q) ||
        String(c.notes || '').toLowerCase().includes(q)
      );
    });
  }, [recentCollections, histDate, histGroup, histMode, histSearch]);

  const histPg = usePagination(filteredHistory, 15, `${histDate}|${histGroup}|${histMode}|${histSearch}`);

  // Summary Metrics
  const todayCash = Number(routesData.summary?.todayCash || 0);
  const todayOnline = Number(routesData.summary?.todayUpi ?? routesData.summary?.todayOnline ?? 0);
  const todayTotal = Number(routesData.summary?.todayTotal || 0);
  const todayCount = Number(routesData.summary?.totalCollectionsCount || 0);
  const pendingCount = allTasks.filter((t) => !t.isCompleted).length;
  const completedCount = allTasks.length - pendingCount;

  // Record collection helpers
  const openCollectModalFor = (groupId = '', memberId = '', defaultAmt = '') => {
    const g = groupId
      ? groupMap.get(String(groupId))
      : (routesData.groups || [])[0];
    setCollectForm({
      group_id: g ? String(g.id) : '',
      member_id: memberId ? String(memberId) : '',
      amount: defaultAmt ? String(defaultAmt) : (g?.installment_amount ? String(g.installment_amount) : ''),
      collection_date: getServerYMD(),
      payment_method: 'CASH',
      payment_reference: '',
      notes: '',
    });
    setCollectError('');
    setShowCollectModal(true);
  };

  const handleGroupChange = (groupId) => {
    const g = groupMap.get(String(groupId));
    setCollectForm((prev) => ({
      ...prev,
      group_id: groupId,
      member_id: '',
      amount: g ? String(g.installment_amount || '') : prev.amount,
    }));
  };

  const handleMemberChange = (memberId) => {
    const g = groupMap.get(String(collectForm.group_id));
    const m = (routesData.members || []).find(
      (x) => String(x.member_id) === String(memberId) && String(x.group_id) === String(collectForm.group_id)
    );
    const amt = m?.remaining_balance > 0 ? m.remaining_balance : (g?.installment_amount || '');
    setCollectForm((prev) => ({
      ...prev,
      member_id: memberId,
      amount: amt ? String(amt) : prev.amount,
    }));
  };

  const modalMembers = useMemo(() => {
    if (!collectForm.group_id) return [];
    return (routesData.members || []).filter((m) => String(m.group_id) === String(collectForm.group_id));
  }, [routesData.members, collectForm.group_id]);

  const handleCollectSubmit = (e) => {
    e.preventDefault();
    setCollectError('');
    if (!collectForm.group_id || !collectForm.member_id || Number(collectForm.amount) <= 0) {
      setCollectError('Please select chit group, member, and a valid positive amount.');
      return;
    }
    setShowCollectConfirm(true);
  };

  const executeCollection = async () => {
    setSubmitting(true);
    setCollectError('');
    try {
      const res = await api.post('/agent/collections', {
        group_id: parseInt(collectForm.group_id, 10),
        member_id: parseInt(collectForm.member_id, 10),
        amount: parseFloat(collectForm.amount),
        payment_method: collectForm.payment_method,
        payment_reference: collectForm.payment_reference.trim() || null,
        collection_date: collectForm.collection_date || getServerYMD(),
        notes: collectForm.notes.trim() || null,
        allow_off_cycle: true,
        allow_advance: true,
      });

      if (res.data?.success) {
        const g = groupMap.get(String(collectForm.group_id));
        const m = (routesData.members || []).find(
          (x) => String(x.member_id) === String(collectForm.member_id)
        );
        setReceiptModal({
          ...(res.data.receipt || {}),
          amount: parseFloat(collectForm.amount),
          paymentMethod: collectForm.payment_method,
          date: collectForm.collection_date || getServerYMD(),
          groupName: g?.group_name || 'Chit Scheme',
          memberName: m?.full_name || 'Member',
          memberPhone: m?.phone || '',
          agentName: user?.full_name || 'Collection Agent',
        });
        setShowCollectConfirm(false);
        setShowCollectModal(false);
        setSuccess(`Collection of ${money(collectForm.amount)} recorded.`);
        await loadAgentData();
      }
    } catch (err) {
      setShowCollectConfirm(false);
      setCollectError(getFriendlyErrorMessage(err, 'Failed to record collection.'));
    } finally {
      setSubmitting(false);
    }
  };

  const handleSaveNote = async (e) => {
    e.preventDefault();
    if (!noteTarget) return;
    setSavingNote(true);
    try {
      await api.post('/agent/tracking/log-activity', {
        groupId: noteTarget.groupId,
        memberId: noteTarget.memberId,
        stopId: noteTarget.ticketNo,
        status: 'NOT_PAID',
        notes: noteText.trim() || 'Awaiting payment',
      });
      setNoteTarget(null);
      setNoteText('');
      setSuccess('Member remark saved.');
      await loadAgentData();
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to save remark.'));
    } finally {
      setSavingNote(false);
    }
  };

  const handleRequestEditSubmit = async (e) => {
    e.preventDefault();
    const amt = parseFloat(requestEditModal.requestedAmount);
    if (isNaN(amt) || amt <= 0) {
      setRequestEditModal((p) => ({ ...p, error: 'Enter a valid positive amount.' }));
      return;
    }
    if (!requestEditModal.reason.trim()) {
      setRequestEditModal((p) => ({ ...p, error: 'Please provide a reason.' }));
      return;
    }
    setRequestEditModal((p) => ({ ...p, submitting: true, error: '' }));
    try {
      await api.post(`/agent/collections/${requestEditModal.collectionId || 0}/request-edit`, {
        collection_id: requestEditModal.collectionId,
        group_id: requestEditModal.group?.id,
        member_id: requestEditModal.member?.member_id || requestEditModal.member?.id,
        requested_amount: amt,
        requested_payment_method: requestEditModal.requestedMethod,
        reason: requestEditModal.reason.trim(),
      });
      setRequestEditModal((p) => ({ ...p, isOpen: false, submitting: false }));
      setSuccess('Collection edit request sent for Admin approval.');
      await loadAgentData();
    } catch (err) {
      setRequestEditModal((p) => ({
        ...p,
        submitting: false,
        error: getFriendlyErrorMessage(err, 'Failed to submit edit request.'),
      }));
    }
  };

  const handleApplyEditSubmit = async (e) => {
    e.preventDefault();
    const amt = parseFloat(applyEditModal.amount);
    if (isNaN(amt) || amt <= 0) {
      setApplyEditModal((p) => ({ ...p, error: 'Enter a valid positive amount.' }));
      return;
    }
    setApplyEditModal((p) => ({ ...p, submitting: true, error: '' }));
    try {
      await api.put(`/agent/collections/${applyEditModal.collectionId}/apply-edit`, {
        amount: amt,
        payment_method: applyEditModal.paymentMethod,
        notes: applyEditModal.notes,
      });
      setApplyEditModal((p) => ({ ...p, isOpen: false, submitting: false }));
      setSuccess('Collection updated.');
      await loadAgentData();
    } catch (err) {
      setApplyEditModal((p) => ({
        ...p,
        submitting: false,
        error: getFriendlyErrorMessage(err, 'Failed to apply edit.'),
      }));
    }
  };

  return (
    <>
      {error && (
        <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>
          {error}
        </div>
      )}
      {success && (
        <div className="note" style={{ borderColor: '#cfe9dc', background: '#effaf5', color: '#16845b' }}>
          {success}
        </div>
      )}
      {routesData.holidayInfo?.isHoliday && (
        <div className="note">
          <b>{routesData.holidayInfo.title || 'Company Holiday'}</b> · Scheduled off day ({formatDate(getServerDate())}). Collections pause without penalty.
        </div>
      )}

      {/* Summary KPI Cards matching Admin Panel (3-color clean system) */}
      <div className="cards">
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>Cash Collected</small>
          <div className="metric">{loading ? '...' : money(todayCash)}</div>
        </div>
        <div className="card">
          <span className="card-scope today">Today</span>
          <small>UPI / Online</small>
          <div className="metric">{loading ? '...' : money(todayOnline)}</div>
        </div>
        <div className="card balance-highlight">
          <span className="card-scope today">Today</span>
          <small>Total Collected</small>
          <div className="metric">{loading ? '...' : money(todayTotal)}</div>
          <span className="muted">{todayCount} receipts today</span>
        </div>
        <div className="card">
          <span className="card-scope">Active</span>
          <small>Chits &amp; Members</small>
          <div className="metric">{loading ? '...' : `${routesData.groups.length} Chits`}</div>
          <span className="muted">{completedCount} paid · {pendingCount} pending</span>
        </div>
      </div>

      {/* Main Content Panel matching Admin CollectionsPage / ChitGroupsPage */}
      {activeTab === 'history' ? (
        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>My collections ({filteredHistory.length})</h3>
              <div className="muted">Recorded receipts across chit schemes</div>
            </div>
            <div className="actions">
              <button
                type="button"
                className="secondary"
                disabled={refreshing}
                onClick={() => { setRefreshing(true); loadAgentData(); }}
              >
                {refreshing ? 'Refreshing...' : 'Refresh'}
              </button>
              <button type="button" onClick={() => openCollectModalFor()}>
                + Record collection
              </button>
            </div>
          </div>

          <div className="toolbar">
            <input
              type="search"
              aria-label="Search member, chit, receipt, or note"
              value={histSearch}
              onChange={(e) => setHistSearch(e.target.value)}
              placeholder="Search member, chit, receipt, or note..."
            />
            <input
              type="date"
              aria-label="Filter history by date"
              value={histDate}
              onChange={(e) => {
                const nextDate = e.target.value;
                setHistDate(nextDate);
                loadAgentData({ date: nextDate, groupId: histGroup, paymentMethod: histMode });
              }}
              style={{ maxWidth: 165 }}
            />
            <button
              type="button"
              className={histDate === getServerYMD() ? '' : 'secondary'}
              onClick={() => {
                const todayYmd = getServerYMD();
                const nextDate = histDate === todayYmd ? '' : todayYmd;
                setHistDate(nextDate);
                loadAgentData({ date: nextDate, groupId: histGroup, paymentMethod: histMode });
              }}
            >
              {histDate === getServerYMD() ? 'All Days' : 'Today'}
            </button>
            <select
              aria-label="Filter history by chit group"
              value={histGroup}
              onChange={(e) => {
                const nextGroup = e.target.value;
                setHistGroup(nextGroup);
                loadAgentData({ date: histDate, groupId: nextGroup, paymentMethod: histMode });
              }}
            >
              <option value="ALL">All Chit Groups</option>
              {(routesData.groups || []).map((g) => (
                <option key={g.id} value={g.id}>{g.group_name}</option>
              ))}
            </select>
            <select
              aria-label="Filter history by payment mode"
              value={histMode}
              onChange={(e) => {
                const nextMode = e.target.value;
                setHistMode(nextMode);
                loadAgentData({ date: histDate, groupId: histGroup, paymentMethod: nextMode });
              }}
            >
              <option value="ALL">All Payment Modes</option>
              <option value="CASH">Cash</option>
              <option value="UPI">UPI</option>
            </select>
          </div>

          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  <th>Member</th>
                  <th>Chit</th>
                  <th>Mode</th>
                  <th>Amount</th>
                  <th>Note</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr><td colSpan={7} className="empty">Loading collections...</td></tr>
                ) : filteredHistory.length === 0 ? (
                  <tr><td colSpan={7} className="empty">No collection receipts found</td></tr>
                ) : (
                  histPg.paginatedItems.map((c) => (
                    <tr key={c.id}>
                      <td>{formatDate(c.collection_date || c.created_at)}</td>
                      <td>
                        <b>{c.member_name || 'Member'}</b>
                        {c.member_phone && <div className="muted" style={{ fontSize: 11 }}>{c.member_phone}</div>}
                      </td>
                      <td>{c.group_name || '—'}</td>
                      <td><span className="pill">{c.payment_method || 'CASH'}</span></td>
                      <td className="positive"><b>{money(c.amount)}</b></td>
                      <td>{c.notes || c.payment_reference || c.receipt_number || '—'}</td>
                      <td>
                        <div className="actions">
                          {c.member_phone && (
                            <button
                              type="button"
                              className="secondary"
                              onClick={() =>
                                setWaRecipients([
                                  {
                                    key: String(c.id),
                                    name: c.member_name || 'Member',
                                    phone: c.member_phone,
                                    message: getReceiptWhatsAppText(c),
                                  },
                                ])
                              }
                            >
                              WhatsApp
                            </button>
                          )}
                          <button
                            type="button"
                            className="secondary"
                            onClick={() =>
                              setRequestEditModal({
                                isOpen: true,
                                collectionId: c.id,
                                group: { id: c.group_id, group_name: c.group_name },
                                member: { id: c.member_id, full_name: c.member_name },
                                currentAmount: c.amount,
                                requestedAmount: String(c.amount || ''),
                                requestedMethod: (c.payment_method || 'CASH').toUpperCase(),
                                reason: '',
                                submitting: false,
                                error: '',
                              })
                            }
                          >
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

          <Pagination
            currentPage={histPg.currentPage}
            totalItems={histPg.totalItems}
            pageSize={histPg.pageSize}
            onPageChange={histPg.setCurrentPage}
            onPageSizeChange={histPg.setPageSize}
          />
        </div>
      ) : (
        <div className="panel">
          <div className="panelhead">
            <div>
              <h3>Collect &amp; Chits ({filteredTasks.length})</h3>
              <div className="muted">Record collections for any chit member</div>
            </div>
            <div className="actions">
              <button
                type="button"
                className="secondary"
                disabled={refreshing}
                onClick={() => { setRefreshing(true); loadAgentData(); }}
              >
                {refreshing ? 'Refreshing...' : 'Refresh'}
              </button>
              <button type="button" onClick={() => openCollectModalFor()} disabled={routesData.groups.length === 0}>
                + Record collection
              </button>
            </div>
          </div>

          <div className="toolbar">
            <input
              type="search"
              value={taskSearch}
              onChange={(e) => setTaskSearch(e.target.value)}
              placeholder="Search #id, member name, phone..."
            />
            <select aria-label="Filter tasks by status" value={taskStatus} onChange={(e) => setTaskStatus(e.target.value)}>
              <option value="ALL">All ({allTasks.length})</option>
              <option value="PENDING">Pending ({pendingCount})</option>
              <option value="COMPLETED">Paid ({completedCount})</option>
              <option value="ADMIN_PAID">Paid to Admin</option>
            </select>
            <select aria-label="Filter tasks by chit group" value={taskGroup} onChange={(e) => setTaskGroup(e.target.value)}>
              <option value="ALL">All Chit Groups</option>
              {(routesData.groups || []).map((g) => (
                <option key={g.id} value={g.id}>{g.group_name}</option>
              ))}
            </select>
            <select aria-label="Filter tasks by frequency" value={taskFreq} onChange={(e) => setTaskFreq(e.target.value)}>
              <option value="ALL">All Frequencies</option>
              <option value="DAILY">Daily</option>
              <option value="MONTHLY">Monthly</option>
            </select>
          </div>

          <div className="tablewrap">
            <table>
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Member</th>
                  <th>Chit</th>
                  <th>Frequency</th>
                  <th>Instalment</th>
                  <th>Status</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr><td colSpan={7} className="empty">Loading chit schemes and members...</td></tr>
                ) : filteredTasks.length === 0 ? (
                  <tr><td colSpan={7} className="empty">No matching members found</td></tr>
                ) : (
                  tasksPg.paginatedItems.map((t) => {
                    const editStatus = t.rawMember?.edit_request?.status;
                    return (
                      <tr key={t.key}>
                        <td><span className="pill">#{t.ticketNo}</span></td>
                        <td>
                          <b>{t.memberName}</b>
                          {t.phone && <div className="muted" style={{ fontSize: 11 }}>{t.phone}</div>}
                        </td>
                        <td>{t.groupName}</td>
                        <td>{t.frequency}</td>
                        <td>
                          <b>{money(t.isCompleted ? (t.collectedAmt || t.installmentAmt) : (t.remainingAmt || t.installmentAmt))}</b>
                        </td>
                        <td>
                          <span
                            className="pill"
                            style={
                              t.isCompleted
                                ? { background: '#effaf5', color: '#16845b', borderColor: '#cfe9dc' }
                                : { background: '#fff4f4', color: '#b34b52', borderColor: '#f3d5d7' }
                            }
                          >
                            {t.isCompleted ? 'Paid' : t.isPartial ? 'Partial' : 'Pending'}
                          </span>
                        </td>
                        <td>
                          <div className="actions">
                            {!t.isCompleted ? (
                              <>
                                <button
                                  type="button"
                                  onClick={() => openCollectModalFor(t.groupId, t.memberId, t.remainingAmt || t.installmentAmt)}
                                >
                                  Collect
                                </button>
                                <button
                                  type="button"
                                  className="secondary"
                                  onClick={() => { setNoteTarget(t); setNoteText(t.note === 'Awaiting today installment' ? '' : t.note); }}
                                >
                                  Note
                                </button>
                              </>
                            ) : (
                              <>
                                <button
                                  type="button"
                                  className="secondary"
                                  onClick={() =>
                                    setReceiptModal({
                                      receiptNumber: t.rawMember?.receipt_number || 'REC-ISSUED',
                                      amount: t.collectedAmt || t.installmentAmt,
                                      paymentMethod: t.rawMember?.payment_method || 'CASH',
                                      date: t.rawMember?.collection_date || getServerYMD(),
                                      groupName: t.groupName,
                                      memberName: t.memberName,
                                      memberPhone: t.phone,
                                      agentName: user?.full_name || 'Collection Agent',
                                    })
                                  }
                                >
                                  Receipt
                                </button>
                                {editStatus === 'APPROVED' ? (
                                  <button
                                    type="button"
                                    onClick={() =>
                                      setApplyEditModal({
                                        isOpen: true,
                                        collectionId: t.rawMember?.my_collection_id || t.rawMember?.collection_id,
                                        group: t.rawGroup,
                                        member: t.rawMember,
                                        amount: String(t.rawMember?.edit_request?.requested_amount || t.collectedAmt || ''),
                                        paymentMethod: t.rawMember?.edit_request?.requested_payment_method || 'CASH',
                                        notes: '',
                                        adminNotes: t.rawMember?.edit_request?.admin_notes || '',
                                        submitting: false,
                                        error: '',
                                      })
                                    }
                                  >
                                    Apply Edit
                                  </button>
                                ) : editStatus === 'PENDING' ? (
                                  <span className="pill">Edit Pending</span>
                                ) : t.isPaid && (
                                  <button
                                    type="button"
                                    className="secondary"
                                    onClick={() =>
                                      setRequestEditModal({
                                        isOpen: true,
                                        collectionId: t.rawMember?.my_collection_id || t.rawMember?.collection_id,
                                        group: t.rawGroup,
                                        member: t.rawMember,
                                        currentAmount: t.collectedAmt || t.installmentAmt,
                                        requestedAmount: '',
                                        requestedMethod: (t.rawMember?.payment_method || 'CASH').toUpperCase(),
                                        reason: '',
                                        submitting: false,
                                        error: '',
                                      })
                                    }
                                  >
                                    Edit
                                  </button>
                                )}
                              </>
                            )}
                            <button
                              type="button"
                              className="secondary"
                              onClick={() => setInfoTarget(t)}
                            >
                              View
                            </button>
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
            currentPage={tasksPg.currentPage}
            totalItems={tasksPg.totalItems}
            pageSize={tasksPg.pageSize}
            onPageChange={tasksPg.setCurrentPage}
            onPageSizeChange={tasksPg.setPageSize}
          />
        </div>
      )}

      {/* Record Collection Modal matching Admin Panel #modal .modal > .dialog */}
      {showCollectModal && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setShowCollectModal(false); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setShowCollectModal(false)}>✕</button>
              <h2>Record Collection</h2>
              {collectError && (
                <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>
                  {collectError}
                </div>
              )}
              <form onSubmit={handleCollectSubmit}>
                <div className="formgrid">
                  <div className="field">
                    <label>Chit group *</label>
                    <select aria-label="Chit group" required value={collectForm.group_id} onChange={(e) => handleGroupChange(e.target.value)}>
                      <option value="">Select chit group</option>
                      {(routesData.groups || []).map((g) => (
                        <option key={g.id} value={g.id}>{g.group_name}</option>
                      ))}
                    </select>
                  </div>

                  <div className="field">
                    <label>Member *</label>
                    <SearchableSelect
                      value={collectForm.member_id}
                      onChange={handleMemberChange}
                      options={modalMembers.map((m, idx) => ({
                        value: String(m.member_id),
                        label: `#${m.ticket_number || idx + 1} ${m.full_name}`,
                        sublabel: m.phone,
                      }))}
                      placeholder="Type member name or #id..."
                      emptyText="No members in selected chit"
                    />
                  </div>

                  <div className="field">
                    <label>Amount (₹) *</label>
                    <input
                      type="number"
                      required
                      min="1"
                      step="0.01"
                      value={collectForm.amount}
                      onChange={(e) => setCollectForm({ ...collectForm, amount: e.target.value })}
                    />
                  </div>

                  <div className="field">
                    <label>Payment mode *</label>
                    <select
                      aria-label="Payment mode"
                      value={collectForm.payment_method}
                      onChange={(e) => setCollectForm({ ...collectForm, payment_method: e.target.value })}
                    >
                      <option value="CASH">Cash</option>
                      <option value="UPI">UPI</option>
                      <option value="BANK_TRANSFER">Bank Transfer</option>
                      <option value="CHEQUE">Cheque</option>
                    </select>
                  </div>

                  <div className="field">
                    <label>Collection date *</label>
                    <input
                      type="date"
                      required
                      value={collectForm.collection_date}
                      onChange={(e) => setCollectForm({ ...collectForm, collection_date: e.target.value })}
                    />
                  </div>

                  <div className="field">
                    <label>Reference / Note</label>
                    <input
                      value={collectForm.notes}
                      onChange={(e) => setCollectForm({ ...collectForm, notes: e.target.value })}
                      placeholder="Optional note or UPI reference"
                    />
                  </div>
                </div>

                <div className="actions">
                  <button type="submit" disabled={submitting}>
                    {submitting ? 'Saving...' : 'Save collection'}
                  </button>
                  <button type="button" className="secondary" onClick={() => setShowCollectModal(false)}>
                    Cancel
                  </button>
                </div>
              </form>
            </div>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={showCollectConfirm}
        onClose={() => !submitting && setShowCollectConfirm(false)}
        onConfirm={executeCollection}
        isLoading={submitting}
        title="Confirm Collection"
        message={`Save collection of ${money(collectForm.amount)} (${collectForm.payment_method}) for ${formatDate(collectForm.collection_date)}?`}
        confirmLabel="Confirm & Save"
      />

      {/* Receipt Preview Dialog */}
      {receiptModal && (
        <div className="app-dialog-backdrop" onClick={() => setReceiptModal(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">✓</div>
              <div className="app-dialog-head-copy">
                <h3>Collection Receipt</h3>
                <div className="app-dialog-sub">{receiptModal.groupName}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setReceiptModal(null)} aria-label="Close">
                ✕
              </button>
            </div>

            <div className="app-dialog-kv">
              <div className="app-dialog-row">
                <span>Member</span>
                <b>{receiptModal.memberName}</b>
              </div>
              <div className="app-dialog-row">
                <span>Amount</span>
                <b className="positive">{money(receiptModal.amount)} ({receiptModal.paymentMethod})</b>
              </div>
              <div className="app-dialog-row">
                <span>Date</span>
                <b>{formatDate(receiptModal.date)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Receipt Ref</span>
                <b>{receiptModal.receiptNumber || '—'}</b>
              </div>
              <div className="app-dialog-row">
                <span>Collected By</span>
                <b>{receiptModal.agentName || 'Collection Agent'}</b>
              </div>
            </div>

            <div className="app-dialog-actions">
              {receiptModal.memberPhone && (
                <button
                  type="button"
                  className="wa-btn"
                  onClick={() => {
                    const r = receiptModal;
                    setReceiptModal(null);
                    setWaRecipients([
                      {
                        key: r.receiptNumber || r.memberPhone,
                        name: r.memberName || 'Member',
                        phone: r.memberPhone,
                        message: getReceiptWhatsAppText(r),
                      },
                    ]);
                  }}
                >
                  WhatsApp Receipt
                </button>
              )}
              <button type="button" className="secondary" onClick={() => setReceiptModal(null)}>
                Close
              </button>
            </div>
          </section>
        </div>
      )}

      {/* Member Info Dialog */}
      {infoTarget && (
        <div className="app-dialog-backdrop" onClick={() => setInfoTarget(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">#{infoTarget.ticketNo}</div>
              <div className="app-dialog-head-copy">
                <h3>{infoTarget.memberName}</h3>
                <div className="app-dialog-sub">{infoTarget.groupName} · {infoTarget.frequency}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setInfoTarget(null)} aria-label="Close">
                ✕
              </button>
            </div>

            <div className="app-dialog-kv">
              <div className="app-dialog-row">
                <span>Chit Group</span>
                <b>{infoTarget.groupName} ({infoTarget.frequency})</b>
              </div>
              <div className="app-dialog-row">
                <span>Phone</span>
                <b>{infoTarget.phone || '—'}</b>
              </div>
              <div className="app-dialog-row">
                <span>Instalment</span>
                <b>{money(infoTarget.installmentAmt)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Status</span>
                <span className="pill">{infoTarget.statusLabel}</span>
              </div>
              {infoTarget.rawMember?.days_covered !== undefined && (
                <div className="app-dialog-row">
                  <span>Progress</span>
                  <b>{infoTarget.rawMember.days_covered} paid · {infoTarget.rawMember.days_remaining} remaining</b>
                </div>
              )}
              {infoTarget.note && (
                <div className="app-dialog-row">
                  <span>Note</span>
                  <b>{infoTarget.note}</b>
                </div>
              )}
            </div>

            <div className="app-dialog-actions">
              {!infoTarget.isCompleted && (
                <button
                  type="button"
                  onClick={() => {
                    const t = infoTarget;
                    setInfoTarget(null);
                    openCollectModalFor(t.groupId, t.memberId, t.remainingAmt || t.installmentAmt);
                  }}
                >
                  Collect Now
                </button>
              )}
              <button type="button" className="secondary" onClick={() => setInfoTarget(null)}>
                Close
              </button>
            </div>
          </section>
        </div>
      )}

      {/* Unpaid Remark Dialog */}
      {noteTarget && (
        <div className="app-dialog-backdrop" onClick={() => setNoteTarget(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">✎</div>
              <div className="app-dialog-head-copy">
                <h3>Add Member Note</h3>
                <div className="app-dialog-sub">{noteTarget.memberName} · {noteTarget.groupName}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setNoteTarget(null)} aria-label="Close">
                ✕
              </button>
            </div>
            <form onSubmit={handleSaveNote}>
              <input
                value={noteText}
                onChange={(e) => setNoteText(e.target.value)}
                placeholder="Reason or promise date..."
                autoFocus
              />
              <div className="app-dialog-actions">
                <button type="button" className="cancel" onClick={() => setNoteTarget(null)}>
                  Cancel
                </button>
                <button type="submit" disabled={savingNote}>
                  {savingNote ? 'Saving...' : 'Save Note'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      {/* Request Edit Dialog */}
      {requestEditModal.isOpen && (
        <div className="app-dialog-backdrop" onClick={() => setRequestEditModal((p) => ({ ...p, isOpen: false }))}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">✎</div>
              <div className="app-dialog-head-copy">
                <h3>Request Collection Edit</h3>
                <div className="app-dialog-sub">{requestEditModal.member?.full_name} · Current: {money(requestEditModal.currentAmount)}</div>
              </div>
              <button
                type="button"
                className="app-dialog-close"
                onClick={() => setRequestEditModal((p) => ({ ...p, isOpen: false }))}
                aria-label="Close"
              >
                ✕
              </button>
            </div>
            {requestEditModal.error && (
              <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e', marginTop: 10 }}>
                {requestEditModal.error}
              </div>
            )}
            <form onSubmit={handleRequestEditSubmit} style={{ marginTop: 10 }}>
              <div className="field">
                <label>Requested amount (₹)</label>
                <input
                  type="number"
                  required
                  min="1"
                  step="0.01"
                  value={requestEditModal.requestedAmount}
                  onChange={(e) => setRequestEditModal((p) => ({ ...p, requestedAmount: e.target.value }))}
                />
              </div>
              <div className="field" style={{ marginTop: 10 }}>
                <label>Reason *</label>
                <input
                  required
                  value={requestEditModal.reason}
                  onChange={(e) => setRequestEditModal((p) => ({ ...p, reason: e.target.value }))}
                  placeholder="Why does this entry need correction?"
                />
              </div>
              <div className="app-dialog-actions">
                <button
                  type="button"
                  className="cancel"
                  onClick={() => setRequestEditModal((p) => ({ ...p, isOpen: false }))}
                >
                  Cancel
                </button>
                <button type="submit" disabled={requestEditModal.submitting}>
                  {requestEditModal.submitting ? 'Sending...' : 'Send Request'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      {/* Apply Approved Edit Dialog */}
      {applyEditModal.isOpen && (
        <div className="app-dialog-backdrop">
          <section className="app-dialog" role="dialog" aria-modal="true">
            <div className="app-dialog-mark">✓</div>
            <h3>Apply Approved Edit</h3>
            <div className="app-dialog-message">
              {applyEditModal.member?.full_name}
              {applyEditModal.adminNotes ? `\nAdmin note: ${applyEditModal.adminNotes}` : ''}
            </div>
            {applyEditModal.error && (
              <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e', marginTop: 10 }}>
                {applyEditModal.error}
              </div>
            )}
            <form onSubmit={handleApplyEditSubmit} style={{ marginTop: 10 }}>
              <div className="field">
                <label>Corrected amount (₹)</label>
                <input
                  type="number"
                  required
                  min="1"
                  step="0.01"
                  value={applyEditModal.amount}
                  onChange={(e) => setApplyEditModal((p) => ({ ...p, amount: e.target.value }))}
                />
              </div>
              <div className="app-dialog-actions">
                <button
                  type="button"
                  className="cancel"
                  onClick={() => setApplyEditModal((p) => ({ ...p, isOpen: false }))}
                >
                  Cancel
                </button>
                <button type="submit" disabled={applyEditModal.submitting}>
                  {applyEditModal.submitting ? 'Updating...' : 'Update Receipt'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      <WhatsAppNotifyModal
        isOpen={waRecipients.length > 0}
        onClose={() => setWaRecipients([])}
        recipients={waRecipients}
      />
    </>
  );
}
