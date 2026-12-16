import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import {
  ClipboardCheck,
  CheckCircle2,
  AlertCircle,
  Clock,
  Coins,
  Wallet,
  CreditCard,
  User,
  Filter,
  RotateCcw,
  RefreshCw,
  ChevronDown,
  ChevronUp,
  ShieldCheck,
  Send,
  Calendar,
  Layers,
  Banknote,
  Search,
  Check,
  X,
  LockOpen,
  AlertTriangle,
} from 'lucide-react';
import api from '../api/client';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Toast from '../components/Toast';
import ConfirmModal from '../components/ConfirmModal';
import { formatDate, formatDateTime } from '../utils/dateUtils';

export default function AdminDaySubmissionsPage() {
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [submittingAction, setSubmittingAction] = useState(false);
  const [error, setError] = useState('');
  const [successMsg, setSuccessMsg] = useState('');
  const [toast, setToast] = useState(null);
  const [confirmState, setConfirmState] = useState(null);

  // Submissions Data
  const [submissions, setSubmissions] = useState([]);
  const [summary, setSummary] = useState({});
  const [agentsList, setAgentsList] = useState([]);
  const [groupsList, setGroupsList] = useState([]);
  const [unsubmittedAgents, setUnsubmittedAgents] = useState([]);
  const [remindingAgentId, setRemindingAgentId] = useState(null);

  // Multi-Factor Filters
  const [filters, setFilters] = useState({
    status: 'ALL',
    agentId: 'ALL',
    groupId: 'ALL',
    date: '',
    startDate: '',
    endDate: '',
  });

  // Expanded Accordion State
  const [expandedId, setExpandedId] = useState(null);

  // Verification Form State per submission
  const [verifyForms, setVerifyForms] = useState({});

  const loadSubmissions = async (isManual = false) => {
    try {
      if (isManual) setRefreshing(true);
      else setLoading(true);
      setError('');

      const params = {};
      if (filters.status && filters.status !== 'ALL') params.status = filters.status;
      if (filters.agentId && filters.agentId !== 'ALL') params.agentId = filters.agentId;
      if (filters.groupId && filters.groupId !== 'ALL') params.groupId = filters.groupId;
      if (filters.date) params.date = filters.date;
      if (filters.startDate) params.startDate = filters.startDate;
      if (filters.endDate) params.endDate = filters.endDate;

      const [res, agentsRes, groupsRes] = await Promise.all([
        api.get('/admin/day-submissions', { params }),
        api.get('/admin/agents?role=COLLECTION_AGENT'),
        api.get('/admin/groups'),
      ]);

      if (res.data?.success) {
        setSubmissions(res.data.data?.submissions || []);
        setSummary(res.data.data?.summary || {});
        setUnsubmittedAgents(res.data.data?.unsubmittedAgents || []);
      }
      setAgentsList(agentsRes.data?.data || []);
      setGroupsList(groupsRes.data?.data || []);
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load agent day submissions.'));
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    loadSubmissions();
  }, [filters]);

  useRealtimeSync(['day_closing', 'collections'], () => {
    loadSubmissions(true);
  });

  const executeUnlockSubmission = async (id) => {
    try {
      setSubmittingAction(true);
      setError('');
      const res = await api.post(`/admin/day-submissions/${id}/unlock`);
      if (res.data?.success) {
        const msg = res.data.message || 'Day shift unlocked. Agent can now record additional collections.';
        setSuccessMsg(msg);
        setToast({
          title: 'Day Shift Unlocked',
          message: msg,
          type: 'success',
        });
        setConfirmState(null);
        await loadSubmissions(true);
      }
    } catch (err) {
      setConfirmState(null);
      setError(getFriendlyErrorMessage(err, 'Failed to unlock submission.'));
    } finally {
      setSubmittingAction(false);
    }
  };

  const handleUnlockSubmission = (id) => {
    setConfirmState({
      type: 'unlock',
      id,
      title: 'Unlock Day Shift?',
      message: 'This agent will be allowed to record additional collections and re-submit for this date.',
      confirmLabel: 'Unlock Day Shift',
      variant: 'warning',
      icon: LockOpen,
    });
  };

  const handleRemindAgent = async (agentId, workDate) => {
    try {
      setRemindingAgentId(agentId);
      const res = await api.post('/admin/day-submissions/remind', { agentId, workDate });
      if (res.data?.success) {
        setSuccessMsg(res.data.message || 'Reminder sent to agent successfully.');
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Could not send reminder.'));
    } finally {
      setRemindingAgentId(null);
    }
  };

  const executeConfirmedAction = async (sub, actionStatus) => {
    const form = verifyForms[sub.id] || {
      cash: sub.cash_collected,
      upi: sub.upi_collected,
      notes: '',
    };

    try {
      setSubmittingAction(true);
      setError('');
      setSuccessMsg('');

      const res = await api.post(`/admin/day-submissions/${sub.id}/approve`, {
        status: actionStatus,
        verified_cash_amount: form.cash !== undefined ? form.cash : sub.cash_collected,
        verified_upi_amount: form.upi !== undefined ? form.upi : sub.upi_collected,
        admin_notes: form.notes || '',
      });

      if (res.data?.success) {
        setConfirmState(null);
        setToast({
          title: actionStatus === 'APPROVED' ? 'Shift Approved & Closed' : 'Cash Discrepancy Flagged',
          message:
            actionStatus === 'APPROVED'
              ? `Day shift for ${sub.agent_name} verified and closed successfully.`
              : `Cash discrepancy flagged for ${sub.agent_name}. Status recorded.`,
          type: actionStatus === 'APPROVED' ? 'success' : 'error',
        });
        setSuccessMsg(res.data.message || `Day submission ${actionStatus.toLowerCase()} successfully.`);
        await loadSubmissions(true);
      }
    } catch (err) {
      setConfirmState(null);
      const errText = getFriendlyErrorMessage(err, 'Failed to update day submission.');
      setError(errText);
      setToast({
        title: 'Action Failed',
        message: errText,
        type: 'error',
      });
    } finally {
      setSubmittingAction(false);
    }
  };

  const handleAction = (sub, actionStatus) => {
    const form = verifyForms[sub.id] || {
      cash: sub.cash_collected,
      upi: sub.upi_collected,
      notes: '',
    };
    const isApprove = actionStatus === 'APPROVED';
    const verifiedCash = Number(form.cash ?? sub.cash_collected ?? 0).toLocaleString('en-IN');
    const verifiedUpi = Number(form.upi ?? sub.upi_collected ?? 0).toLocaleString('en-IN');

    setConfirmState({
      type: 'action',
      sub,
      actionStatus,
      title: isApprove ? 'Approve & Close Day Shift?' : 'Flag Cash Discrepancy?',
      message: isApprove
        ? `Confirm physical cash and digital verification for ${sub.agent_name} on ${formatDate(sub.work_date)}.`
        : `Flag a cash discrepancy for ${sub.agent_name} on ${formatDate(sub.work_date)}?`,
      subtext: isApprove
        ? `Verified Cash Count: ₹${verifiedCash} · Verified UPI: ₹${verifiedUpi}`
        : `Discrepancy Note: ${form.notes || 'No note provided'}`,
      confirmLabel: isApprove ? 'Approve & Close Shift' : 'Flag Discrepancy',
      variant: isApprove ? 'success' : 'danger',
      icon: isApprove ? CheckCircle2 : AlertTriangle,
    });
  };

  const resetFilters = () => {
    setFilters({
      status: 'ALL',
      agentId: 'ALL',
      groupId: 'ALL',
      date: '',
      startDate: '',
      endDate: '',
    });
  };

  return (
    <div className="space-y-6  pb-16 font-sans">
      {/* Floating Toast Notification */}
      {toast && <Toast {...toast} onClose={() => setToast(null)} />}
      {/* Page Header */}
      <header className="rounded-2xl bg-white border border-[#e6eaf0] p-4 sm:p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <div className="p-2.5 rounded-xl bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb]">
            <ClipboardCheck className="w-5 h-5" />
          </div>
          <div>
            <h1 className="text-lg sm:text-xl font-extrabold text-[#18243a]">
              Day Closings
            </h1>
            <p className="text-xs text-[#5b667a] mt-0.5">
              Review agent shift submissions and cash handovers.
            </p>
          </div>
        </div>

        <button
          type="button"
          onClick={() => loadSubmissions(true)}
          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-2xl bg-slate-100 dark:bg-slate-800 hover:bg-slate-200 dark:hover:bg-slate-700 text-slate-700 dark:text-slate-200 text-xs font-bold transition-all cursor-pointer shadow-xs"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${refreshing ? 'animate-spin' : ''}`} />
          <span>Refresh Queue</span>
        </button>
      </header>

      {/* Multi-Factor Filter Bar */}
      <section className="p-5 rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-sm space-y-4">
        <div className="flex items-center justify-between flex-wrap gap-2 border-b border-slate-100 dark:border-slate-800 pb-3">
          <div className="flex items-center gap-2 text-xs font-black uppercase tracking-wider text-slate-700 dark:text-slate-300 font-heading">
            <Filter className="w-4 h-4 text-amber-600" />
            <span>Multi-Factor Review Filters</span>
          </div>
          <button
            type="button"
            onClick={resetFilters}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-bold text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
          >
            <RotateCcw className="w-3.5 h-3.5" />
            <span>Reset Filters</span>
          </button>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3 text-xs">
          {/* Status Filter */}
          <div>
            <label className="block text-[11px] font-bold text-slate-500 dark:text-slate-400 mb-1">
              Submission Status
            </label>
            <select
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value }))}
              className="w-full rounded-xl border border-slate-200 dark:border-slate-700 p-2.5 font-bold bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
            >
              <option value="ALL">All Statuses ({submissions.length})</option>
              <option value="PENDING_APPROVAL">Pending Verification (Amber)</option>
              <option value="APPROVED">Approved & Closed (Green)</option>
              <option value="REJECTED_DISCREPANCY">Discrepancy Flagged (Red)</option>
            </select>
          </div>

          {/* Agent Filter */}
          <div>
            <label className="block text-[11px] font-bold text-slate-500 dark:text-slate-400 mb-1">
              Field Agent
            </label>
            <select
              value={filters.agentId}
              onChange={(e) => setFilters((f) => ({ ...f, agentId: e.target.value }))}
              className="w-full rounded-xl border border-slate-200 dark:border-slate-700 p-2.5 font-bold bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
            >
              <option value="ALL">All Field Agents</option>
              {agentsList.map((a) => (
                <option key={a.id} value={a.id}>
                  {a.full_name} · @{a.username}
                </option>
              ))}
            </select>
          </div>

          {/* Chit Scheme Route */}
          <div>
            <label className="block text-[11px] font-bold text-slate-500 dark:text-slate-400 mb-1">
              Chit Scheme
            </label>
            <select
              value={filters.groupId}
              onChange={(e) => setFilters((f) => ({ ...f, groupId: e.target.value }))}
              className="w-full rounded-xl border border-slate-200 dark:border-slate-700 p-2.5 font-bold bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
            >
              <option value="ALL">All Chit Schemes</option>
              {groupsList.map((g) => (
                <option key={g.id} value={g.id}>
                  {g.group_name}
                </option>
              ))}
            </select>
          </div>

          {/* Shift Date */}
          <div>
            <label className="block text-[11px] font-bold text-slate-500 dark:text-slate-400 mb-1">
              Shift Date
            </label>
            <input
              type="date"
              value={filters.date}
              onChange={(e) => setFilters((f) => ({ ...f, date: e.target.value }))}
              className="w-full rounded-xl border border-slate-200 dark:border-slate-700 p-2.5 font-bold bg-slate-50 dark:bg-slate-800 text-slate-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-amber-500"
            />
          </div>
        </div>
      </section>

      {/* Status Notice Alerts */}
      {error && (
        <div className="p-4 rounded-2xl bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-900 text-rose-800 dark:text-rose-200 text-sm font-semibold flex items-center justify-between gap-3 shadow-xs">
          <div className="flex items-center gap-2">
            <AlertCircle className="w-5 h-5 shrink-0 text-rose-600" />
            <span>{error}</span>
          </div>
          <button
            type="button"
            onClick={() => setError('')}
            className="p-1 rounded-lg hover:bg-rose-100 dark:hover:bg-rose-900 text-xs font-bold"
          >
            ✕
          </button>
        </div>
      )}

      {successMsg && (
        <div className="p-4 rounded-2xl bg-emerald-50 dark:bg-emerald-950/40 border border-emerald-200 dark:border-emerald-900 text-emerald-800 dark:text-emerald-200 text-sm font-semibold flex items-center justify-between gap-3 shadow-xs">
          <div className="flex items-center gap-2">
            <CheckCircle2 className="w-5 h-5 shrink-0 text-emerald-600" />
            <span>{successMsg}</span>
          </div>
          <button
            type="button"
            onClick={() => setSuccessMsg('')}
            className="p-1 rounded-lg hover:bg-emerald-100 dark:hover:bg-emerald-900 text-xs font-bold"
          >
            ✕
          </button>
        </div>
      )}

      {/* Summary KPI Cards (3-Color Palette) */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3.5">
        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0] space-y-1">
          <div className="flex items-center justify-between text-[#5b667a]">
            <span className="text-xs font-bold uppercase tracking-wider">Pending Approvals</span>
            <Clock className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="text-2xl font-extrabold text-[#2463c7]">
            {summary.pendingCount || 0} Shifts
          </div>
          <p className="text-xs text-[#748096] font-mono">
            Awaiting verification
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0] space-y-1">
          <div className="flex items-center justify-between text-[#5b667a]">
            <span className="text-xs font-bold uppercase tracking-wider">Cash to Count</span>
            <Wallet className="w-4 h-4 text-[#16845b]" />
          </div>
          <div className="text-2xl font-extrabold text-[#16845b]">
            ₹{Number(summary.pendingTotalCash || 0).toLocaleString('en-IN')}
          </div>
          <p className="text-xs text-[#748096] font-mono">
            Physical cash handover
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0] space-y-1">
          <div className="flex items-center justify-between text-[#5b667a]">
            <span className="text-xs font-bold uppercase tracking-wider">Pending UPI</span>
            <CreditCard className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a]">
            ₹{Number(summary.pendingTotalUpi || 0).toLocaleString('en-IN')}
          </div>
          <p className="text-xs text-[#748096] font-mono">
            Direct to bank
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0] space-y-1">
          <div className="flex items-center justify-between text-[#5b667a]">
            <span className="text-xs font-bold uppercase tracking-wider">Approved Closed</span>
            <ShieldCheck className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a]">
            {summary.approvedCount || 0} Shifts
          </div>
          <p className="text-xs text-[#748096] font-mono">
            ₹{Number(summary.approvedTotalAmount || 0).toLocaleString('en-IN')} closed
          </p>
        </div>
      </div>

      {/* Submissions Roster */}
      <section className="space-y-4">
        {loading ? (
          <div className="p-12 text-center text-xs text-slate-400 bg-white dark:bg-slate-900 rounded-3xl border border-slate-200 dark:border-slate-800 flex flex-col items-center gap-3">
            <RefreshCw className="w-8 h-8 animate-spin text-amber-600" />
            <p>Loading agent day submissions from database...</p>
          </div>
        ) : submissions.length === 0 ? (
          <div className="p-12 text-center text-xs text-slate-400 bg-white dark:bg-slate-900 rounded-3xl border border-dashed border-slate-200 dark:border-slate-800">
            No agent day submissions found matching the selected filters.
          </div>
        ) : (
          submissions.map((sub) => {
            const isExpanded = expandedId === sub.id;
            const details = sub.details || {};
            const breakdown = details.chitBreakdown || [];
            const graphs = details.graphsAnalyses || {};
            const isPending = sub.status === 'PENDING_APPROVAL';
            const isApproved = sub.status === 'APPROVED';
            const isDiscrepancy = sub.status === 'REJECTED_DISCREPANCY';

            const form = verifyForms[sub.id] || {
              cash: sub.verified_cash_amount !== null ? sub.verified_cash_amount : sub.cash_collected,
              upi: sub.verified_upi_amount !== null ? sub.verified_upi_amount : sub.upi_collected,
              notes: sub.admin_notes || '',
            };

            return (
              <article
                key={sub.id}
                className="rounded-3xl border border-[#e6eaf0] transition-all overflow-hidden bg-white shadow-sm"
              >
                {/* Header Summary Bar */}
                <div
                  onClick={() => setExpandedId(isExpanded ? null : sub.id)}
                  className="p-5 sm:p-6 flex flex-col lg:flex-row lg:items-center justify-between gap-4 cursor-pointer select-none bg-[#f8f9fb]"
                >
                  <div className="flex items-start sm:items-center gap-4">
                    <div className="w-12 h-12 rounded-2xl bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] flex items-center justify-center font-black text-lg shrink-0">
                      {sub.agent_name?.charAt(0) || 'A'}
                    </div>

                    <div>
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-extrabold text-base text-[#18243a] font-heading">
                          {sub.agent_name}
                        </span>
                        <span className="text-xs text-slate-400 font-mono">
                          (@{sub.agent_username})
                        </span>
                        <span
                          className={`px-2.5 py-0.5 rounded-full text-[11px] font-black uppercase tracking-wider border ${
                            isApproved
                              ? 'bg-[#effaf5] text-[#16845b] border-[#cdebd9]'
                              : isPending
                              ? 'bg-[#edf3ff] text-[#2463c7] border-[#cfe0fb]'
                              : 'bg-[#fdf2f2] text-[#c34848] border-[#f5d0d0]'
                          }`}
                        >
                          {isApproved ? 'Approved & Closed' : isPending ? 'Pending Verification' : 'Discrepancy Flagged'}
                        </span>
                        {(() => {
                          const shiftNum = sub.details?.shiftNumber || (sub.details?.isAdditionalShift ? 2 : 1);
                          const isAdditional = Boolean(sub.details?.isAdditionalShift || shiftNum > 1);
                          return (
                            <span
                              className={`px-2 py-0.5 rounded-full text-[10px] font-black uppercase font-mono tracking-wider border ${
                                isAdditional
                                  ? 'bg-[#edf3ff] text-[#2463c7] border-[#cfe0fb]'
                                  : 'bg-slate-100 text-slate-700 border-slate-200'
                              }`}
                            >
                              Shift #{shiftNum} {isAdditional ? '· Additional Assignment' : ''}
                            </span>
                          );
                        })()}
                      </div>

                      <div className="flex items-center gap-3 text-xs text-slate-500 mt-1 flex-wrap">
                        <span className="flex items-center gap-1 font-mono">
                          <Calendar className="w-3.5 h-3.5 text-slate-400" />
                          <span>Shift Date: {formatDate(sub.work_date)}</span>
                        </span>
                        <span>·</span>
                        <span className="font-mono">
                          Submitted: {sub.submitted_at ? formatDateTime(sub.submitted_at) : 'N/A'}
                        </span>
                        {isApproved && sub.approved_by_name && (
                          <>
                            <span>·</span>
                            <span className="text-[#16845b] font-bold">
                              Closed by: {sub.approved_by_name}
                            </span>
                          </>
                        )}
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center gap-6 justify-between lg:justify-end">
                    <div className="text-right">
                      <span className="text-[11px] text-slate-400 font-bold uppercase tracking-wider block font-heading">
                        Physical Cash
                      </span>
                      <span className="text-lg font-black text-[#18243a] font-heading">
                        ₹{Number(sub.cash_collected).toLocaleString('en-IN')}
                      </span>
                    </div>

                    <div className="text-right">
                      <span className="text-[11px] text-slate-400 font-bold uppercase tracking-wider block font-heading">
                        Online / UPI
                      </span>
                      <span className="text-lg font-black text-[#2463c7] font-heading">
                        ₹{Number(sub.upi_collected).toLocaleString('en-IN')}
                      </span>
                    </div>

                    <div className="text-right">
                      <span className="text-[11px] text-slate-400 font-bold uppercase tracking-wider block font-heading">
                        Total Inflow
                      </span>
                      <span className="text-lg font-black text-[#18243a] font-heading">
                        ₹{Number(sub.total_collected).toLocaleString('en-IN')}
                      </span>
                    </div>

                    <div className="p-2 rounded-xl bg-white border border-[#e6eaf0] text-slate-600">
                      {isExpanded ? <ChevronUp className="w-4 h-4" /> : <ChevronDown className="w-4 h-4" />}
                    </div>
                  </div>
                </div>

                {/* Expanded Details: Breakdowns, Graphs & Cash Counting Form */}
                {isExpanded && (
                  <div className="p-6 border-t border-[#e6eaf0] space-y-6">
                    {/* Collection Summary & Activity */}
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                      <div className="p-4 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-2">
                        <span className="text-xs font-bold text-slate-500 uppercase tracking-wider block font-heading">
                          Shift Collection Breakdown
                        </span>
                        <div className="flex justify-between text-xs text-slate-600 font-mono">
                          <span>Regular Inflow:</span>
                          <strong className="text-[#16845b]">
                            ₹{Number(graphs.totalNormalCollected !== undefined ? graphs.totalNormalCollected : (Number(sub.total_collected || 0) - Number(graphs.totalAdvanceCollected || 0))).toLocaleString('en-IN')}
                          </strong>
                        </div>
                        {Number(graphs.totalAdvanceCollected || 0) > 0 && (
                          <div className="flex justify-between text-[11px] text-[#2463c7] font-semibold pt-1 border-t border-[#e6eaf0]">
                            <span>Advance / Multi-Date:</span>
                            <span>+ ₹{Number(graphs.totalAdvanceCollected).toLocaleString('en-IN')}</span>
                          </div>
                        )}
                      </div>

                      <div className="p-4 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-2">
                        <span className="text-xs font-bold text-slate-500 uppercase tracking-wider block font-heading">
                          Receipts & Subscribers
                        </span>
                        {(() => {
                          const adminPaidTotalStops = breakdown.reduce((sum, chit) => {
                            const adminCount = chit.paidMembers?.filter((m) => Boolean(
                              m.completedByAdmin || (m.statusLabel && m.statusLabel.includes('Admin')) || (m.completedBy && m.completedBy.toLowerCase().includes('admin'))
                            )).length || Number(chit.adminPaidSubscribersCount || 0);
                            return sum + adminCount;
                          }, 0);
                          const agentStopsVisited = Math.max(0, sub.total_stops_visited - adminPaidTotalStops);
                          return (
                            <>
                              <div className="text-lg font-black text-[#18243a] font-heading">
                                {sub.total_receipts} Receipts · {agentStopsVisited} Subscribers
                              </div>
                              <span className="text-[11px] text-slate-500">
                                Official receipts issued by agent
                                {adminPaidTotalStops > 0 && (
                                  <span className="text-[#2463c7] font-semibold ml-1">
                                    ({adminPaidTotalStops} at Office)
                                  </span>
                                )}
                              </span>
                            </>
                          );
                        })()}
                      </div>

                      <div className="p-4 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-100 dark:border-slate-800 space-y-1">
                        <span className="text-xs font-bold text-slate-500 uppercase tracking-wider block font-heading">
                          Agent Remarks:
                        </span>
                        <p className="text-xs text-slate-700 dark:text-slate-300 italic">
                          {sub.agent_notes || 'No notes submitted by agent.'}
                        </p>
                      </div>
                    </div>

                    {/* Chit Schemes Breakdown */}
                    {breakdown.length > 0 && (
                      <div className="space-y-3">
                        <h3 className="text-xs font-extrabold uppercase tracking-wider text-slate-700 dark:text-slate-300 font-heading">
                          Chit Scheme Route Breakdown ({breakdown.length} Schemes)
                        </h3>

                        <div className="grid md:grid-cols-2 gap-3">
                          {breakdown.map((chit, cIdx) => {
                            const adminMembers = (chit.paidMembers || []).filter((m) => Boolean(
                              m.completedByAdmin || (m.statusLabel && m.statusLabel.includes('Admin')) || (m.completedBy && m.completedBy.toLowerCase().includes('admin'))
                            ));
                            const derivedAdminAmt = adminMembers.reduce((sum, m) => sum + Number(m.adminAmount || (m.completedByAdmin && !m.agentAmount ? m.amount : 0) || 0), 0);
                            const adminAmt = Number(chit.adminCollected || 0) > 0 ? Number(chit.adminCollected) : derivedAdminAmt;
                            const adminPaidCount = adminMembers.length || Number(chit.adminPaidSubscribersCount || 0);
                            const agentPaidCount = Math.max(0, (chit.paidMembers?.length || 0) - adminPaidCount);

                            const adminUpiAmt = adminMembers
                              .filter((m) => (m.paymentMethod || '').toUpperCase() !== 'CASH')
                              .reduce((sum, m) => sum + Number(m.adminAmount || m.amount || 0), 0);
                            const adminCashAmt = adminMembers
                              .filter((m) => (m.paymentMethod || '').toUpperCase() === 'CASH')
                              .reduce((sum, m) => sum + Number(m.adminAmount || m.amount || 0), 0);

                            const agentUpiAmt = chit.agentUpiCollected != null
                              ? Number(chit.agentUpiCollected)
                              : Math.max(0, Number(chit.upiCollected || 0) - adminUpiAmt);
                            const agentCashAmt = chit.agentCashCollected != null
                              ? Number(chit.agentCashCollected)
                              : Math.max(0, Number(chit.cashCollected || 0) - adminCashAmt);
                            const agentCollAmt = chit.agentCollected != null
                              ? Number(chit.agentCollected)
                              : (agentCashAmt + agentUpiAmt);

                            return (
                              <div
                                key={cIdx}
                                className="p-3.5 rounded-2xl border border-slate-200 dark:border-slate-700 bg-slate-50/60 dark:bg-slate-800/40 text-xs space-y-2"
                              >
                                <div className="flex items-center justify-between">
                                  <span className="font-extrabold text-slate-900 dark:text-white font-heading">
                                    {chit.groupName} ({chit.groupCode})
                                  </span>
                                  <span className="font-bold text-emerald-600 dark:text-emerald-400 font-heading">
                                    ₹{agentCollAmt.toLocaleString('en-IN')}
                                  </span>
                                </div>

                                <div className="flex justify-between text-[11px] text-slate-500 font-mono">
                                  <span>Agent Cash: ₹{agentCashAmt.toLocaleString('en-IN')}</span>
                                  <span>UPI: ₹{agentUpiAmt.toLocaleString('en-IN')}</span>
                                  <span>Dues: ₹{Number(chit.pendingAmount || 0).toLocaleString('en-IN')}</span>
                                </div>

                                {Number(chit.advanceCollection || 0) > 0 && (
                                  <div className="text-[11px] font-bold text-teal-700 dark:text-teal-300 bg-teal-50 dark:bg-teal-950/40 px-2 py-1 rounded-lg border border-teal-200 dark:border-teal-800">
                                    ⚡ Advance / Multi-Date Collected: ₹{Number(chit.advanceCollection).toLocaleString('en-IN')}
                                  </div>
                                )}

                                {adminAmt > 0 && (
                                  <div className="text-[11px] font-semibold text-[#2463c7] bg-[#edf3ff] px-2 py-1 rounded-lg border border-[#cfe0fb]">
                                    Paid by Admin, not by Agent: ₹{adminAmt.toLocaleString('en-IN')}
                                  </div>
                                )}

                                <div className="text-[11px] text-slate-500">
                                  Paid members: <strong>{agentPaidCount} by Agent</strong>
                                  {adminPaidCount > 0 && (
                                    <span className="text-[#2463c7] font-semibold"> (+ {adminPaidCount} paid to Admin)</span>
                                  )}
                                  {' '}· Pending: <strong>{chit.unpaidMembers?.length || 0}</strong>
                                </div>

                                {chit.paidMembers?.some((m) => Number(m.advanceAmount || 0) > 0) && (
                                  <div className="pt-1.5 border-t border-[#e6eaf0] space-y-1">
                                    <div className="text-[10px] font-black uppercase tracking-wider text-[#2463c7]">
                                      Subscribers with Advance:
                                    </div>
                                    {chit.paidMembers
                                      .filter((m) => Number(m.advanceAmount || 0) > 0)
                                      .map((advM, advIdx) => (
                                        <div key={advIdx} className="flex items-center justify-between text-[11px] bg-[#edf3ff] px-2 py-1 rounded-lg border border-[#cfe0fb] font-mono">
                                          <span className="font-bold text-[#18243a]">
                                            {advM.memberName} (#{advM.ticketNumber})
                                          </span>
                                          <span className="text-[#2463c7] font-extrabold">
                                            ₹{Number(advM.amount).toLocaleString('en-IN')} (₹{Number(advM.advanceAmount).toLocaleString('en-IN')} Adv)
                                          </span>
                                        </div>
                                      ))}
                                  </div>
                                )}
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    )}

                    {/* Cash Counting & Verification Action Box */}
                    {isApproved ? (
                      <div className="p-5 rounded-2xl bg-[#effaf5] border border-[#cdebd9] flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                        <div className="flex items-start gap-3">
                          <div className="w-10 h-10 rounded-xl bg-white text-[#16845b] border border-[#cdebd9] flex items-center justify-center shrink-0">
                            <Check className="w-5 h-5 text-[#16845b]" />
                          </div>
                          <div className="space-y-1">
                            <div className="flex items-center gap-2 flex-wrap">
                              <span className="font-extrabold text-sm text-[#18243a] font-heading">
                                Day Shift Formally Approved & Closed
                              </span>
                              <span className="text-xs text-[#16845b] font-medium">
                                (Closed by {sub.approved_by_name || 'Admin'}{sub.approved_at ? ` on ${formatDateTime(sub.approved_at)}` : ''})
                              </span>
                            </div>
                            <div className="flex items-center gap-3 text-xs font-semibold text-slate-700 flex-wrap">
                              <span>Verified Cash: <strong className="text-[#16845b] font-mono">₹{Number(sub.verified_cash_amount ?? sub.cash_collected).toLocaleString('en-IN')}</strong></span>
                              <span>·</span>
                              <span>Verified UPI: <strong className="text-[#2463c7] font-mono">₹{Number(sub.verified_upi_amount ?? sub.upi_collected).toLocaleString('en-IN')}</strong></span>
                              {sub.admin_notes && (
                                <span className="text-slate-500 italic block w-full mt-0.5">Admin Note: "{sub.admin_notes}"</span>
                              )}
                            </div>
                          </div>
                        </div>

                        <button
                          type="button"
                          disabled={submittingAction}
                          onClick={() => handleUnlockSubmission(sub.id)}
                          className="px-4 py-2.5 rounded-xl bg-white hover:bg-slate-50 text-[#18243a] border border-[#dce3ed] font-bold text-xs flex items-center gap-1.5 transition-colors cursor-pointer shrink-0 shadow-xs"
                          title="Unlock shift so agent can modify collections and re-submit"
                        >
                          <LockOpen className="w-4 h-4 text-[#2463c7]" />
                          <span>Unlock Day Shift</span>
                        </button>
                      </div>
                    ) : (
                      <div className="p-5 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-4">
                        <div className="flex items-center justify-between gap-2 flex-wrap">
                          <div className="flex items-center gap-2">
                            <Banknote className="w-5 h-5 text-[#2463c7]" />
                            <h4 className="font-extrabold text-sm text-[#18243a] font-heading">
                              Physical Cash Counting & Verification Actions
                            </h4>
                          </div>
                          {(() => {
                            const shiftNum = sub.details?.shiftNumber || (sub.details?.isAdditionalShift ? 2 : 1);
                            return (
                              <span className="px-2.5 py-0.5 rounded-full text-[10px] font-black uppercase font-mono bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb]">
                                Shift #{shiftNum} Handover
                              </span>
                            );
                          })()}
                        </div>

                        {/* Multi-Shift Combined Breakdown when Shift 1 was already approved */}
                        {(() => {
                          const shiftNum = sub.details?.shiftNumber || (sub.details?.isAdditionalShift ? 2 : 1);
                          const prevApprovedCash = Number(sub.details?.summary?.previouslyApprovedCash || 0);
                          const isAdditional = Boolean(sub.details?.isAdditionalShift || prevApprovedCash > 0 || shiftNum > 1);
                          if (!isAdditional && prevApprovedCash <= 0) return null;

                          const totalCombinedCash = prevApprovedCash + Number(sub.cash_collected || 0);

                          return (
                            <div className="p-3.5 rounded-xl bg-[#edf3ff] border border-[#cfe0fb] text-xs space-y-2">
                              <div className="flex items-center justify-between text-[#18243a] font-semibold">
                                <span className="flex items-center gap-1.5">
                                  <ShieldCheck className="w-3.5 h-3.5 text-[#16845b]" />
                                  <span>Shift #1 Approved Cash (Verified & Closed):</span>
                                </span>
                                <span className="font-mono font-bold text-[#16845b]">
                                  ₹{prevApprovedCash.toLocaleString('en-IN')}
                                </span>
                              </div>

                              <div className="flex items-center justify-between text-[#18243a] font-bold">
                                <span className="flex items-center gap-1.5">
                                  <Coins className="w-3.5 h-3.5 text-[#2463c7]" />
                                  <span>Shift #{shiftNum} Cash to Count (This Handover):</span>
                                </span>
                                <span className="font-mono font-black text-[#2463c7] text-sm">
                                  ₹{Number(sub.cash_collected).toLocaleString('en-IN')}
                                </span>
                              </div>

                              <div className="pt-2 border-t border-[#cfe0fb] flex items-center justify-between text-[#18243a] font-extrabold text-xs sm:text-sm">
                                <span>Total Combined Day Cash (Shift 1 + Shift #{shiftNum}):</span>
                                <span className="font-mono text-base font-black text-[#2463c7]">
                                  ₹{totalCombinedCash.toLocaleString('en-IN')}
                                </span>
                              </div>
                            </div>
                          );
                        })()}

                        <div className="grid sm:grid-cols-2 gap-4 text-xs">
                          <div>
                            <label className="block font-bold text-[#18243a] mb-1">
                              Counted Physical Cash (₹) *
                            </label>
                            <input
                              type="number"
                              value={form.cash}
                              onChange={(e) =>
                                setVerifyForms((vf) => ({
                                  ...vf,
                                  [sub.id]: { ...form, cash: parseFloat(e.target.value) || 0 },
                                }))
                              }
                              className="w-full rounded-xl border border-[#dce3ed] p-2.5 font-bold font-mono bg-white text-[#18243a] focus:outline-none focus:ring-2 focus:ring-[#2463c7]"
                            />
                            <span className="text-[10px] text-slate-500 mt-1 block">
                              Reported by agent: ₹{Number(sub.cash_collected).toLocaleString('en-IN')}
                            </span>
                          </div>

                          <div>
                            <label className="block font-bold text-[#18243a] mb-1">
                              Verified UPI / Digital Amount (₹) *
                            </label>
                            <input
                              type="number"
                              value={form.upi}
                              onChange={(e) =>
                                setVerifyForms((vf) => ({
                                  ...vf,
                                  [sub.id]: { ...form, upi: parseFloat(e.target.value) || 0 },
                                }))
                              }
                              className="w-full rounded-xl border border-[#dce3ed] p-2.5 font-bold font-mono bg-white text-[#18243a] focus:outline-none focus:ring-2 focus:ring-[#2463c7]"
                            />
                            <span className="text-[10px] text-[#2463c7] mt-1 block">
                              Bank Statement match: ₹{Number(sub.upi_collected).toLocaleString('en-IN')}
                            </span>
                          </div>
                        </div>

                        <div>
                          <label className="block text-xs font-bold text-[#18243a] mb-1">
                            Admin Verification Notes (Optional / Required if Discrepancy)
                          </label>
                          <input
                            type="text"
                            value={form.notes}
                            onChange={(e) =>
                              setVerifyForms((vf) => ({
                                ...vf,
                                [sub.id]: { ...form, notes: e.target.value },
                              }))
                            }
                            placeholder="Note down currency denominations, safe deposit receipt, or discrepancy details..."
                            className="w-full rounded-xl border border-[#dce3ed] p-2.5 text-xs bg-white text-[#18243a] focus:outline-none focus:ring-2 focus:ring-[#2463c7]"
                          />
                        </div>

                        <div className="flex items-center justify-end gap-3 pt-2 flex-wrap">
                          <button
                            type="button"
                            disabled={submittingAction}
                            onClick={() => handleAction(sub, 'REJECTED_DISCREPANCY')}
                            className="px-4 py-2.5 rounded-xl bg-white hover:bg-[#fdf2f2] text-[#c34848] border border-[#f5d0d0] font-bold text-xs flex items-center gap-1.5 transition-colors cursor-pointer"
                          >
                            <X className="w-4 h-4" />
                            <span>Flag Cash Discrepancy</span>
                          </button>

                          <button
                            type="button"
                            disabled={submittingAction}
                            onClick={() => handleAction(sub, 'APPROVED')}
                            className="px-5 py-2.5 rounded-xl bg-[#2463c7] hover:bg-[#1e53ab] text-white font-black text-xs flex items-center gap-1.5 shadow-sm transition-colors cursor-pointer"
                          >
                            <Check className="w-4 h-4" />
                            <span>
                              {(() => {
                                const shiftNum = sub.details?.shiftNumber || (sub.details?.isAdditionalShift ? 2 : 1);
                                return `Approve & Close Shift #${shiftNum}`;
                              })()}
                            </span>
                          </button>
                        </div>
                      </div>
                    )}
                  </div>
                )}
              </article>
            );
          })
        )}
      </section>

      <ConfirmModal
        isOpen={Boolean(confirmState)}
        onClose={() => !submittingAction && setConfirmState(null)}
        onConfirm={() => {
          if (!confirmState) return;
          if (confirmState.type === 'unlock') {
            executeUnlockSubmission(confirmState.id);
          } else {
            executeConfirmedAction(confirmState.sub, confirmState.actionStatus);
          }
        }}
        isLoading={submittingAction}
        title={confirmState?.title || 'Confirm Action'}
        message={confirmState?.message || ''}
        subtext={confirmState?.subtext}
        confirmLabel={confirmState?.confirmLabel || 'Confirm'}
        variant={confirmState?.variant || 'primary'}
        icon={confirmState?.icon}
      />
    </div>
  );
}

