import React, { useState, useEffect, useMemo } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import {
  FilePenLine,
  CheckCircle2,
  XCircle,
  Clock,
  AlertTriangle,
  Search,
  Filter,
  RefreshCw,
  User,
  Layers,
  Receipt,
  MessageSquare,
  ArrowRight,
  ShieldCheck,
  Check,
  X,
  Loader2,
  HelpCircle,
} from 'lucide-react';
import { formatDateTime, formatDate } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination from '../components/Pagination';

export default function CollectionEditRequestsPage() {
  const [requests, setRequests] = useState([]);
  const [summary, setSummary] = useState({ totalCount: 0, pendingCount: 0, approvedCount: 0, rejectedCount: 0, appliedCount: 0 });
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [filterStatus, setFilterStatus] = useState('PENDING'); // 'PENDING' | 'APPROVED' | 'ALL'
  const [searchTerm, setSearchTerm] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  // Approval/Rejection action modal state
  const [actionModal, setActionModal] = useState({
    isOpen: false,
    type: 'APPROVE', // 'APPROVE' | 'REJECT'
    request: null,
    adminNotes: '',
    submitting: false,
  });

  // Pagination state
  const [currentPage, setCurrentPage] = useState(1);
  const [pageSize, setPageSize] = useState(10);

  const fetchRequests = async (showSpinner = false) => {
    try {
      if (showSpinner) setRefreshing(true);
      const res = await api.get('/admin/collection-edits');
      if (res.data?.success) {
        setRequests(res.data.data || []);
        if (res.data.summary) {
          setSummary(res.data.summary);
        }
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load collection edit requests.'));
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    fetchRequests();
  }, []);

  useRealtimeSync(['collection_edits', 'collections'], () => {
    fetchRequests(true);
  });

  // Filtered requests
  const filteredRequests = useMemo(() => {
    return requests.filter((r) => {
      if (filterStatus !== 'ALL' && r.status !== filterStatus) {
        return false;
      }
      if (searchTerm) {
        const term = searchTerm.toLowerCase();
        const matchesAgent = (r.agent_name || '').toLowerCase().includes(term) || (r.agent_username || '').toLowerCase().includes(term);
        const matchesMember = (r.member_name || '').toLowerCase().includes(term) || String(r.ticket_number || '').includes(term);
        const matchesReceipt = (r.receipt_number || '').toLowerCase().includes(term);
        const matchesGroup = (r.group_name || '').toLowerCase().includes(term) || (r.group_code || '').toLowerCase().includes(term);
        if (!matchesAgent && !matchesMember && !matchesReceipt && !matchesGroup) {
          return false;
        }
      }
      return true;
    });
  }, [requests, filterStatus, searchTerm]);

  // Paginated requests
  const paginatedRequests = useMemo(() => {
    const start = (currentPage - 1) * pageSize;
    return filteredRequests.slice(start, start + pageSize);
  }, [filteredRequests, currentPage, pageSize]);

  // Open action modal
  const openActionModal = (request, type) => {
    setActionModal({
      isOpen: true,
      type,
      request,
      adminNotes: type === 'APPROVE' ? 'Approved for agent correction.' : 'Rejected. Please verify physical receipt.',
      submitting: false,
    });
  };

  // Submit action (Approve or Reject)
  const submitAction = async (e) => {
    e.preventDefault();
    if (!actionModal.request) return;

    setActionModal((prev) => ({ ...prev, submitting: true }));
    setError('');
    setMessage('');

    try {
      const endpoint = actionModal.type === 'APPROVE'
        ? `/admin/collection-edits/${actionModal.request.id}/approve`
        : `/admin/collection-edits/${actionModal.request.id}/reject`;

      const res = await api.put(endpoint, {
        admin_notes: actionModal.adminNotes,
      });

      if (res.data?.success) {
        setMessage(
          actionModal.type === 'APPROVE'
            ? `✅ Request approved! Payment for ${actionModal.request.member_name} has been updated to ₹${Number(actionModal.request.requested_amount).toLocaleString('en-IN')} automatically in ledgers and reports.`
            : `Request rejected. Notification sent to ${actionModal.request.agent_name}.`
        );
        setActionModal({ isOpen: false, type: 'APPROVE', request: null, adminNotes: '', submitting: false });
        await fetchRequests();
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, `Failed to ${actionModal.type === 'APPROVE' ? 'approve' : 'reject'} request.`));
      setActionModal((prev) => ({ ...prev, submitting: false }));
    }
  };

  return (
    <div className="space-y-6  pb-12">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-5 rounded-3xl bg-white border border-[#e6eaf0] shadow-sm">
        <div className="flex items-center gap-3">
          <div className="p-3 rounded-2xl bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] shadow-2xs">
            <FilePenLine className="w-6 h-6" />
          </div>
          <div>
            <h1 className="text-xl sm:text-2xl font-black text-[#18243a] font-heading tracking-tight flex items-center gap-2">
              <span>Collection Edit Requests</span>
              {summary.pendingCount > 0 && (
                <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-[#2463c7] text-white shadow-2xs">
                  {summary.pendingCount} Pending
                </span>
              )}
            </h1>
            <p className="text-xs sm:text-sm text-slate-500 mt-0.5">
              Review and approve agent correction requests when wrong payment amounts were entered in the field.
            </p>
          </div>
        </div>

        <button
          type="button"
          onClick={() => fetchRequests(true)}
          disabled={refreshing}
          className="self-start sm:self-auto px-4 py-2 rounded-xl border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-700 dark:text-slate-200 text-xs font-bold hover:bg-slate-50 dark:hover:bg-slate-700/60 flex items-center gap-2 transition-all cursor-pointer shadow-2xs"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${refreshing ? 'animate-spin' : ''}`} />
          <span>Refresh</span>
        </button>
      </div>

      {/* KPI Summary Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4">
        <div
          onClick={() => setFilterStatus('PENDING')}
          className={`p-3.5 rounded-2xl border transition-colors cursor-pointer ${
            filterStatus === 'PENDING'
              ? 'bg-[#edf3ff] border-[#2463c7]'
              : 'bg-white border-[#e6eaf0] hover:border-[#cfe0fb]'
          }`}
        >
          <div className="flex items-center justify-between text-xs text-[#2463c7] font-bold uppercase">
            <span>Pending Approvals</span>
            <Clock className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a] mt-1.5">
            {summary.pendingCount || 0}
          </div>
          <p className="text-[11px] text-[#748096] mt-0.5">Awaiting approval</p>
        </div>

        <div
          onClick={() => setFilterStatus('APPROVED')}
          className={`p-3.5 rounded-2xl border transition-colors cursor-pointer ${
            filterStatus === 'APPROVED'
              ? 'bg-[#edf3ff] border-[#2463c7]'
              : 'bg-white border-[#e6eaf0] hover:border-[#cfe0fb]'
          }`}
        >
          <div className="flex items-center justify-between text-xs text-[#2463c7] font-bold uppercase">
            <span>Unlocked for Agent</span>
            <ShieldCheck className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a] mt-1.5">
            {summary.approvedCount || 0}
          </div>
          <p className="text-[11px] text-[#748096] mt-0.5">Agent permitted</p>
        </div>

        <div
          onClick={() => setFilterStatus('APPLIED')}
          className={`p-3.5 rounded-2xl border transition-colors cursor-pointer ${
            filterStatus === 'APPLIED'
              ? 'bg-[#edf3ff] border-[#2463c7]'
              : 'bg-white border-[#e6eaf0] hover:border-[#cfe0fb]'
          }`}
        >
          <div className="flex items-center justify-between text-xs text-[#16845b] font-bold uppercase font-heading">
            <span>Completed Edits</span>
            <CheckCircle2 className="w-4 h-4 text-[#16845b]" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a] mt-1.5 font-heading">
            {summary.appliedCount || 0}
          </div>
          <p className="text-[11px] text-[#748096] mt-0.5">Updated & locked</p>
        </div>

        <div
          onClick={() => setFilterStatus('ALL')}
          className={`p-3.5 rounded-2xl border transition-colors cursor-pointer ${
            filterStatus === 'ALL'
              ? 'bg-[#edf3ff] border-[#2463c7]'
              : 'bg-white border-[#e6eaf0] hover:border-[#cfe0fb]'
          }`}
        >
          <div className="flex items-center justify-between text-xs text-slate-600 font-bold uppercase font-heading">
            <span>All Requests</span>
            <Filter className="w-4 h-4 text-slate-500" />
          </div>
          <div className="text-2xl font-extrabold text-[#18243a] mt-1.5 font-heading">
            {summary.totalCount || requests.length}
          </div>
          <p className="text-[11px] text-[#748096] mt-0.5">Lifetime total history</p>
        </div>
      </div>

      {/* Alert Messages */}
      {message && (
        <div className="p-4 rounded-2xl bg-[#effaf5] border border-[#cdebd9] text-[#16845b] text-xs sm:text-sm font-semibold flex items-center justify-between gap-3 shadow-xs">
          <div className="flex items-center gap-2">
            <CheckCircle2 className="w-5 h-5 shrink-0 text-[#16845b]" />
            <span>{message}</span>
          </div>
          <button type="button" onClick={() => setMessage('')} className="p-1 rounded-lg hover:bg-[#cdebd9]/40 text-xs font-bold">
            ✕
          </button>
        </div>
      )}

      {error && (
        <div className="p-4 rounded-2xl bg-[#fdf2f2] border border-[#f5d0d0] text-[#c34848] text-xs sm:text-sm font-semibold flex items-center justify-between gap-3 shadow-xs">
          <div className="flex items-center gap-2">
            <AlertTriangle className="w-5 h-5 shrink-0 text-[#c34848]" />
            <span>{error}</span>
          </div>
          <button type="button" onClick={() => setError('')} className="p-1 rounded-lg hover:bg-[#f5d0d0]/40 text-xs font-bold">
            ✕
          </button>
        </div>
      )}

      {/* Filter and Search Bar */}
      <div className="flex flex-col sm:flex-row gap-3 p-4 rounded-2xl bg-white border border-[#e6eaf0] shadow-xs">
        <div className="relative flex-1">
          <Search className="w-4 h-4 absolute left-3.5 top-1/2 -translate-y-1/2 text-slate-400" />
          <input
            type="text"
            placeholder="Search by agent, member, ticket #, or receipt..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full pl-9 pr-4 py-2.5 rounded-xl border border-[#dce3ed] bg-[#f8f9fb] text-[#18243a] text-xs font-bold focus:outline-none focus:ring-2 focus:ring-[#2463c7]"
          />
        </div>

        <div className="flex items-center gap-1.5 overflow-x-auto pb-1 sm:pb-0">
          {['PENDING', 'APPROVED', 'APPLIED', 'REJECTED', 'ALL'].map((st) => (
            <button
              key={st}
              type="button"
              onClick={() => setFilterStatus(st)}
              className={`px-3 py-2 rounded-xl text-xs font-extrabold uppercase font-heading transition-all cursor-pointer shrink-0 ${
                filterStatus === st
                  ? 'bg-[#2463c7] text-white shadow-2xs'
                  : 'bg-[#f8f9fb] text-slate-600 border border-[#e6eaf0] hover:bg-slate-100'
              }`}
            >
              {st}
            </button>
          ))}
        </div>
      </div>

      {/* Requests List */}
      {loading ? (
        <div className="p-12 text-center rounded-3xl bg-white border border-[#e6eaf0] shadow-sm">
          <Loader2 className="w-8 h-8 text-[#2463c7] animate-spin mx-auto mb-2" />
          <p className="text-xs font-bold text-slate-500">Loading collection edit requests...</p>
        </div>
      ) : paginatedRequests.length === 0 ? (
        <div className="p-12 text-center rounded-3xl bg-white border border-[#e6eaf0] shadow-sm space-y-3">
          <div className="w-12 h-12 rounded-2xl bg-[#edf3ff] border border-[#cfe0fb] text-[#2463c7] flex items-center justify-center mx-auto">
            <CheckCircle2 className="w-6 h-6" />
          </div>
          <h3 className="text-base font-black text-[#18243a] font-heading">
            No {filterStatus !== 'ALL' ? filterStatus.toLowerCase() : ''} edit requests found
          </h3>
          <p className="text-xs text-slate-500 max-w-md mx-auto">
            {filterStatus === 'PENDING'
              ? 'All agent collection receipts are up-to-date with no pending edit requests.'
              : 'No collection edit records match the selected filter criteria.'}
          </p>
        </div>
      ) : (
        <div className="space-y-3.5">
          {paginatedRequests.map((req) => {
            const currentAmt = Number(req.current_amount || 0);
            const reqAmt = Number(req.requested_amount || 0);
            const diff = reqAmt - currentAmt;

            return (
              <div
                key={req.id}
                className="p-5 rounded-3xl bg-white border border-[#e6eaf0] shadow-sm space-y-4 hover:border-[#cfe0fb] transition-all"
              >
                {/* Top Row: Status badge & Meta */}
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2.5 pb-3 border-b border-[#e6eaf0]">
                  <div className="flex items-center gap-2 flex-wrap">
                    {req.request_type === 'ADVANCE_COLLECTION' && (
                      <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl text-xs font-black uppercase bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] font-heading">
                        Advance Collection
                      </span>
                    )}
                    {req.status === 'PENDING' && (
                      <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl text-xs font-black uppercase bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] font-heading">
                        <Clock className="w-3.5 h-3.5 text-[#2463c7]" />
                        <span>Pending Admin Approval</span>
                      </span>
                    )}
                    {req.status === 'APPROVED' && (
                      <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl text-xs font-black uppercase bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] font-heading">
                        <ShieldCheck className="w-3.5 h-3.5 text-blue-600" />
                        <span>Unlocked for Agent to Edit</span>
                      </span>
                    )}
                    {req.status === 'APPLIED' && (
                      <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl text-xs font-black uppercase bg-[#effaf5] text-[#16845b] border border-[#cdebd9] font-heading">
                        <CheckCircle2 className="w-3.5 h-3.5 text-[#16845b]" />
                        <span>Correction Applied & Locked</span>
                      </span>
                    )}
                    {req.status === 'REJECTED' && (
                      <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-xl text-xs font-black uppercase bg-[#fdf2f2] text-[#c34848] border border-[#f5d0d0] font-heading">
                        <XCircle className="w-3.5 h-3.5 text-[#c34848]" />
                        <span>Request Rejected</span>
                      </span>
                    )}

                    <span className="text-xs text-slate-400 font-medium">
                      Requested {formatDateTime(req.created_at)}
                    </span>
                  </div>

                  <span className="text-xs font-mono font-bold text-slate-500">
                    Receipt #{req.receipt_number}
                  </span>
                </div>

                {/* Middle Grid: Agent, Member, Chit Scheme, Amount Comparison */}
                <div className="grid grid-cols-1 md:grid-cols-4 gap-4 text-xs">
                  {/* Agent Details */}
                  <div className="p-3.5 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-1">
                    <span className="text-[10px] font-black uppercase tracking-wider text-slate-400 font-heading block">
                      Field Agent
                    </span>
                    <p className="font-extrabold text-sm text-[#18243a] truncate">
                      {req.agent_name}
                    </p>
                    <p className="text-[11px] text-slate-500 font-mono">@{req.agent_username} · {req.agent_phone}</p>
                  </div>

                  {/* Member & Chit Scheme */}
                  <div className="p-3.5 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-1">
                    <span className="text-[10px] font-black uppercase tracking-wider text-slate-400 font-heading block">
                      Subscriber & Chit Scheme
                    </span>
                    <p className="font-extrabold text-sm text-[#18243a] truncate">
                      {req.member_name} {req.ticket_number ? `(#${req.ticket_number})` : ''}
                    </p>
                    <p className="text-[11px] text-[#2463c7] font-semibold truncate">
                      {req.group_name} ({req.group_code})
                    </p>
                  </div>

                  {/* Current Recorded Amount */}
                  <div className="p-3.5 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-1">
                    <span className="text-[10px] font-black uppercase tracking-wider text-slate-500 font-heading block">
                      {req.request_type === 'ADVANCE_COLLECTION' ? "Today's Normal Due" : 'Recorded Wrong Amount'}
                    </span>
                    <p className="font-black text-base text-[#18243a]">
                      ₹{(req.request_type === 'ADVANCE_COLLECTION' ? Number(req.normal_amount || req.installment_amount || currentAmt) : currentAmt).toLocaleString('en-IN')}
                    </p>
                    <p className="text-[11px] text-slate-500 uppercase font-mono">Mode: {req.current_payment_method}</p>
                  </div>

                  {/* Requested Correct Amount */}
                  <div className="p-3.5 rounded-2xl bg-[#edf3ff] border border-[#cfe0fb] space-y-1">
                    <span className="text-[10px] font-black uppercase tracking-wider text-[#2463c7] font-heading block">
                      {req.request_type === 'ADVANCE_COLLECTION' ? 'Proposed Total (With Advance)' : 'Requested Correct Amount'}
                    </span>
                    <div className="flex items-baseline gap-2">
                      <p className="font-black text-base text-[#2463c7]">
                        ₹{reqAmt.toLocaleString('en-IN')}
                      </p>
                      {req.request_type === 'ADVANCE_COLLECTION' ? (
                        <span className="text-[10px] font-bold px-1.5 py-0.5 rounded-md bg-white text-[#2463c7] border border-[#cfe0fb]">
                          +₹{Number(req.advance_amount || 0).toLocaleString('en-IN')} Adv
                        </span>
                      ) : (
                        <span className={`text-[11px] font-bold ${diff >= 0 ? 'text-[#16845b]' : 'text-[#c34848]'}`}>
                          ({diff >= 0 ? `+₹${diff}` : `-₹${Math.abs(diff)}`})
                        </span>
                      )}
                    </div>
                    <p className="text-[11px] text-slate-500 uppercase font-mono">Mode: {req.requested_payment_method}</p>
                  </div>
                </div>

                {/* Reason Strip */}
                <div className="p-3.5 rounded-2xl bg-[#f8f9fb] border border-[#e6eaf0] text-xs space-y-1">
                  <div className="flex items-center gap-1.5 text-[#18243a] font-bold font-heading">
                    <MessageSquare className="w-3.5 h-3.5 text-[#2463c7]" />
                    <span>Agent's Reason for Correction:</span>
                  </div>
                  <p className="text-slate-700 font-medium pl-5 italic">
"{req.reason}"
                  </p>
                </div>

                {/* Admin Notes if reviewed */}
                {req.admin_notes && (
                  <div className="p-3 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200 dark:border-slate-700 text-xs">
                    <span className="font-bold text-slate-500">Admin Remarks: </span>
                    <span className="text-slate-700 dark:text-slate-300">{req.admin_notes}</span>
                    {req.reviewed_by_name && (
                      <span className="text-[11px] text-slate-400 ml-2">
                        · by {req.reviewed_by_name} at {formatDateTime(req.reviewed_at)}
                      </span>
                    )}
                  </div>
                )}

                {/* Action Bar for Pending Requests */}
                {req.status === 'PENDING' && (
                  <div className="flex items-center justify-end gap-2.5 pt-2 border-t border-slate-100 dark:border-slate-800">
                    <button
                      type="button"
                      onClick={() => openActionModal(req, 'REJECT')}
                      className="px-4 py-2 rounded-xl border border-rose-200 dark:border-rose-800 bg-white dark:bg-slate-800 hover:bg-rose-50 text-rose-700 dark:text-rose-300 text-xs font-bold transition-all cursor-pointer flex items-center gap-1.5"
                    >
                      <X className="w-3.5 h-3.5" />
                      <span>Reject</span>
                    </button>

                    <button
                      type="button"
                      onClick={() => openActionModal(req, 'APPROVE')}
                      className="px-4 py-2 rounded-xl bg-[#16845b] hover:bg-[#126f4c] text-white text-xs font-bold flex items-center gap-1.5 transition-colors cursor-pointer"
                    >
                      <Check className="w-4 h-4" />
                      <span>Approve & Unlock for Agent</span>
                    </button>
                  </div>
                )}
              </div>
            );
          })}

          {filteredRequests.length > pageSize && (
            <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 overflow-hidden shadow-xs">
              <Pagination
                currentPage={currentPage}
                totalItems={filteredRequests.length}
                pageSize={pageSize}
                onPageChange={setCurrentPage}
                onPageSizeChange={setPageSize}
                pageSizeOptions={[5, 10, 25, 50]}
              />
            </div>
          )}
        </div>
      )}

      {/* Approve / Reject Confirmation Modal */}
      {actionModal.isOpen && actionModal.request && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-950/60 ">
          <div className="w-full max-w-lg rounded-3xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 p-6 shadow-2xl space-y-5 ">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
              <div className="flex items-center gap-2">
                <div className={`p-2 rounded-xl ${actionModal.type === 'APPROVE' ? 'bg-emerald-100 text-emerald-700 dark:bg-emerald-950 dark:text-emerald-300' : 'bg-rose-100 text-rose-700 dark:bg-rose-950 dark:text-rose-300'}`}>
                  {actionModal.type === 'APPROVE' ? <ShieldCheck className="w-5 h-5" /> : <XCircle className="w-5 h-5" />}
                </div>
                <h3 className="text-base font-black text-slate-900 dark:text-white font-heading">
                  {actionModal.type === 'APPROVE' ? 'Approve & Unlock Collection Edit' : 'Reject Edit Request'}
                </h3>
              </div>
              <button
                type="button"
                onClick={() => setActionModal({ isOpen: false, type: 'APPROVE', request: null, adminNotes: '', submitting: false })}
                className="p-1 rounded-lg text-slate-400 hover:text-slate-600"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="text-xs space-y-3">
              <p className="text-slate-600 dark:text-slate-300 leading-relaxed">
                {actionModal.type === 'APPROVE' ? (
                  <>
                    Are you sure you want to approve this request? Once approved, <strong>{actionModal.request.agent_name}</strong> will be granted permission to edit <strong>ONLY this specific receipt (#{actionModal.request.receipt_number}) for {actionModal.request.member_name}</strong>. No other payments or members can be modified.
                  </>
                ) : (
                  <>
                    Are you sure you want to reject this request? The original collection of <strong>₹{Number(actionModal.request.current_amount).toLocaleString('en-IN')}</strong> will remain locked in the ledger.
                  </>
                )}
              </p>

              <div className="p-3.5 rounded-2xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200 dark:border-slate-700 space-y-1">
                <div className="flex justify-between font-mono">
                  <span className="text-slate-500">Recorded Amount:</span>
                  <span className="font-black text-rose-600">₹{Number(actionModal.request.current_amount).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between font-mono">
                  <span className="text-slate-500">Proposed Correct Amount:</span>
                  <span className="font-black text-emerald-600">₹{Number(actionModal.request.requested_amount).toLocaleString('en-IN')}</span>
                </div>
              </div>

              <div>
                <label className="block text-[11px] font-bold text-slate-700 dark:text-slate-300 uppercase mb-1 font-heading">
                  Admin Verification Remarks (Optional)
                </label>
                <textarea
                  rows={3}
                  value={actionModal.adminNotes}
                  onChange={(e) => setActionModal({ ...actionModal, adminNotes: e.target.value })}
                  placeholder="Enter remarks or instructions for the agent..."
                  className="w-full p-3 rounded-xl border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 text-slate-900 dark:text-white text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-amber-500"
                />
              </div>
            </div>

            <div className="flex items-center justify-end gap-2.5 pt-3 border-t border-slate-100 dark:border-slate-800">
              <button
                type="button"
                onClick={() => setActionModal({ isOpen: false, type: 'APPROVE', request: null, adminNotes: '', submitting: false })}
                disabled={actionModal.submitting}
                className="px-4 py-2.5 rounded-xl border border-slate-200 dark:border-slate-700 text-xs font-bold text-slate-700 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-800 cursor-pointer"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={submitAction}
                disabled={actionModal.submitting}
                className={`px-5 py-2.5 rounded-xl text-white text-xs font-black shadow-sm flex items-center gap-2 cursor-pointer ${
                  actionModal.type === 'APPROVE'
                    ? 'bg-emerald-600 hover:bg-emerald-700'
                    : 'bg-rose-600 hover:bg-rose-700'
                }`}
              >
                {actionModal.submitting && <Loader2 className="w-4 h-4 animate-spin" />}
                <span>{actionModal.type === 'APPROVE' ? 'Confirm Approval' : 'Confirm Rejection'}</span>
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

