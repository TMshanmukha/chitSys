import React, { useState, useEffect } from 'react';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import {
  FileText,
  AlertCircle,
  AlertTriangle,
  Trophy,
  Users,
  Printer,
  Download,
  Share2,
  MessageCircle,
  CheckCircle2,
  Wallet,
  Smartphone,
  Search,
  Filter,
  Clock,
  ArrowRight,
  ExternalLink,
  Calendar,
  Building2,
  RefreshCw,
  TrendingUp,
  X,
  CreditCard,
  Layers,
  Sparkles,
  Phone,
  Eye,
  Coins,
  PlusCircle,
  Check,
  Loader2,
} from 'lucide-react';
import { formatDate, formatDateTime, formatTime } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';
import Pagination from '../components/Pagination';
import ShowMoreText from '../components/ShowMoreText';
import { smoothScrollTo, scrollToFormOrModal } from '../utils/scrollHelper';
import ModalPortal from '../components/ModalPortal';
import ExportCsvModal from '../components/ExportCsvModal';
import ConfirmModal from '../components/ConfirmModal';

export default function ReportsPage() {
  const [loading, setLoading] = useState(true);
  const [isExportModalOpen, setIsExportModalOpen] = useState(false);
  const [settleConfirm, setSettleConfirm] = useState(null);
  const [refreshing, setRefreshing] = useState(false);
  const [reportsData, setReportsData] = useState({
    summary: {},
    collections: [],
    defaulters: [],
    auctions: [],
    memberSummaries: [],
    groups: [],
  });

  // Active ChitBase Report Tab: 'collections' | 'defaulters' | 'auctions' | 'members'
  const [activeTab, setActiveTab] = useState('collections');

  // Filters
  const [selectedGroupId, setSelectedGroupId] = useState('ALL');
  const [periodFilter, setPeriodFilter] = useState('ALL'); // 'ALL' | 'TODAY' | 'MONTH'
  const [schemeTypeFilter, setSchemeTypeFilter] = useState('ALL'); // 'ALL' | 'AUCTION_CHIT' | 'DOUBLE_CHIT'
  const [cycleFilter, setCycleFilter] = useState('ALL'); // 'ALL' | 'DAILY' | 'MONTHLY'
  const [standingFilter, setStandingFilter] = useState('ALL'); // 'ALL' | 'PRIZED' | 'UNPRIZED' | 'PAID' | 'ZERO_PAID' | 'NET_GAIN' | 'NET_CONTRIBUTOR'
  const [memberSort, setMemberSort] = useState('TICKET_ASC'); // 'TICKET_ASC' | 'TICKET_DESC' | 'PAID_DESC' | 'PAID_ASC' | 'RECEIVED_DESC' | 'NET_DESC' | 'NAME_ASC'
  const [searchQuery, setSearchQuery] = useState('');
  const [error, setError] = useState('');

  // Pagination states for all 4 report tables
  const [collectionsPage, setCollectionsPage] = useState(1);
  const [collectionsPageSize, setCollectionsPageSize] = useState(10);
  const [defaultersPage, setDefaultersPage] = useState(1);
  const [defaultersPageSize, setDefaultersPageSize] = useState(10);
  const [auctionsPage, setAuctionsPage] = useState(1);
  const [auctionsPageSize, setAuctionsPageSize] = useState(10);
  const [membersPage, setMembersPage] = useState(1);
  const [membersPageSize, setMembersPageSize] = useState(10);

  // Modals
  const [selectedAuctionVoucher, setSelectedAuctionVoucher] = useState(null);
  const [selectedMemberPassbook, setSelectedMemberPassbook] = useState(null);
  const [loadingPassbook, setLoadingPassbook] = useState(false);
  const [memberPassbookData, setMemberPassbookData] = useState(null);

  // Quick WhatsApp share feedback
  const [whatsappCopied, setWhatsappCopied] = useState(false);

  // Admin Advance / Covered Due State
  const [adminAdvanceModal, setAdminAdvanceModal] = useState(null);
  const [adminAdvanceForm, setAdminAdvanceForm] = useState({
    group_id: '',
    member_id: '',
    amount: '',
    payment_method: 'CASH',
    notes: '',
  });
  const [advanceSubmitting, setAdvanceSubmitting] = useState(false);
  const [advanceSuccess, setAdvanceSuccess] = useState('');

  // Reset pagination to first page when search, filter, or active tab changes
  useEffect(() => {
    setCollectionsPage(1);
    setDefaultersPage(1);
    setAuctionsPage(1);
    setMembersPage(1);
  }, [searchQuery, selectedGroupId, periodFilter, schemeTypeFilter, cycleFilter, standingFilter, memberSort, activeTab]);

  const handleOpenAdminAdvance = (defaulter) => {
    setAdvanceSuccess('');
    setError('');
    setAdminAdvanceModal(defaulter);
    setAdminAdvanceForm({
      group_id: defaulter.groupId,
      member_id: defaulter.memberId,
      amount: String(defaulter.dueAmount || defaulter.expectedAmount || 0),
      payment_method: 'CASH',
      notes: `[ADMIN_FUNDED] Covered by Admin on behalf of ${defaulter.memberName} (Ticket #${defaulter.ticketNumber}) - Pending Recovery`,
    });
  };

  const handleSubmitAdminAdvance = async (e) => {
    e.preventDefault();
    setError('');
    setAdvanceSubmitting(true);
    try {
      const res = await api.post('/admin/pending-dues/add-amount', {
        group_id: parseInt(adminAdvanceForm.group_id, 10),
        member_id: parseInt(adminAdvanceForm.member_id, 10),
        amount: parseFloat(adminAdvanceForm.amount),
        payment_method: adminAdvanceForm.payment_method,
        notes: adminAdvanceForm.notes,
      });

      if (res.data?.success) {
        setAdminAdvanceModal(null);
        setAdvanceSuccess(res.data.message || 'Amount added successfully by Admin!');
        await loadReports(true);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to record Admin covered amount.'));
    } finally {
      setAdvanceSubmitting(false);
    }
  };

  const handleSettleAdvance = (advanceId, memberName, amount) => {
    setSettleConfirm({ advanceId, memberName, amount });
  };

  const executeSettleAdvance = async () => {
    if (!settleConfirm) return;
    const { advanceId, memberName, amount } = settleConfirm;
    try {
      setLoading(true);
      const res = await api.post('/admin/pending-dues/recover', {
        advance_id: advanceId,
        recovered_amount: amount,
        notes: 'Repaid by subscriber',
      });
      if (res.data?.success) {
        setSettleConfirm(null);
        setAdvanceSuccess(`Successfully recorded repayment of ₹${Number(amount).toLocaleString('en-IN')} from ${memberName}.`);
        await loadReports(true);
      }
    } catch (err) {
      setSettleConfirm(null);
      setError(getFriendlyErrorMessage(err, 'Failed to mark advance as settled.'));
    } finally {
      setLoading(false);
    }
  };

  const loadReports = async (isManual = false) => {
    try {
      if (isManual) setRefreshing(true);
      else setLoading(true);
      setError('');

      const res = await api.get('/admin/reports', {
        params: {
          groupId: selectedGroupId !== 'ALL' ? selectedGroupId : undefined,
          period: periodFilter !== 'ALL' ? periodFilter : undefined,
        },
      });

      if (res.data?.success) {
        setReportsData(res.data.data);
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Failed to load ChitBase reports. Please check your connection and click Refresh.'));
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    loadReports(false);
  }, [selectedGroupId, periodFilter]);

  useRealtimeSync(['collections', 'auctions', 'groups'], () => {
    loadReports(true);
  });

  const handleRefresh = () => {
    loadReports(true);
  };

  const summary = reportsData.summary || {};
  const collections = reportsData.collections || [];
  const defaulters = reportsData.defaulters || [];
  const auctions = reportsData.auctions || [];
  const memberSummaries = reportsData.memberSummaries || [];
  const groups = reportsData.groups || [];

  // Filter collections by search query
  const filteredCollections = collections.filter((c) => {
    if (!searchQuery.trim()) return true;
    const q = searchQuery.toLowerCase();
    return (
      (c.receipt_number || '').toLowerCase().includes(q) ||
      (c.member_name || '').toLowerCase().includes(q) ||
      (c.member_phone || '').includes(q) ||
      (c.group_name || '').toLowerCase().includes(q) ||
      (c.group_code || '').toLowerCase().includes(q) ||
      (c.agent_name || '').toLowerCase().includes(q)
    );
  });

  // Filter defaulters by search query
  const filteredDefaulters = defaulters.filter((d) => {
    if (!searchQuery.trim()) return true;
    const q = searchQuery.toLowerCase();
    return (
      (d.memberName || '').toLowerCase().includes(q) ||
      (d.memberPhone || '').includes(q) ||
      (d.groupName || '').toLowerCase().includes(q) ||
      (d.groupCode || '').toLowerCase().includes(q) ||
      (d.memberCode || '').toLowerCase().includes(q) ||
      String(d.ticketNumber).includes(q)
    );
  });

  // Filter auctions by search query
  const filteredAuctions = auctions.filter((a) => {
    if (!searchQuery.trim()) return true;
    const q = searchQuery.toLowerCase();
    return (
      (a.winner_name || '').toLowerCase().includes(q) ||
      (a.group_name || '').toLowerCase().includes(q) ||
      (a.group_code || '').toLowerCase().includes(q) ||
      String(a.period_number).includes(q) ||
      String(a.winning_ticket_number).includes(q)
    );
  });

  // Filter and sort member summaries strictly per chit scheme and member standing
  const filteredMembers = memberSummaries.filter((m) => {
    // 1. Chit Scheme filter
    if (selectedGroupId !== 'ALL' && String(m.group_id) !== String(selectedGroupId)) return false;

    // 2. Chit Type filter
    if (schemeTypeFilter !== 'ALL' && m.chit_type !== schemeTypeFilter) return false;

    // 3. Frequency filter
    if (cycleFilter !== 'ALL' && m.frequency !== cycleFilter) return false;

    // 4. Standing filter
    if (standingFilter === 'PRIZED' && m.is_prized !== 1) return false;
    if (standingFilter === 'UNPRIZED' && m.is_prized === 1) return false;
    if (standingFilter === 'PAID' && parseFloat(m.total_paid_in_chit || 0) <= 0) return false;
    if (standingFilter === 'ZERO_PAID' && parseFloat(m.total_paid_in_chit || 0) > 0) return false;
    if (standingFilter === 'NET_GAIN' && parseFloat(m.net_position_in_chit || 0) <= 0) return false;
    if (standingFilter === 'NET_CONTRIBUTOR' && parseFloat(m.net_position_in_chit || 0) >= 0) return false;

    // 5. Search query
    if (!searchQuery.trim()) return true;
    const q = searchQuery.toLowerCase();
    return (
      (m.member_name || m.full_name || '').toLowerCase().includes(q) ||
      (m.member_code || '').toLowerCase().includes(q) ||
      (m.member_phone || m.phone || '').includes(q) ||
      (m.group_name || '').toLowerCase().includes(q) ||
      (m.group_code || '').toLowerCase().includes(q) ||
      String(m.ticket_number || '').includes(q)
    );
  });

  const sortedMembers = [...filteredMembers].sort((a, b) => {
    if (memberSort === 'TICKET_ASC') return (parseInt(a.ticket_number, 10) || 0) - (parseInt(b.ticket_number, 10) || 0);
    if (memberSort === 'TICKET_DESC') return (parseInt(b.ticket_number, 10) || 0) - (parseInt(a.ticket_number, 10) || 0);
    if (memberSort === 'PAID_DESC') return (parseFloat(b.total_paid_in_chit) || 0) - (parseFloat(a.total_paid_in_chit) || 0);
    if (memberSort === 'PAID_ASC') return (parseFloat(a.total_paid_in_chit) || 0) - (parseFloat(b.total_paid_in_chit) || 0);
    if (memberSort === 'RECEIVED_DESC') return (parseFloat(b.total_received_in_chit) || 0) - (parseFloat(a.total_received_in_chit) || 0);
    if (memberSort === 'NET_DESC') return (parseFloat(b.net_position_in_chit) || 0) - (parseFloat(a.net_position_in_chit) || 0);
    if (memberSort === 'NAME_ASC') return (a.member_name || a.full_name || '').localeCompare(b.member_name || b.full_name || '');
    return 0;
  });

  // Paginated slices for each report tab
  const paginatedCollections = filteredCollections.slice(
    (collectionsPage - 1) * collectionsPageSize,
    collectionsPage * collectionsPageSize
  );

  const paginatedDefaulters = filteredDefaulters.slice(
    (defaultersPage - 1) * defaultersPageSize,
    defaultersPage * defaultersPageSize
  );

  const paginatedAuctions = filteredAuctions.slice(
    (auctionsPage - 1) * auctionsPageSize,
    auctionsPage * auctionsPageSize
  );

  const paginatedMembers = sortedMembers.slice(
    (membersPage - 1) * membersPageSize,
    membersPage * membersPageSize
  );

  // Generate WhatsApp Reminder Link for a Defaulter
  const getWhatsAppReminderUrl = (defaulter) => {
    const phone = (defaulter.memberPhone || '').replace(/\D/g, '');
    const cleanPhone = phone.startsWith('91') ? phone : `91${phone}`;
    const isDaily = defaulter.cycleType === 'DAILY';
    const cycleText = isDaily ? 'daily installment for today' : 'monthly installment for the current month cycle';
    const message = encodeURIComponent(
`Hello ${defaulter.memberName}, this is a gentle payment reminder from ChitFund Pro. Your ${cycleText} of ₹${Number(defaulter.dueAmount).toLocaleString('en-IN')} for scheme ${defaulter.groupName} (${defaulter.groupCode}, Ticket #${defaulter.ticketNumber}) is currently pending. Please make the payment via Cash or UPI to keep your chit account active. Thank you!`
    );
    return `https://wa.me/${cleanPhone}?text=${message}`;
  };

  // Generate Full Report Summary Text for WhatsApp Sharing
  const handleShareSummaryWhatsApp = () => {
    const todayStr = formatDate(new Date());
    const reportText = `*📊 ChitFund Pro — Daily Collection & Reconciliation Report*\n*Date:* ${todayStr}\n----------------------------------\n*Total Collected:* ₹${Number(summary.totalCollected || 0).toLocaleString('en-IN')}\n*💵 Cash Handover:* ₹${Number(summary.cashCollected || 0).toLocaleString('en-IN')}\n*📱 Digital UPI:* ₹${Number(summary.digitalCollected || 0).toLocaleString('en-IN')}\n*Collection Efficiency:* ${summary.collectionEfficiency || 100}%\n*Pending Defaulters:* ${summary.defaultersCount || 0} Members (₹${Number(summary.totalDefaulterAmount || 0).toLocaleString('en-IN')})\n*Total Foreman Commission:* ₹${Number(summary.totalForemanCommission || 0).toLocaleString('en-IN')}\n----------------------------------\n*Verified by ChitFund Pro System*`;
    const url = `https://wa.me/?text=${encodeURIComponent(reportText)}`;
    window.open(url, '_blank');
  };

  // Export current tab to CSV
  const handleExportCSV = (customFileName) => {
    const today = new Date().toISOString().slice(0, 10);
    let headers = [];
    let rows = [];
    let filename = customFileName || `ChitFund_Report_${activeTab}_${today}.csv`;

    if (activeTab === 'collections') {
      headers = ['Receipt Number', 'Date', 'Member Name', 'Phone', 'Chit Scheme', 'Ticket #', 'Amount (INR)', 'Payment Mode', 'Collected By', 'Reference / Notes'];
      rows = filteredCollections.map((c) => [
        c.receipt_number,
        formatDate(c.collection_date),
`"${c.member_name || ''}"`,
        c.member_phone || '',
`"${c.group_name || ''} (${c.group_code || ''})"`,
        c.ticket_number || '',
        c.amount,
        c.payment_method,
`"${c.agent_name || ''}"`,
`"${c.payment_reference || c.notes || ''}"`,
      ]);
    } else if (activeTab === 'defaulters') {
      headers = ['Member Code', 'Member Name', 'Contact Phone', 'Chit Scheme', 'Cycle Type', 'Ticket #', 'Due Amount (INR)', 'Expected Amount', 'Paid So Far', 'Agent Remarks'];
      rows = filteredDefaulters.map((d) => [
        d.memberCode,
`"${d.memberName || ''}"`,
        d.memberPhone || '',
`"${d.groupName || ''} (${d.groupCode || ''})"`,
        d.cycleType === 'DAILY' ? 'Daily (Day-by-Day)' : 'Monthly (Month-by-Month)',
        d.ticketNumber,
        d.dueAmount,
        d.expectedAmount,
        d.paidAmount,
`"${d.agentNotes || ''}"`,
      ]);
    } else if (activeTab === 'auctions') {
      headers = ['Cycle Month #', 'Draw #', 'Chit Scheme', 'Winning Member', 'Ticket #', 'Pool Amount', 'Bid Discount', 'Foreman Commission (5%)', 'Total Dividend', 'Dividend / Member', 'Net Prize Disbursed', 'Payout Status', 'Date'];
      rows = filteredAuctions.map((a) => [
        a.period_number,
        a.draw_number,
`"${a.group_name} (${a.group_code})"`,
`"${a.winner_name}"`,
        a.winning_ticket_number,
        a.total_pool_amount,
        a.bid_discount,
        a.foreman_commission,
        a.total_dividend,
        a.dividend_per_member,
        a.net_payable_amount,
        a.payout_status,
        formatDate(a.auction_date),
      ]);
    } else if (activeTab === 'members') {
      headers = [
'Chit Scheme',
'Scheme Code',
'Frequency',
'Chit Type',
'Ticket #',
'Member Code',
'Subscriber Name',
'Phone Number',
'Bidding Status',
'Total Paid in Chit (INR)',
'Prize Won in Chit (INR)',
'Dividends Credited in Chit (INR)',
'Total Received in Chit (INR)',
'Net Standing in Chit (INR)',
'Receipts Count',
      ];
      rows = sortedMembers.map((m) => [
`"${m.group_name}"`,
        m.group_code,
        m.frequency,
        m.chit_type,
        m.ticket_number,
        m.member_code,
`"${m.member_name || m.full_name}"`,
        m.member_phone || m.phone,
        m.is_prized === 1 ? `Prized (Round #${m.prized_period || '1'})` : 'Eligible Unprized',
        m.total_paid_in_chit,
        m.prize_won_in_chit,
        m.dividends_credited_in_chit,
        m.total_received_in_chit,
        m.net_position_in_chit,
        m.receipts_count,
      ]);
    }

    const csvContent = 'data:text/csv;charset=utf-8,' + [headers.join(','), ...rows.map((r) => r.join(','))].join('\n');
    const encodedUri = encodeURI(csvContent);
    const link = document.createElement('a');
    link.setAttribute('href', encodedUri);
    link.setAttribute('download', filename);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const handlePrint = () => {
    window.print();
  };

  // Open Passbook for a member (optionally strictly scoped to a single chit scheme)
  const handleOpenMemberPassbook = async (memberId, memberName, groupId = null, groupName = null, ticketNumber = null) => {
    setSelectedMemberPassbook({ id: memberId, name: memberName, groupId, groupName, ticketNumber });
    scrollToFormOrModal('report-member-passbook-modal');
    setLoadingPassbook(true);
    try {
      const url = groupId ? `/admin/members/${memberId}/passbook?groupId=${groupId}` : `/admin/members/${memberId}/passbook`;
      const res = await api.get(url);
      if (res.data?.success) {
        setMemberPassbookData(res.data.data);
      }
    } catch (err) {
      console.error('Failed to load passbook:', err);
    } finally {
      setLoadingPassbook(false);
    }
  };

  return (
    <div className="space-y-6 sm:space-y-7  print:space-y-4">
      {/* Friendly Error Alert Banner */}
      {error && (
        <div
          role="alert"
          className="flex items-center justify-between p-4 rounded-2xl bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-900/60 text-rose-800 dark:text-rose-300 text-xs sm:text-sm "
        >
          <div className="flex items-center gap-2.5">
            <AlertCircle className="w-4 h-4 shrink-0 text-rose-600 dark:text-rose-400" />
            <span>{error}</span>
          </div>
          <button
            type="button"
            onClick={() => loadReports(true)}
            className="px-3 py-1 rounded-xl bg-rose-600 hover:bg-rose-700 text-white font-semibold text-xs cursor-pointer transition-colors"
          >
            Retry
          </button>
        </div>
      )}

      {/* Top Banner */}
      <div className="p-5 sm:p-6 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs flex flex-col sm:flex-row sm:items-center justify-between gap-4 print:border-none print:shadow-none print:p-0">
        <div>
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-xs font-bold text-blue-600 dark:text-blue-400 uppercase tracking-wider">
              ChitBase Financial Reports Suite
            </span>
            <span className="text-slate-300 dark:text-slate-700">·</span>
            <span className="text-[11px] font-mono text-slate-400">Date Standard: DD/MM/YYYY</span>
          </div>
          <h2 className="text-lg sm:text-xl font-extrabold text-[#18243a] tracking-tight">
            Reports
          </h2>
          <p className="text-xs text-[#5b667a] mt-0.5">
            Collections, defaulters, and auction statements.
          </p>
        </div>

        {/* Global Action Buttons */}
        <div className="flex flex-wrap items-center gap-2 print:hidden">
          <button
            type="button"
            onClick={handleRefresh}
            disabled={refreshing}
            className="p-2 rounded-xl border border-[#dce3ed] text-[#18243a] hover:bg-[#f8f9fb] transition-colors cursor-pointer"
            title="Refresh All Reports"
          >
            <RefreshCw className={`w-4 h-4 ${refreshing ? 'animate-spin text-[#2463c7]' : ''}`} />
          </button>

          <button
            type="button"
            onClick={handleShareSummaryWhatsApp}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl text-xs font-bold text-[#2463c7] bg-[#edf3ff] hover:bg-[#dce8ff] border border-[#cfe0fb] transition-colors cursor-pointer"
            title="Share summary to WhatsApp"
          >
            <MessageCircle className="w-3.5 h-3.5 text-[#2463c7]" />
            <span>Share WhatsApp Summary</span>
          </button>

          <button
            type="button"
            onClick={() => setIsExportModalOpen(true)}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl text-xs font-bold text-[#18243a] bg-[#f8f9fb] hover:bg-[#edf1f7] border border-[#dce3ed] transition-colors cursor-pointer"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export CSV</span>
          </button>

          <button
            type="button"
            onClick={handlePrint}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl text-xs font-bold text-white bg-[#2463c7] hover:bg-[#1e54ab] transition-colors cursor-pointer"
          >
            <Printer className="w-3.5 h-3.5" />
            <span>Print Report</span>
          </button>
        </div>
      </div>

      {/* 5 Financial Summary KPI Cards (Light 1-2 Color Palette) */}
      <div className="grid grid-cols-2 lg:grid-cols-5 gap-3">
        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0]">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5b667a] uppercase tracking-wider">
              Total Collected
            </span>
            <Wallet className="w-4 h-4 text-[#2463c7]" />
          </div>
          <p className="text-xl font-extrabold text-[#18243a] mt-1">
            ₹{Number(summary.totalCollected || 0).toLocaleString('en-IN')}
          </p>
          <div className="mt-1 flex items-center gap-2 text-[10px] text-[#748096] font-mono">
            <span className="font-bold text-[#18243a]">Cash: ₹{Number(summary.cashCollected || 0).toLocaleString('en-IN')}</span>
            <span>·</span>
            <span className="font-bold text-[#2463c7]">UPI: ₹{Number(summary.digitalCollected || 0).toLocaleString('en-IN')}</span>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0]">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5b667a] uppercase tracking-wider">
              Collection Rate
            </span>
            <TrendingUp className="w-4 h-4 text-[#2463c7]" />
          </div>
          <p className="text-xl font-extrabold text-[#2463c7] mt-1">
            {summary.collectionEfficiency || 100}%
          </p>
          <span className="text-[10px] text-[#748096] mt-1 block">
            {summary.totalReceiptsCount || 0} receipts
          </span>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0]">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5b667a] uppercase tracking-wider">
              Pending Dues
            </span>
            <AlertTriangle className="w-4 h-4 text-[#5b667a]" />
          </div>
          <p className="text-xl font-extrabold text-[#18243a] mt-1">
            ₹{Number(summary.totalDefaulterAmount || 0).toLocaleString('en-IN')}
          </p>
          <span className="text-[10px] text-[#748096] font-medium mt-1 block">
            {summary.defaultersCount || 0} members pending
          </span>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0]">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5b667a] uppercase tracking-wider">
              Commission
            </span>
            <Trophy className="w-4 h-4 text-[#2463c7]" />
          </div>
          <p className="text-xl font-extrabold text-[#18243a] mt-1">
            ₹{Number(summary.totalForemanCommission || 0).toLocaleString('en-IN')}
          </p>
          <span className="text-[10px] text-[#748096] font-medium mt-1 block">
            Organizer commission
          </span>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#e6eaf0]">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5b667a] uppercase tracking-wider">
              Dividends
            </span>
            <Sparkles className="w-4 h-4 text-[#2463c7]" />
          </div>
          <p className="text-xl font-extrabold text-[#2463c7] mt-1">
            ₹{Number(summary.totalDividendsDistributed || 0).toLocaleString('en-IN')}
          </p>
          <span className="text-[10px] text-[#748096] font-medium mt-1 block">
            Distributed
          </span>
        </div>
      </div>

      {/* Filter and Search Control Bar */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-3 p-4 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs print:hidden">
        {/* Left: Chit Group Selector & Period Selector */}
        <div className="flex flex-wrap items-center gap-2.5">
          <div className="flex items-center gap-1.5">
            <Layers className="w-3.5 h-3.5 text-slate-400" />
            <select
              value={selectedGroupId}
              onChange={(e) => {
                setSelectedGroupId(e.target.value);
                smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
              }}
              className="px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-semibold text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
            >
              <option value="ALL">All Chit Schemes & Routes</option>
              {groups.map((g) => (
                <option key={g.id} value={g.id}>
                  {g.group_name} · ₹{parseFloat(g.installment_amount || 0).toLocaleString('en-IN')} / {g.frequency === 'DAILY' ? 'Day' : 'Month'}
                </option>
              ))}
            </select>
          </div>

          <div className="flex items-center gap-1.5">
            <Calendar className="w-3.5 h-3.5 text-slate-400" />
            <select
              value={periodFilter}
              onChange={(e) => {
                setPeriodFilter(e.target.value);
                smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
              }}
              className="px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-semibold text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
            >
              <option value="ALL">All Collection Cycles</option>
              <option value="TODAY">Today's Cycle Only</option>
              <option value="MONTH">This Current Month</option>
            </select>
          </div>
        </div>

        {/* Right: Search Box */}
        <div className="relative w-full md:w-72">
          <Search className="w-3.5 h-3.5 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search receipt, member, phone, code..."
            className="w-full pl-9 pr-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs text-slate-900 dark:text-white placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
      </div>

      {/* 4 Primary ChitBase Report Navigation Tabs with Automatic Smooth Window Move */}
      <div id="report-results-table" className="border-b border-slate-200 dark:border-slate-800 print:hidden scroll-mt-6">
        <nav className="flex space-x-2 sm:space-x-4 overflow-x-auto text-xs font-semibold">
          <button
            type="button"
            onClick={() => {
              setActiveTab('collections');
              smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
            }}
            className={`flex items-center gap-2 py-3 px-3.5 border-b-2 transition-all cursor-pointer whitespace-nowrap ${
              activeTab === 'collections'
                ? 'border-blue-600 text-blue-600 dark:text-blue-400'
                : 'border-transparent text-slate-500 hover:text-slate-800 dark:hover:text-slate-200'
            }`}
          >
            <FileText className="w-4 h-4" />
            <span>Monthly & Cycle Collections</span>
            <span className="px-1.5 py-0.2 rounded-full text-[10px] bg-slate-100 dark:bg-slate-800 text-slate-600 dark:text-slate-400">
              {filteredCollections.length}
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              setActiveTab('defaulters');
              smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
            }}
            className={`flex items-center gap-2 py-3 px-3.5 border-b-2 transition-colors cursor-pointer whitespace-nowrap ${
              activeTab === 'defaulters'
                ? 'border-[#2463c7] text-[#2463c7]'
                : 'border-transparent text-[#5b667a] hover:text-[#18243a]'
            }`}
          >
            <AlertTriangle className="w-4 h-4 text-[#2463c7]" />
            <span>Defaulters & Pending Dues</span>
            <span className="px-1.5 py-0.5 rounded-full text-[10px] bg-[#edf3ff] text-[#2463c7] font-bold">
              {filteredDefaulters.length}
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              setActiveTab('auctions');
              smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
            }}
            className={`flex items-center gap-2 py-3 px-3.5 border-b-2 transition-colors cursor-pointer whitespace-nowrap ${
              activeTab === 'auctions'
                ? 'border-[#2463c7] text-[#2463c7]'
                : 'border-transparent text-[#5b667a] hover:text-[#18243a]'
            }`}
          >
            <Trophy className="w-4 h-4 text-[#2463c7]" />
            <span>Auction & Lift History</span>
            <span className="px-1.5 py-0.5 rounded-full text-[10px] bg-[#f8f9fb] text-[#5b667a] border border-[#dce3ed]">
              {filteredAuctions.length}
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              setActiveTab('members');
              smoothScrollTo('report-results-table', { offset: 32, behavior: 'smooth' });
            }}
            className={`flex items-center gap-2 py-3 px-3.5 border-b-2 transition-colors cursor-pointer whitespace-nowrap ${
              activeTab === 'members'
                ? 'border-[#2463c7] text-[#2463c7]'
                : 'border-transparent text-[#5b667a] hover:text-[#18243a]'
            }`}
          >
            <Users className="w-4 h-4 text-[#2463c7]" />
            <span>Member Statements & Passbooks</span>
            <span className="px-1.5 py-0.5 rounded-full text-[10px] bg-[#f8f9fb] text-[#5b667a] border border-[#dce3ed]">
              {filteredMembers.length}
            </span>
          </button>
        </nav>
      </div>

      {/* =========================================================================
          TAB 1: MONTHLY & CYCLE COLLECTIONS REPORT
          ========================================================================= */}
      {activeTab === 'collections' && (
        <div className="space-y-3">
          <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs overflow-hidden">
            <div className="p-4 border-b border-slate-200 dark:border-slate-800 flex items-center justify-between text-xs text-slate-500">
              <span className="font-semibold text-slate-800 dark:text-slate-200">
                Collection Transactions ({filteredCollections.length} Records)
              </span>
              <span className="font-mono text-[11px]">Universal Date: DD/MM/YYYY</span>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#f8f9fb] border-b border-[#e6eaf0] text-[#5b667a] uppercase tracking-wider font-bold text-[11px]">
                  <tr>
                    <th>Receipt #</th>
                    <th>Date & Time</th>
                    <th>Member</th>
                    <th>Chit Scheme</th>
                    <th>Ticket</th>
                    <th>Amount</th>
                    <th>Method</th>
                    <th>Agent</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#eef1f6] text-[#18243a]">
                  {loading ? (
                    <tr>
                      <td colSpan="8" className="py-10 text-center text-[#5b667a]">
                        Loading collection records...
                      </td>
                    </tr>
                  ) : filteredCollections.length === 0 ? (
                    <tr>
                      <td colSpan="8" className="py-10 text-center text-[#5b667a]">
                        No collection records found.
                      </td>
                    </tr>
                  ) : (
                    paginatedCollections.map((c) => (
                      <tr key={c.id}>
                        <td className="font-mono font-bold text-[#2463c7] whitespace-nowrap">
                          {c.receipt_number}
                        </td>
                        <td className="font-mono text-xs text-[#5b667a] whitespace-nowrap">
                          {formatDate(c.collection_date)}{c.collection_time ? ` · ${formatTime(c.collection_time)}` : ''}
                        </td>
                        <td className="font-bold text-[#18243a] whitespace-nowrap">
                          {c.member_name}
                        </td>
                        <td className="font-semibold text-[#18243a] whitespace-nowrap">
                          {c.group_name}
                        </td>
                        <td className="font-mono font-semibold text-[#2463c7] whitespace-nowrap">
                          {c.ticket_number ? `#${c.ticket_number}` : '-'}
                        </td>
                        <td className="font-bold text-[#18243a] whitespace-nowrap">
                          ₹{Number(c.amount).toLocaleString('en-IN')}
                        </td>
                        <td>
                          <span className="inline-block px-2 py-0.5 rounded text-[11px] font-bold bg-[#edf3ff] text-[#2463c7] whitespace-nowrap">
                            {c.payment_method}
                          </span>
                        </td>
                        <td className="text-[#5b667a] font-medium whitespace-nowrap">
                          {c.agent_name || 'Admin'}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            <Pagination
              currentPage={collectionsPage}
              totalItems={filteredCollections.length}
              pageSize={collectionsPageSize}
              onPageChange={setCollectionsPage}
              onPageSizeChange={setCollectionsPageSize}
            />
          </div>
        </div>
      )}

      {/* =========================================================================
          TAB 2: DEFAULTERS & PENDING DUES REPORT (CHITBASE DEFAULTERS WITH WHATSAPP)
          ========================================================================= */}
      {activeTab === 'defaulters' && (
        <div className="space-y-4">
          <div className="p-4 rounded-xl bg-rose-50 dark:bg-rose-950/30 border border-rose-200 dark:border-rose-900/50 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs">
            <div className="flex items-center gap-2.5">
              <AlertTriangle className="w-5 h-5 text-rose-600 dark:text-rose-400 shrink-0" />
              <div>
                <p className="font-bold text-rose-900 dark:text-rose-200">
                  {filteredDefaulters.length} Subscribers with Pending Installments (Total Overdue: ₹{Number(summary.totalDefaulterAmount || 0).toLocaleString('en-IN')})
                </p>
                <div className="flex items-center gap-2 mt-0.5 text-rose-700 dark:text-rose-300 flex-wrap">
                  <span className="font-semibold">
                    📅 Daily Overdue Today: {summary.dailyDefaultersCount || 0} (₹{Number(summary.dailyDefaulterAmount || 0).toLocaleString('en-IN')})
                  </span>
                  <span>·</span>
                  <span className="font-semibold">
                    🗓️ Monthly Overdue This Month: {summary.monthlyDefaultersCount || 0} (₹{Number(summary.monthlyDefaulterAmount || 0).toLocaleString('en-IN')})
                  </span>
                </div>
              </div>
            </div>
          </div>

          <div className="rounded-2xl bg-white border border-[#e6eaf0] overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#f8f9fb] border-b border-[#e6eaf0] text-[#5b667a] uppercase tracking-wider font-bold text-[11px]">
                  <tr>
                    <th>Member</th>
                    <th>Phone</th>
                    <th>Chit Scheme</th>
                    <th>Cycle</th>
                    <th>Ticket</th>
                    <th>Due</th>
                    <th>Remark</th>
                    <th className="text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#eef1f6] text-[#18243a]">
                  {loading ? (
                    <tr>
                      <td colSpan="8" className="py-10 text-center text-[#5b667a]">
                        Loading pending dues...
                      </td>
                    </tr>
                  ) : filteredDefaulters.length === 0 ? (
                    <tr>
                      <td colSpan="8" className="py-10 text-center text-[#2463c7]">
                        <CheckCircle2 className="w-7 h-7 mx-auto mb-1.5" />
                        <span className="font-bold">All members have paid their due installments.</span>
                      </td>
                    </tr>
                  ) : (
                    paginatedDefaulters.map((d) => (
                      <tr key={`${d.groupId}-${d.memberId}-${d.ticketNumber}`}>
                        <td className="font-bold text-[#18243a] whitespace-nowrap">
                          {d.memberName}
                        </td>
                        <td className="font-mono text-[#5b667a] whitespace-nowrap">
                          {d.memberPhone || '—'}
                        </td>
                        <td className="font-semibold text-[#18243a] whitespace-nowrap">
                          {d.groupName}
                        </td>
                        <td>
                          <span className="px-2 py-0.5 rounded text-[11px] font-bold bg-[#edf3ff] text-[#2463c7] whitespace-nowrap">
                            {d.cycleType === 'DAILY' ? 'Daily' : 'Monthly'}
                          </span>
                        </td>
                        <td className="font-mono font-bold text-[#2463c7] whitespace-nowrap">
                          #{d.ticketNumber}
                        </td>
                        <td className="whitespace-nowrap">
                          <span className="font-bold text-[#18243a]">
                            ₹{Number(d.dueAmount).toLocaleString('en-IN')}
                          </span>
                          <span className="ml-1.5 text-[10px] font-bold text-[#5b667a]">
                            ({d.isAdminCovered ? 'Covered' : 'Unpaid'})
                          </span>
                        </td>
                        <td className="text-[#5b667a] max-w-[160px] truncate">
                          {d.agentNotes || '—'}
                        </td>
                        <td className="text-right whitespace-nowrap">
                          <div className="inline-flex items-center justify-end gap-1.5">
                            {d.isAdminCovered ? (
                              <button
                                type="button"
                                onClick={() => handleSettleAdvance(d.advanceId, d.memberName, d.dueAmount)}
                                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-[#2463c7] hover:bg-[#1e54ab] text-white font-bold text-xs cursor-pointer whitespace-nowrap"
                              >
                                <span>Mark Repaid</span>
                              </button>
                            ) : (
                              <button
                                type="button"
                                onClick={() => handleOpenAdminAdvance(d)}
                                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-[#2463c7] hover:bg-[#1e54ab] text-white font-bold text-xs cursor-pointer whitespace-nowrap"
                              >
                                <span>Add Amount</span>
                              </button>
                            )}
                            {d.memberPhone ? (
                              <a
                                href={getWhatsAppReminderUrl(d)}
                                target="_blank"
                                rel="noreferrer"
                                className="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-xl bg-slate-100 hover:bg-slate-200 dark:bg-slate-800 dark:hover:bg-slate-700 text-slate-700 dark:text-slate-300 font-semibold text-xs transition-colors"
                              >
                                <MessageCircle className="w-3.5 h-3.5 text-emerald-600" />
                                <span>WhatsApp</span>
                              </a>
                            ) : (
                              <span className="text-slate-400 italic text-[11px]">Phone Required</span>
                            )}
                          </div>
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            <Pagination
              currentPage={defaultersPage}
              totalItems={filteredDefaulters.length}
              pageSize={defaultersPageSize}
              onPageChange={setDefaultersPage}
              onPageSizeChange={setDefaultersPageSize}
            />
          </div>
        </div>
      )}

      {/* =========================================================================
          TAB 3: AUCTION & LIFT HISTORY REPORT (CHITBASE REVERSE AUCTIONS & LIFTS)
          ========================================================================= */}
      {activeTab === 'auctions' && (
        <div className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs overflow-hidden">
          <div className="p-4 border-b border-slate-200 dark:border-slate-800 flex items-center justify-between text-xs text-slate-500">
            <span className="font-semibold text-slate-800 dark:text-slate-200">
              Auction Bids & Prize Lift Disbursements ({filteredAuctions.length} Rounds)
            </span>
            <span className="font-mono text-[11px]">ChitBase Reverse Auction Rules</span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-[#f8f9fb] border-b border-[#e6eaf0] text-[#5b667a] uppercase tracking-wider font-bold text-[11px]">
                <tr>
                  <th>Cycle</th>
                  <th>Chit Scheme</th>
                  <th>Winner</th>
                  <th>Bid Discount</th>
                  <th>Commission</th>
                  <th>Dividend</th>
                  <th>Net Prize</th>
                  <th>Status</th>
                  <th className="text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#eef1f6] text-[#18243a]">
                {loading ? (
                  <tr>
                    <td colSpan="9" className="py-10 text-center text-[#5b667a]">
                      Loading auction ledger...
                    </td>
                  </tr>
                ) : filteredAuctions.length === 0 ? (
                  <tr>
                    <td colSpan="9" className="py-10 text-center text-[#5b667a]">
                      No auction rounds recorded yet.
                    </td>
                  </tr>
                ) : (
                  paginatedAuctions.map((auc) => (
                    <tr key={auc.id}>
                      <td className="whitespace-nowrap">
                        <span className="font-bold text-[#18243a]">Round #{auc.period_number}</span>
                        <span className="text-[11px] text-[#748096] ml-1.5">· {formatDate(auc.auction_date)}</span>
                      </td>
                      <td className="font-semibold text-[#18243a] whitespace-nowrap">
                        {auc.group_name}
                      </td>
                      <td className="whitespace-nowrap">
                        <span className="font-bold text-[#18243a]">{auc.winner_name}</span>
                        <span className="text-[11px] font-mono text-[#2463c7] ml-1.5">#{auc.winning_ticket_number}</span>
                      </td>
                      <td className="font-semibold text-[#18243a] whitespace-nowrap">
                        ₹{Number(auc.bid_discount).toLocaleString('en-IN')}
                      </td>
                      <td className="font-semibold text-[#5b667a] whitespace-nowrap">
                        ₹{Number(auc.foreman_commission).toLocaleString('en-IN')}
                      </td>
                      <td className="font-bold text-[#18243a] whitespace-nowrap">
                        ₹{Number(auc.dividend_per_member).toLocaleString('en-IN')}
                      </td>
                      <td className="font-extrabold text-[#2463c7] whitespace-nowrap">
                        ₹{Number(auc.net_payable_amount).toLocaleString('en-IN')}
                      </td>
                      <td>
                        <span className="inline-block px-2 py-0.5 rounded text-[11px] font-bold bg-[#edf3ff] text-[#2463c7] whitespace-nowrap">
                          {auc.payout_status}
                        </span>
                      </td>
                      <td className="text-right whitespace-nowrap">
                        <button
                          type="button"
                          onClick={() => {
                            setSelectedAuctionVoucher(auc);
                            scrollToFormOrModal('report-auction-voucher-modal');
                          }}
                          className="px-2.5 py-1 rounded-lg border border-[#dce3ed] text-[#18243a] hover:bg-[#f8f9fb] font-bold whitespace-nowrap"
                        >
                          Voucher
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>

          <Pagination
            currentPage={auctionsPage}
            totalItems={filteredAuctions.length}
            pageSize={auctionsPageSize}
            onPageChange={setAuctionsPage}
            onPageSizeChange={setAuctionsPageSize}
          />
        </div>
      )}

      {/* =========================================================================
          TAB 4: PER-CHIT SUBSCRIBER LEDGER & SETTLEMENTS (ISOLATED PER SCHEME)
          ========================================================================= */}
      {activeTab === 'members' && (
        <div className="space-y-4">
          {/* Dedicated Sub-Filters for Per-Chit Member Ledger */}
          <div className="p-4 rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs space-y-3 print:hidden">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-slate-100 dark:border-slate-800 pb-2.5">
              <div>
                <h4 className="font-bold text-slate-900 dark:text-white text-xs uppercase tracking-wider flex items-center gap-1.5 font-heading">
                  <Filter className="w-3.5 h-3.5 text-blue-600" />
                  <span>Per-Chit Member Filters</span>
                </h4>
                <p className="text-[11px] text-slate-500">
                  Each record strictly displays financial figures (Paid vs Received) for that respective chit scheme only.
                </p>
              </div>
              <span className="text-xs font-mono font-bold text-blue-600 dark:text-blue-400">
                {sortedMembers.length} Subscriber Accounts Matching
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-4 gap-2.5 text-xs">
              {/* Filter 1: Chit Type */}
              <div>
                <label className="block text-[11px] font-semibold text-slate-500 dark:text-slate-400 mb-1">
                  Chit Scheme Type
                </label>
                <select
                  value={schemeTypeFilter}
                  onChange={(e) => setSchemeTypeFilter(e.target.value)}
                  className="w-full px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-medium text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
                >
                  <option value="ALL">All Chit Types</option>
                  <option value="AUCTION_CHIT">Reverse Auction Chit</option>
                  <option value="DOUBLE_CHIT">Double Chit Scheme</option>
                </select>
              </div>

              {/* Filter 2: Cycle Frequency */}
              <div>
                <label className="block text-[11px] font-semibold text-slate-500 dark:text-slate-400 mb-1">
                  Collection Cycle
                </label>
                <select
                  value={cycleFilter}
                  onChange={(e) => setCycleFilter(e.target.value)}
                  className="w-full px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-medium text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
                >
                  <option value="ALL">All Cycles (Daily & Monthly)</option>
                  <option value="DAILY">Daily Route Collection</option>
                  <option value="MONTHLY">Monthly Cycle Scheme</option>
                </select>
              </div>

              {/* Filter 3: Member Standing */}
              <div>
                <label className="block text-[11px] font-semibold text-slate-500 dark:text-slate-400 mb-1">
                  Subscriber Standing
                </label>
                <select
                  value={standingFilter}
                  onChange={(e) => setStandingFilter(e.target.value)}
                  className="w-full px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-medium text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
                >
                  <option value="ALL">All Subscriber Standings</option>
                  <option value="PRIZED">🏆 Prized Winners Only (Prize Lifted)</option>
                  <option value="UNPRIZED">⭐ Eligible Unprized (Bidding)</option>
                  <option value="PAID">💵 Active Payers (Paid &gt; ₹0)</option>
                  <option value="ZERO_PAID">⚠️ Zero Payments (Pending Initial Dues)</option>
                  <option value="NET_GAIN">📈 Net Gainers (Received &gt; Paid)</option>
                  <option value="NET_CONTRIBUTOR">📉 Net Contributors (Paid &gt; Received)</option>
                </select>
              </div>

              {/* Filter 4: Sorting */}
              <div>
                <label className="block text-[11px] font-semibold text-slate-500 dark:text-slate-400 mb-1">
                  Sort Entries By
                </label>
                <select
                  value={memberSort}
                  onChange={(e) => setMemberSort(e.target.value)}
                  className="w-full px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-xl text-xs font-medium text-slate-800 dark:text-slate-200 focus:outline-none focus:ring-2 focus:ring-blue-600"
                >
                  <option value="TICKET_ASC">Ticket # (Low to High)</option>
                  <option value="TICKET_DESC">Ticket # (High to Low)</option>
                  <option value="PAID_DESC">Total Paid (High to Low)</option>
                  <option value="PAID_ASC">Total Paid (Low to High)</option>
                  <option value="RECEIVED_DESC">Total Received (High to Low)</option>
                  <option value="NET_DESC">Net Standing (Highest Gain)</option>
                  <option value="NAME_ASC">Member Name (A to Z)</option>
                </select>
              </div>
            </div>
          </div>

          {/* Table Container (Clean Single-View Layout, No Nested Scrollbars) */}
          <div className="rounded-2xl bg-white border border-[#e6eaf0] overflow-hidden">
            <div className="px-4 py-3 border-b border-[#e6eaf0] flex items-center justify-between text-xs">
              <span className="font-bold text-[#18243a]">
                Member Accounts ({sortedMembers.length})
              </span>
              <span className="text-[11px] font-semibold text-[#5b667a]">
                Single-page view
              </span>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#f8f9fb] border-b border-[#e6eaf0] text-[#5b667a] uppercase tracking-wider font-bold text-[11px]">
                  <tr>
                    <th>Chit Scheme</th>
                    <th>Ticket</th>
                    <th>Subscriber</th>
                    <th>Status</th>
                    <th>Paid</th>
                    <th>Prize</th>
                    <th>Dividends</th>
                    <th>Received</th>
                    <th>Net</th>
                    <th className="text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#eef1f6] text-[#18243a]">
                  {loading ? (
                    <tr>
                      <td colSpan="10" className="py-10 text-center text-[#5b667a]">
                        Loading subscriber accounts...
                      </td>
                    </tr>
                  ) : paginatedMembers.length === 0 ? (
                    <tr>
                      <td colSpan="10" className="py-10 text-center text-[#5b667a]">
                        No subscriber records match the selected filters.
                      </td>
                    </tr>
                  ) : (
                    paginatedMembers.map((m) => {
                      const isPrized = m.is_prized === 1;
                      const paid = parseFloat(m.total_paid_in_chit || 0);
                      const prize = parseFloat(m.prize_won_in_chit || 0);
                      const divs = parseFloat(m.dividends_credited_in_chit || 0);
                      const received = parseFloat(m.total_received_in_chit || 0);
                      const net = parseFloat(m.net_position_in_chit || 0);

                      return (
                        <tr key={`${m.group_id}-${m.member_id}-${m.ticket_number}`}>
                          {/* Chit Scheme (Compact Single Stack, No Split Boxes) */}
                          <td className="whitespace-nowrap">
                            <span className="font-bold text-[#18243a] block">
                              {m.group_name}
                            </span>
                            <span className="text-[11px] text-[#5b667a] font-medium">
                              {m.frequency === 'DAILY' ? 'Daily' : 'Monthly'} · {m.chit_type === 'DOUBLE_CHIT' ? 'Double' : 'Auction'}
                            </span>
                          </td>

                          {/* Ticket # */}
                          <td className="whitespace-nowrap">
                            <span className="font-mono text-xs font-bold text-[#2463c7] px-2 py-0.5 rounded bg-[#edf3ff] border border-[#cfe0fb]">
                              #{String(m.ticket_number).padStart(2, '0')}
                            </span>
                          </td>

                          {/* Subscriber */}
                          <td className="whitespace-nowrap">
                            <div className="font-bold text-[#18243a]">
                              {m.member_name || m.full_name}
                            </div>
                            <div className="text-[11px] text-[#748096] font-mono">
                              {m.member_phone || m.phone || '—'}
                            </div>
                          </td>

                          {/* Status (Single-Line Pill) */}
                          <td className="whitespace-nowrap">
                            {isPrized ? (
                              <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-[#edf3ff] text-[#2463c7] border border-[#cfe0fb] whitespace-nowrap">
                                Prized
                              </span>
                            ) : (
                              <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-bold bg-[#f8f9fb] text-[#18243a] border border-[#dce3ed] whitespace-nowrap">
                                Eligible
                              </span>
                            )}
                          </td>

                          {/* Paid */}
                          <td className="font-bold text-[#18243a] whitespace-nowrap">
                            ₹{paid.toLocaleString('en-IN')}
                          </td>

                          {/* Prize */}
                          <td className="font-semibold text-[#18243a] whitespace-nowrap">
                            ₹{prize.toLocaleString('en-IN')}
                          </td>

                          {/* Dividends */}
                          <td className="font-semibold text-[#18243a] whitespace-nowrap">
                            ₹{divs.toLocaleString('en-IN')}
                          </td>

                          {/* Received */}
                          <td className="font-bold text-[#2463c7] whitespace-nowrap">
                            ₹{received.toLocaleString('en-IN')}
                          </td>

                          {/* Net Standing */}
                          <td className="whitespace-nowrap">
                            <span className="font-bold text-[#18243a]">
                              {net > 0 ? '+' : ''}₹{net.toLocaleString('en-IN')}
                            </span>
                          </td>

                          {/* Action */}
                          <td className="text-right whitespace-nowrap">
                            <button
                              type="button"
                              onClick={() =>
                                handleOpenMemberPassbook(
                                  m.member_id || m.id,
                                  m.member_name || m.full_name,
                                  m.group_id,
                                  m.group_name,
                                  m.ticket_number
                                )
                              }
                              className="px-2.5 py-1 rounded-lg bg-[#edf3ff] border border-[#cfe0fb] text-[#2463c7] hover:bg-[#dce8ff] font-bold text-xs cursor-pointer whitespace-nowrap"
                            >
                              Statement
                            </button>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>

            <Pagination
              currentPage={membersPage}
              totalItems={sortedMembers.length}
              pageSize={membersPageSize}
              onPageChange={setMembersPage}
              onPageSizeChange={setMembersPageSize}
            />
          </div>
        </div>
      )}

      {/* =========================================================================
          MODAL: AUCTION VOUCHER & DIVIDEND BREAKDOWN
          ========================================================================= */}
      {selectedAuctionVoucher && (
        <ModalPortal
          id="report-auction-voucher-modal"
          isOpen={Boolean(selectedAuctionVoucher)}
          onClose={() => setSelectedAuctionVoucher(null)}
        >
          <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-2xl max-w-lg w-full shadow-2xl p-6 space-y-4 my-8">
            <div className="flex items-center justify-between border-b border-slate-100 dark:border-slate-800 pb-3">
              <div>
                <h3 className="font-bold text-slate-900 dark:text-white text-base">
                  Official Auction Lift Voucher
                </h3>
                <p className="text-xs text-slate-500">
                  {selectedAuctionVoucher?.group_name || 'Chit Scheme'} ({selectedAuctionVoucher?.group_code || ''}) · Month #{selectedAuctionVoucher?.period_number || ''}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelectedAuctionVoucher(null)}
                className="text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-3 text-xs">
              <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60 space-y-2">
                <div className="flex justify-between">
                  <span className="text-slate-500">Winning Subscriber:</span>
                  <strong className="text-slate-900 dark:text-white">{selectedAuctionVoucher?.winner_name || 'Subscriber'} (Ticket #{selectedAuctionVoucher?.winning_ticket_number || ''})</strong>
                </div>
                <div className="flex justify-between">
                  <span className="text-slate-500">Auction Conducted Date:</span>
                  <span className="font-mono">{formatDate(selectedAuctionVoucher?.auction_date)}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-slate-500">Gross Pool Amount:</span>
                  <span className="font-semibold">₹{Number(selectedAuctionVoucher?.total_pool_amount || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-rose-600 dark:text-rose-400 font-semibold">
                  <span>Winning Bid Discount:</span>
                  <span>- ₹{Number(selectedAuctionVoucher?.bid_discount || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-purple-600 dark:text-purple-400 font-semibold border-t border-slate-200 dark:border-slate-700 pt-1.5">
                  <span>Foreman Commission (5%):</span>
                  <span>₹{Number(selectedAuctionVoucher?.foreman_commission || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-emerald-600 dark:text-emerald-400 font-bold">
                  <span>Total Dividend Distributed:</span>
                  <span>₹{Number(selectedAuctionVoucher?.total_dividend || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-emerald-600 dark:text-emerald-400 font-semibold">
                  <span>Dividend Per Member:</span>
                  <span>₹{Number(selectedAuctionVoucher?.dividend_per_member || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-base font-extrabold text-blue-600 dark:text-blue-400 border-t border-slate-200 dark:border-slate-700 pt-2">
                  <span>Net Prize Money Disbursed:</span>
                  <span>₹{Number(selectedAuctionVoucher?.net_payable_amount || 0).toLocaleString('en-IN')}</span>
                </div>
                <div className="flex justify-between text-slate-800 dark:text-slate-200 font-semibold">
                  <span>Next Month Installment:</span>
                  <span>₹{Number(selectedAuctionVoucher?.installment_amount || selectedAuctionVoucher?.next_installment_payable || 0).toLocaleString('en-IN')}</span>
                </div>
              </div>
            </div>

            <div className="flex justify-end gap-2 pt-2 border-t border-slate-100 dark:border-slate-800">
              <button
                type="button"
                onClick={() => window.print()}
                className="px-4 py-2 rounded-xl bg-blue-600 hover:bg-blue-700 text-white font-semibold text-xs transition-colors flex items-center gap-1.5"
              >
                <Printer className="w-3.5 h-3.5" />
                <span>Print Voucher</span>
              </button>
              <button
                type="button"
                onClick={() => setSelectedAuctionVoucher(null)}
                className="px-4 py-2 rounded-xl border border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-300 hover:bg-slate-100 text-xs font-semibold"
              >
                Close
              </button>
            </div>
          </div>
        </ModalPortal>
      )}

      {/* =========================================================================
          MODAL: MEMBER PASSBOOK STATEMENT (CHITBASE PASSBOOK & INSTALLMENT LEDGER)
          ========================================================================= */}
      {selectedMemberPassbook && (
        <ModalPortal
          id="report-member-passbook-modal"
          isOpen={Boolean(selectedMemberPassbook)}
          onClose={() => {
            setSelectedMemberPassbook(null);
            setMemberPassbookData(null);
          }}
        >
          <div className="bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 rounded-2xl max-w-3xl w-full shadow-2xl p-5 sm:p-6 space-y-4 my-auto">
            <div className="flex items-center justify-between border-b border-slate-100 dark:border-slate-800 pb-3">
              <div>
                <span className="text-[10px] font-bold text-blue-600 uppercase tracking-wider font-heading">
                  ChitBase Member Statement
                </span>
                <h3 className="font-bold text-slate-900 dark:text-white text-base font-heading">
                  {selectedMemberPassbook?.name || 'Member'} — {selectedMemberPassbook?.groupName ? `${selectedMemberPassbook.groupName} Statement` : 'Passbook & Ledger'}
                </h3>
                {selectedMemberPassbook?.groupName && (
                  <p className="text-xs text-blue-600 dark:text-blue-400 font-mono mt-0.5">
                    Ticket #{selectedMemberPassbook.ticketNumber} · Isolated Chit Scheme Record
                  </p>
                )}
              </div>
              <button
                type="button"
                onClick={() => {
                  setSelectedMemberPassbook(null);
                  setMemberPassbookData(null);
                }}
                className="text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {selectedMemberPassbook?.groupName && (
              <div className="p-3 rounded-xl bg-blue-50 dark:bg-blue-950/40 border border-blue-200 dark:border-blue-900/60 text-blue-900 dark:text-blue-200 text-xs flex items-center justify-between">
                <span>
                  <strong>Respective Chit Scope:</strong> Exclusively displaying installment collections, prize lifts, and dividends for <strong>{selectedMemberPassbook.groupName}</strong>. No payments or receipts from other chits are shown.
                </span>
                <span className="font-mono font-bold ml-2 shrink-0">Ticket #{selectedMemberPassbook.ticketNumber}</span>
              </div>
            )}

            {loadingPassbook ? (
              <div className="py-12 text-center text-slate-400 text-xs">
                <RefreshCw className="w-6 h-6 animate-spin mx-auto mb-2 text-blue-600" />
                <span>Fetching subscriber passbook and dividend statements...</span>
              </div>
            ) : memberPassbookData ? (
              <div className="space-y-4 text-xs">
                {/* 4 KPI summary cards */}
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-2.5">
                  <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60">
                    <span className="text-[10px] text-slate-400 block uppercase">Total Paid in Chit</span>
                    <span className="text-sm font-extrabold text-slate-900 dark:text-white block mt-0.5 font-heading">
                      ₹{Number(memberPassbookData.summary?.totalPaid || 0).toLocaleString('en-IN')}
                    </span>
                  </div>
                  <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60">
                    <span className="text-[10px] text-slate-400 block uppercase">Dividends in Chit</span>
                    <span className="text-sm font-extrabold text-emerald-600 dark:text-emerald-400 block mt-0.5 font-heading">
                      ₹{Number(memberPassbookData.summary?.totalDividendsEarned || 0).toLocaleString('en-IN')}
                    </span>
                  </div>
                  <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60">
                    <span className="text-[10px] text-slate-400 block uppercase">Prize Won in Chit</span>
                    <span className="text-sm font-extrabold text-purple-600 dark:text-purple-400 block mt-0.5 font-heading">
                      ₹{Number(memberPassbookData.summary?.totalPrizeMoneyWon || 0).toLocaleString('en-IN')}
                    </span>
                  </div>
                  <div className="p-3 rounded-xl bg-slate-50 dark:bg-slate-800/60 border border-slate-200/80 dark:border-slate-700/60">
                    <span className="text-[10px] text-slate-400 block uppercase">Net Standing</span>
                    <span className="text-sm font-extrabold text-blue-600 dark:text-blue-400 block mt-0.5 font-heading">
                      ₹{Number(memberPassbookData.summary?.netPosition || 0).toLocaleString('en-IN')}
                    </span>
                  </div>
                </div>

                {/* Enrolled Groups (Only shown when not already scoped to a specific chit) */}
                {!selectedMemberPassbook?.groupId && (
                  <div className="space-y-1.5">
                    <h4 className="font-bold text-slate-800 dark:text-slate-200 text-xs">
                      Enrolled Chit Schemes ({memberPassbookData.enrolledGroups?.length || 0})
                    </h4>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      {memberPassbookData.enrolledGroups?.map((eg) => (
                        <div key={eg.membership_id} className="p-2.5 rounded-lg bg-slate-50 dark:bg-slate-800/60 border border-slate-200 dark:border-slate-700 flex justify-between items-center">
                          <div>
                            <span className="font-bold text-slate-900 dark:text-white block">{eg.group_name}</span>
                            <span className="text-[10px] text-slate-400 font-mono">Ticket #{eg.ticket_number} · {eg.chit_type}</span>
                          </div>
                          <span className="font-extrabold text-blue-600">₹{Number(eg.installment_amount).toLocaleString('en-IN')}</span>
                        </div>
                      ))}
                    </div>
                  </div>
                )}

                {/* Installments Ledger Table */}
                <div className="space-y-1.5">
                  <h4 className="font-bold text-slate-800 dark:text-slate-200 text-xs flex items-center justify-between font-heading">
                    <span>Installment Payment Receipts ({memberPassbookData.collections?.length || 0})</span>
                    <span className="text-[10px] text-slate-400">Strictly this chit scheme</span>
                  </h4>
                  {memberPassbookData.collections?.length === 0 ? (
                    <p className="text-xs text-slate-400 italic py-2">No payment receipts recorded for this chit yet.</p>
                  ) : (
                    <div className="rounded-xl border border-slate-200 dark:border-slate-800 max-h-48 overflow-y-auto">
                      <table className="w-full text-left text-xs">
                        <thead className="bg-slate-50 dark:bg-slate-800/60 text-slate-400 uppercase text-[10px] sticky top-0 font-heading">
                          <tr>
                            <th className="py-2 px-3">Receipt #</th>
                            <th className="py-2 px-3">Date</th>
                            <th className="py-2 px-3">Method</th>
                            <th className="py-2 px-3 font-bold text-right">Amount</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-slate-700 dark:text-slate-300">
                          {memberPassbookData.collections?.map((col) => (
                            <tr key={col.id}>
                              <td className="py-2 px-3 font-mono font-bold text-blue-600">{col.receipt_number}</td>
                              <td className="py-2 px-3 font-mono text-slate-500 text-[11px]">{formatDate(col.collection_date)}</td>
                              <td className="py-2 px-3">{col.payment_method}</td>
                              <td className="py-2 px-3 font-bold text-emerald-600 text-right">₹{Number(col.amount).toLocaleString('en-IN')}</td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  )}
                </div>

                {/* Auctions Won in this Chit */}
                {memberPassbookData.auctionsWon?.length > 0 && (
                  <div className="space-y-1.5 pt-2 border-t border-slate-100 dark:border-slate-800">
                    <h4 className="font-bold text-slate-800 dark:text-slate-200 text-xs flex items-center justify-between font-heading">
                      <span>Auction Prize Lifts Won ({memberPassbookData.auctionsWon.length})</span>
                      <span className="text-[10px] text-purple-600 font-bold">Prize Disbursed</span>
                    </h4>
                    <div className="rounded-xl border border-slate-200 dark:border-slate-800 max-h-40 overflow-y-auto">
                      <table className="w-full text-left text-xs">
                        <thead className="bg-slate-50 dark:bg-slate-800/60 text-slate-400 uppercase text-[10px] sticky top-0 font-heading">
                          <tr>
                            <th className="py-2 px-3">Date</th>
                            <th className="py-2 px-3">Round</th>
                            <th className="py-2 px-3">Bid Discount</th>
                            <th className="py-2 px-3 text-right">Net Prize Lifted</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-slate-700 dark:text-slate-300">
                          {memberPassbookData.auctionsWon.map((auc) => (
                            <tr key={auc.id}>
                              <td className="py-2 px-3 text-slate-500 font-mono text-[11px]">{formatDate(auc.auction_date)}</td>
                              <td className="py-2 px-3 font-mono">Round #{auc.period_number}</td>
                              <td className="py-2 px-3 font-semibold text-rose-600">₹{Number(auc.bid_discount).toLocaleString('en-IN')}</td>
                              <td className="py-2 px-3 font-bold text-purple-600 dark:text-purple-400 text-right">₹{Number(auc.net_payable_amount).toLocaleString('en-IN')}</td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  </div>
                )}

                {/* Individual Dividends Credited Ledger */}
                {memberPassbookData.dividendsLedger?.length > 0 && (
                  <div className="space-y-1.5 pt-2 border-t border-slate-100 dark:border-slate-800">
                    <h4 className="font-bold text-slate-800 dark:text-slate-200 text-xs flex items-center justify-between font-heading">
                      <span>Dividends Credited ({memberPassbookData.dividendsLedger.length})</span>
                      <span className="text-[10px] text-emerald-600 font-bold">0% Admin Fee Taken</span>
                    </h4>
                    <div className="rounded-xl border border-slate-200 dark:border-slate-800 max-h-40 overflow-y-auto">
                      <table className="w-full text-left text-xs">
                        <thead className="bg-slate-50 dark:bg-slate-800/60 text-slate-400 uppercase text-[10px] sticky top-0 font-heading">
                          <tr>
                            <th className="py-2 px-3">Date</th>
                            <th className="py-2 px-3">Round</th>
                            <th className="py-2 px-3 text-right">Dividend Credited</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-slate-700 dark:text-slate-300">
                          {memberPassbookData.dividendsLedger.map((div) => (
                            <tr key={div.id}>
                              <td className="py-2 px-3 text-slate-500 font-mono text-[11px]">{formatDate(div.credited_date)}</td>
                              <td className="py-2 px-3 font-mono">Round #{div.period_number}</td>
                              <td className="py-2 px-3 font-bold text-emerald-600 text-right">₹{Number(div.dividend_amount).toLocaleString('en-IN')}</td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    </div>
                  </div>
                )}
              </div>
            ) : null}

            <div className="flex justify-end gap-2 pt-3 border-t border-slate-100 dark:border-slate-800">
              <button
                type="button"
                onClick={() => window.print()}
                className="px-4 py-2 rounded-xl bg-blue-600 hover:bg-blue-700 text-white font-semibold text-xs flex items-center gap-1.5"
              >
                <Printer className="w-3.5 h-3.5" />
                <span>Print Passbook Statement</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setSelectedMemberPassbook(null);
                  setMemberPassbookData(null);
                }}
                className="px-4 py-2 rounded-xl border border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-300 text-xs font-semibold"
              >
                Close
              </button>
            </div>
          </div>
        </ModalPortal>
      )}

      {/* Admin Add Amount (Cover Due) Modal */}
      {Boolean(adminAdvanceModal) && (
        <ModalPortal
          id="report-admin-advance-modal"
          isOpen={Boolean(adminAdvanceModal)}
          onClose={() => setAdminAdvanceModal(null)}
        >
          <div className="w-full max-w-lg p-5 sm:p-6 bg-white dark:bg-slate-900 rounded-2xl shadow-2xl border border-slate-200 dark:border-slate-800 space-y-4">
            <div className="flex items-center justify-between pb-3 border-b border-slate-100 dark:border-slate-800">
              <div className="flex items-center gap-2.5">
                <div className="p-2 rounded-xl bg-blue-100 dark:bg-blue-900/60 text-blue-600 dark:text-blue-400">
                  <Coins className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-base font-extrabold text-slate-900 dark:text-white font-heading">
                    Add Amount as Admin (Cover Due)
                  </h3>
                  <span className="text-xs text-slate-500">
                    Fund unpaid installment so chit continues; tracked under Admin Pending Recovery
                  </span>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setAdminAdvanceModal(null)}
                className="p-1.5 rounded-lg text-slate-400 hover:text-slate-600 dark:hover:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-3.5 rounded-xl bg-blue-50/70 dark:bg-blue-950/40 border border-blue-200 dark:border-blue-900/60 text-xs space-y-2">
              <div className="flex justify-between items-center">
                <span className="text-slate-500 font-medium">Chit Scheme:</span>
                <span className="font-extrabold text-blue-900 dark:text-blue-300 font-heading">
                  {adminAdvanceModal.groupName} ({adminAdvanceModal.groupCode})
                </span>
              </div>
              <div className="flex justify-between items-center">
                <span className="text-slate-500 font-medium">Subscriber:</span>
                <span className="font-bold text-slate-900 dark:text-white font-heading">
                  #{adminAdvanceModal.ticketNumber} - {adminAdvanceModal.memberName} ({adminAdvanceModal.memberPhone})
                </span>
              </div>
              <div className="flex justify-between items-center">
                <span className="text-slate-500 font-medium">Cycle Type:</span>
                <span className="font-mono font-bold text-slate-700 dark:text-slate-300">
                  {adminAdvanceModal.cycleLabel || adminAdvanceModal.cycleType}
                </span>
              </div>
              <div className="flex justify-between items-center border-t border-blue-200/60 dark:border-blue-900/40 pt-1.5">
                <span className="text-rose-600 dark:text-rose-400 font-bold">Unpaid / Deficit Pending:</span>
                <span className="font-mono font-black text-rose-600 dark:text-rose-400 text-sm">
                  ₹{Number(adminAdvanceModal.dueAmount || adminAdvanceModal.expectedAmount || 0).toLocaleString('en-IN')}
                </span>
              </div>
            </div>

            <form onSubmit={handleSubmitAdminAdvance} className="space-y-4">
              <div>
                <label className="block text-xs font-bold text-slate-700 dark:text-slate-300 mb-1 font-heading">
                  Amount Added by Admin (₹) *
                </label>
                <input
                  type="number"
                  step="0.01"
                  required
                  min="1"
                  onWheel={(e) => e.target.blur()}
                  value={adminAdvanceForm.amount}
                  onChange={(e) => setAdminAdvanceForm({ ...adminAdvanceForm, amount: e.target.value })}
                  placeholder="e.g. 500"
                  className="w-full px-3.5 py-2.5 bg-white dark:bg-slate-800 border border-slate-300 dark:border-slate-700 rounded-xl text-sm font-bold text-slate-900 dark:text-white focus:ring-2 focus:ring-blue-600 focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-700 dark:text-slate-300 mb-1 font-heading">
                  Admin Payment Source / Method
                </label>
                <select
                  value={adminAdvanceForm.payment_method}
                  onChange={(e) => setAdminAdvanceForm({ ...adminAdvanceForm, payment_method: e.target.value })}
                  className="w-full px-3.5 py-2.5 bg-white dark:bg-slate-800 border border-slate-300 dark:border-slate-700 rounded-xl text-sm text-slate-900 dark:text-white focus:ring-2 focus:ring-blue-600 focus:outline-none"
                >
                  <option value="CASH">Cash (Admin Cash Outlay)</option>
                  <option value="UPI">UPI / Digital (Admin Bank)</option>
                  <option value="BANK_TRANSFER">Bank Transfer / NEFT</option>
                  <option value="CHEQUE">Cheque</option>
                </select>
              </div>

              <div>
                <label className="block text-xs font-bold text-slate-700 dark:text-slate-300 mb-1 font-heading">
                  Remarks / Audit Note
                </label>
                <input
                  type="text"
                  value={adminAdvanceForm.notes}
                  onChange={(e) => setAdminAdvanceForm({ ...adminAdvanceForm, notes: e.target.value })}
                  placeholder="e.g. Covered by Admin on behalf of subscriber"
                  className="w-full px-3.5 py-2 bg-white dark:bg-slate-800 border border-slate-300 dark:border-slate-700 rounded-xl text-xs text-slate-900 dark:text-white focus:ring-2 focus:ring-blue-600 focus:outline-none"
                />
              </div>

              <div className="p-3 rounded-xl bg-amber-50 dark:bg-amber-950/40 border border-amber-200 dark:border-amber-800/60 flex items-center gap-2 text-xs text-amber-900 dark:text-amber-200">
                <AlertTriangle className="w-4 h-4 text-amber-600 shrink-0" />
                <span>
                  This deposit will credit the chit fund ledger and record a pending recovery of ₹{Number(adminAdvanceForm.amount || 0).toLocaleString('en-IN')} against {adminAdvanceModal.memberName}.
                </span>
              </div>

              <div className="pt-2 flex items-center justify-end gap-2.5">
                <button
                  type="button"
                  onClick={() => setAdminAdvanceModal(null)}
                  className="px-4 py-2.5 rounded-xl text-xs font-bold text-slate-600 dark:text-slate-400 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={advanceSubmitting}
                  className="px-5 py-2.5 rounded-xl bg-blue-600 hover:bg-blue-700 text-white text-xs font-bold shadow-md hover:shadow-lg flex items-center gap-2 transition-all disabled:opacity-50 cursor-pointer font-heading"
                >
                  {advanceSubmitting ? (
                    <>
                      <Loader2 className="w-3.5 h-3.5 animate-spin" />
                      <span>Adding Amount...</span>
                    </>
                  ) : (
                    <span>Confirm & Add Amount</span>
                  )}
                </button>
              </div>
            </form>
          </div>
        </ModalPortal>
      )}

      {/* Custom File Name Export Modal */}
      <ExportCsvModal
        isOpen={isExportModalOpen}
        defaultFileName={`ChitFund_Report_${activeTab}_${new Date().toISOString().slice(0, 10)}.csv`}
        title={`Export ${activeTab.charAt(0).toUpperCase() + activeTab.slice(1)} Report`}
        description="Enter a custom file name before downloading your CSV report."
        onClose={() => setIsExportModalOpen(false)}
        onExport={(fileName) => handleExportCSV(fileName)}
      />

      <ConfirmModal
        isOpen={Boolean(settleConfirm)}
        onClose={() => !loading && setSettleConfirm(null)}
        onConfirm={executeSettleAdvance}
        isLoading={loading}
        title="Confirm Advance Settlement?"
        message={`Confirm that ${settleConfirm?.memberName || 'subscriber'} has repaid ₹${Number(settleConfirm?.amount || 0).toLocaleString('en-IN')}? This will settle the pending recovery.`}
        confirmLabel="Confirm Repayment"
        variant="success"
        icon={CheckCircle2}
      />
    </div>
  );
}
