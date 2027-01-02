import React, { useState, useEffect, useMemo } from 'react';
import { useNavigate, useLocation, Link } from 'react-router-dom';
import {
  CheckSquare,
  History,
  Banknote,
  Bell,
  Layers,
} from 'lucide-react';
import api from '../../api/client';
import { useAuth } from '../../context/AuthContext';
import { useRealtimeSync } from '../../context/RealtimeContext';
import { useNotifications } from '../../context/NotificationContext';
import { formatCurrency, formatDate, getServerYMD, onServerTimeSync } from '../../utils/interestUtils';
import { toYMD } from '../../utils/dateUtils';
import { getFriendlyErrorMessage } from '../../utils/friendlyError';
import FinLendChangePasswordModal from '../../components/interest-ui/FinLendChangePasswordModal';
import FinLendAgentDayClosingPage from './FinLendAgentDayClosingPage';
import NotificationsPage from '../NotificationsPage';
import NotificationBell from '../../components/NotificationBell';
import ConfirmModal from '../../components/ConfirmModal';
import WhatsAppNotifyModal from '../../components/WhatsAppNotifyModal';
import Pagination, { usePagination } from '../../components/Pagination';

const AGENT_TABS = [
  { key: 'collections', label: 'Collect & Loans', path: '/interest/agent/collections', icon: CheckSquare },
  { key: 'history', label: "Today's Receipts", path: '/interest/agent/history', icon: History },
  { key: 'day-closing', label: 'Day Closing', path: '/interest/agent/day-closing', icon: Banknote },
  { key: 'notifications', label: 'Notifications', path: '/interest/agent/notifications', icon: Bell, badgeKey: 'notifications' },
];

export default function InterestAgentPortalPage() {
  const { user, logout } = useAuth();
  const { unreadCount } = useNotifications();
  const navigate = useNavigate();
  const location = useLocation();

  const activeTab = useMemo(() => {
    const p = location.pathname.toLowerCase();
    if (p.includes('/history')) return 'history';
    if (p.includes('/day-closing')) return 'day-closing';
    if (p.includes('/notifications')) return 'notifications';
    return 'collections';
  }, [location.pathname]);

  const [assignedLoans, setAssignedLoans] = useState([]);
  const [summary, setSummary] = useState({ today_total: 0, today_cash: 0, today_upi: 0, today_count: 0 });
  const [recentCollections, setRecentCollections] = useState([]);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [todayStr, setTodayStr] = useState(getServerYMD());
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');

  // Filters
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState('ALL'); // ALL | PENDING | PAID | OVERDUE
  const [receiptSearch, setReceiptSearch] = useState('');
  const [receiptDate, setReceiptDate] = useState('');
  const [receiptMode, setReceiptMode] = useState('ALL');

  // Modals
  const [selectedLoan, setSelectedLoan] = useState(null);
  const [amountStr, setAmountStr] = useState('');
  const [paymentMethod, setPaymentMethod] = useState('CASH');
  const [referenceNo, setReferenceNo] = useState('');
  const [notes, setNotes] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [collectError, setCollectError] = useState('');
  const [showCollectConfirm, setShowCollectConfirm] = useState(false);
  const [lastReceipt, setLastReceipt] = useState(null);
  const [infoLoan, setInfoLoan] = useState(null);
  const [waRecipients, setWaRecipients] = useState([]);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);

  const [pwdForcedClosed, setPwdForcedClosed] = useState(false);
  const mustChangePassword = Boolean(user?.interest_profile?.must_change_password) && !pwdForcedClosed;

  const loadData = async (isManual = false, overrides = {}) => {
    const token = localStorage.getItem('chit_token') || localStorage.getItem('token');
    if (!token) {
      setLoading(false);
      setRefreshing(false);
      return;
    }
    try {
      if (isManual) setRefreshing(true);
      else setLoading(true);
      setError('');

      const activeDate = overrides.date !== undefined ? overrides.date : receiptDate;
      const activeMode = overrides.paymentMethod !== undefined ? overrides.paymentMethod : receiptMode;
      const summaryParams = {};
      if (activeDate) summaryParams.date = activeDate;
      if (activeMode && activeMode !== 'ALL') summaryParams.paymentMethod = activeMode;

      const [assignedRes, summaryRes] = await Promise.all([
        api.get('/interest/agent/assigned-customers'),
        api.get('/interest/agent/summary', { params: summaryParams }).catch(() => ({ data: { success: false } })),
      ]);

      if (assignedRes.data?.success) {
        setAssignedLoans(Array.isArray(assignedRes.data.data) ? assignedRes.data.data : []);
      }
      if (summaryRes.data?.success) {
        setSummary(summaryRes.data.data.summary || { today_total: 0, today_cash: 0, today_upi: 0, today_count: 0 });
        setRecentCollections(Array.isArray(summaryRes.data.data.recentCollections) ? summaryRes.data.data.recentCollections : []);
      }
    } catch (err) {
      if (err?.response?.status !== 401) {
        setError(getFriendlyErrorMessage(err, 'Failed to load assigned borrowers.'));
      }
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    loadData();
    const unsub = onServerTimeSync(() => setTodayStr(getServerYMD()));
    const timer = setInterval(() => {
      const nextYmd = getServerYMD();
      setTodayStr((prev) => (prev !== nextYmd ? nextYmd : prev));
    }, 15000);
    return () => {
      unsub();
      clearInterval(timer);
    };
  }, []);

  useRealtimeSync(['finlend:collections', 'finlend:loans', 'finlend:customers', 'collections', 'loans'], () => {
    loadData(true);
  });

  const handleConfirmLogout = async () => {
    setShowLogoutConfirm(false);
    await logout();
    navigate('/login?business=interest');
  };

  const totalDueToday = useMemo(
    () => assignedLoans.reduce((s, l) => s + Number(l.current_due_amount || 0), 0),
    [assignedLoans]
  );
  const dailyTarget = Number(user?.interest_profile?.daily_target || 0) || (totalDueToday + Number(summary.today_total || 0));
  const progressPercent = dailyTarget > 0 ? Math.min(100, Math.round((Number(summary.today_total || 0) / dailyTarget) * 100)) : 100;

  const filteredLoans = useMemo(() => {
    const q = search.trim().toLowerCase();
    return assignedLoans.filter((loan) => {
      const due = Number(loan.current_due_amount || 0);
      const isAdvance = loan.paid_until_date && loan.paid_until_date >= todayStr && due <= 0;
      const isOverdue = loan.oldest_pending_date && loan.oldest_pending_date < todayStr && due > 0;
      const isPaid = due <= 0 || isAdvance;

      if (filter === 'PENDING' && (isPaid || isOverdue)) return false;
      if (filter === 'PAID' && !isPaid) return false;
      if (filter === 'OVERDUE' && !isOverdue) return false;

      if (!q) return true;
      return (
        String(loan.customer_name || '').toLowerCase().includes(q) ||
        String(loan.customer_phone || '').toLowerCase().includes(q) ||
        String(loan.loan_account_number || '').toLowerCase().includes(q) ||
        String(loan.area_name || '').toLowerCase().includes(q)
      );
    });
  }, [assignedLoans, filter, search, todayStr]);

  const filteredRecentCollections = useMemo(() => {
    const q = receiptSearch.trim().toLowerCase();
    return recentCollections.filter((col) => {
      if (receiptDate && toYMD(col.collection_date || col.created_at) !== receiptDate) return false;
      if (receiptMode !== 'ALL' && String(col.payment_method || '').trim().toUpperCase() !== receiptMode) return false;
      if (!q) return true;
      return (
        String(col.customer_name || '').toLowerCase().includes(q) ||
        String(col.receipt_number || '').toLowerCase().includes(q) ||
        String(col.payment_method || '').toLowerCase().includes(q)
      );
    });
  }, [recentCollections, receiptDate, receiptMode, receiptSearch]);

  const agentLoansPg = usePagination(filteredLoans, 12, `${search}|${filter}`);
  const agentColsPg = usePagination(filteredRecentCollections, 12, `${receiptDate}|${receiptMode}|${receiptSearch}`);

  const openCollectSheet = (loan) => {
    setSelectedLoan(loan);
    const defaultAmt = Number(loan.current_due_amount || loan.installment_amount || 0);
    setAmountStr(defaultAmt > 0 ? String(defaultAmt) : '');
    setPaymentMethod('CASH');
    setReferenceNo('');
    setNotes('');
    setCollectError('');
  };

  const handleCollectFormSubmit = (e) => {
    e.preventDefault();
    const amt = parseFloat(amountStr);
    if (!amt || isNaN(amt) || amt <= 0) {
      setCollectError('Please enter a valid positive amount.');
      return;
    }
    setCollectError('');
    setShowCollectConfirm(true);
  };

  const executeCollection = async () => {
    if (!selectedLoan) return;
    const amt = parseFloat(amountStr);
    try {
      setSubmitting(true);
      setCollectError('');
      const res = await api.post('/interest/collections', {
        loan_id: selectedLoan.id,
        customer_id: selectedLoan.customer_id,
        collection_date: todayStr,
        amount: amt,
        payment_method: paymentMethod,
        reference_number: referenceNo.trim() || undefined,
        notes: notes.trim() || undefined,
      });

      if (res.data?.success) {
        setLastReceipt(res.data.receipt);
        setShowCollectConfirm(false);
        setSelectedLoan(null);
        setSuccess(`Collected ${formatCurrency(amt)} cleanly.`);
        await loadData(true);
      } else {
        setShowCollectConfirm(false);
        setCollectError(res.data?.message || 'Failed to record collection.');
      }
    } catch (err) {
      setShowCollectConfirm(false);
      setCollectError(getFriendlyErrorMessage(err, 'Failed to record collection.'));
    } finally {
      setSubmitting(false);
    }
  };

  const buildFinLendWhatsAppText = (receipt) => {
    if (!receipt) return '';
    return `Dear ${receipt.customer_name || 'Customer'},

PAYMENT RECEIPT
Loan Account: ${receipt.loan_account_number || '—'}
Amount Received: ₹${Number(receipt.amount_collected || 0).toLocaleString('en-IN')}
Payment Mode: ${receipt.payment_method || 'Cash'}
Payment Date: ${formatDate(receipt.collection_date || todayStr)}
Receipt No: ${receipt.receipt_number || 'REC'}

Thank you.
FinLend Pro`;
  };

  const currentTabTitle = AGENT_TABS.find((t) => t.key === activeTab)?.label || 'Collect & Loans';

  return (
    <div className="cm-ref shell">
      <FinLendChangePasswordModal
        isOpen={mustChangePassword}
        onClose={() => setPwdForcedClosed(true)}
        forced={true}
      />

      {/* Left Sidebar matching ChitFund Admin & Agent Sidebar (3-color system, no logo icon) */}
      <aside className="side" aria-label="FinLend Agent Sidebar">
        <div className="brand">
          <Link to="/interest/agent/collections" style={{ color: 'inherit', textDecoration: 'none' }}>
            FINLEND <span>PRO</span>
          </Link>
        </div>

        <div className="navlabel">AGENT PORTAL</div>
        <nav className="nav">
          {AGENT_TABS.map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.key;
            const showBadge = item.badgeKey === 'notifications' && unreadCount > 0;
            return (
              <button
                key={item.key}
                type="button"
                className={active ? 'active' : ''}
                onClick={() => navigate(item.path)}
              >
                <span className="nav-ico">
                  <Icon />
                </span>
                <span style={{ flex: 1 }}>{item.label}</span>
                {showBadge && <span className="pill">{unreadCount}</span>}
              </button>
            );
          })}
        </nav>

        {(user?.assigned_business === 'ALL' || user?.role === 'SUPER_ADMIN') && (
          <>
            <div className="navlabel">WORKSPACE</div>
            <nav className="nav">
              <button type="button" onClick={() => navigate('/agent/tasks')}>
                <span className="nav-ico">
                  <Layers />
                </span>
                <span style={{ flex: 1 }}>ChitFund Portal ↗</span>
              </button>
            </nav>
          </>
        )}
      </aside>

      <main>
        {/* Topbar matching Admin & ChitFund Agent Panel */}
        <div className="top">
          <div>
            <h1>{currentTabTitle}</h1>
            <div className="muted">{user?.full_name || 'Field Agent'} · FinLend collections</div>
          </div>

          <div className="actions no-print">
            <NotificationBell />

            <span className="userchip">
              <b>{user?.full_name || user?.username || 'Agent'}</b>
              <small>Collection Agent</small>
            </span>

            <button type="button" className="secondary" onClick={() => setShowLogoutConfirm(true)}>
              Log out
            </button>

            <button type="button" className="secondary" disabled={refreshing} onClick={() => loadData(true)}>
              {refreshing ? 'Refreshing...' : 'Refresh data'}
            </button>

            <button type="button" onClick={() => navigate('/interest/agent/day-closing')}>
              Day close
            </button>
          </div>
        </div>

        <div id="content">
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

          {activeTab === 'day-closing' ? (
            <FinLendAgentDayClosingPage embedded />
          ) : activeTab === 'notifications' ? (
            <NotificationsPage />
          ) : (
            <>
              {/* Summary KPI Cards matching Admin Panel */}
              <div className="cards">
                <div className="card">
                  <span className="card-scope today">Today</span>
                  <small>Cash Collected</small>
                  <div className="metric">{loading ? '...' : formatCurrency(summary.today_cash)}</div>
                </div>
                <div className="card">
                  <span className="card-scope today">Today</span>
                  <small>UPI / Online</small>
                  <div className="metric">{loading ? '...' : formatCurrency(summary.today_upi)}</div>
                </div>
                <div className="card balance-highlight">
                  <span className="card-scope today">Today</span>
                  <small>Total Collected</small>
                  <div className="metric">{loading ? '...' : formatCurrency(summary.today_total)}</div>
                  <span className="muted">{summary.today_count || 0} receipts · {progressPercent}% target</span>
                </div>
                <div className="card">
                  <span className="card-scope today">Pending</span>
                  <small>Remaining Due Today</small>
                  <div className="metric">{loading ? '...' : formatCurrency(totalDueToday)}</div>
                  <span className="muted">{assignedLoans.length} assigned loans</span>
                </div>
              </div>

              {activeTab === 'history' ? (
                <div className="panel">
                  <div className="panelhead">
                    <div>
                      <h3>Collection Receipts ({filteredRecentCollections.length})</h3>
                      <div className="muted">Confirmed loan repayments collected</div>
                    </div>
                  </div>

                  <div className="toolbar">
                    <input
                      type="search"
                      aria-label="Search receipt #, customer, or mode"
                      value={receiptSearch}
                      onChange={(e) => setReceiptSearch(e.target.value)}
                      placeholder="Search receipt #, customer, or mode..."
                    />
                    <input
                      type="date"
                      aria-label="Filter receipts by date"
                      value={receiptDate}
                      onChange={(e) => {
                        const nextDate = e.target.value;
                        setReceiptDate(nextDate);
                        loadData(true, { date: nextDate, paymentMethod: receiptMode });
                      }}
                      style={{ maxWidth: 165 }}
                    />
                    <button
                      type="button"
                      className={receiptDate === todayStr ? '' : 'secondary'}
                      onClick={() => {
                        const nextDate = receiptDate === todayStr ? '' : todayStr;
                        setReceiptDate(nextDate);
                        loadData(true, { date: nextDate, paymentMethod: receiptMode });
                      }}
                    >
                      {receiptDate === todayStr ? 'All Days' : 'Today'}
                    </button>
                    <select
                      aria-label="Filter receipts by payment mode"
                      value={receiptMode}
                      onChange={(e) => {
                        const nextMode = e.target.value;
                        setReceiptMode(nextMode);
                        loadData(true, { date: receiptDate, paymentMethod: nextMode });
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
                          <th>Receipt #</th>
                          <th>Customer</th>
                          <th>Date</th>
                          <th>Mode</th>
                          <th>Amount</th>
                          <th>Actions</th>
                        </tr>
                      </thead>
                      <tbody>
                        {loading ? (
                          <tr><td colSpan={6} className="empty">Loading receipts...</td></tr>
                        ) : filteredRecentCollections.length === 0 ? (
                          <tr><td colSpan={6} className="empty">No receipts recorded today</td></tr>
                        ) : (
                          agentColsPg.paginatedItems.map((col) => (
                            <tr key={col.id}>
                              <td><span className="pill">{col.receipt_number || 'REC'}</span></td>
                              <td><b>{col.customer_name}</b></td>
                              <td>{formatDate(col.collection_date)}</td>
                              <td><span className="pill">{col.payment_method || 'CASH'}</span></td>
                              <td className="positive"><b>{formatCurrency(col.amount_collected)}</b></td>
                              <td>
                                <div className="actions">
                                  {col.customer_phone && (
                                    <button
                                      type="button"
                                      className="secondary"
                                      onClick={() =>
                                        setWaRecipients([
                                          {
                                            key: String(col.id),
                                            name: col.customer_name || 'Customer',
                                            phone: col.customer_phone,
                                            message: buildFinLendWhatsAppText(col),
                                          },
                                        ])
                                      }
                                    >
                                      WhatsApp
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

                  <Pagination
                    currentPage={agentColsPg.currentPage}
                    totalItems={agentColsPg.totalItems}
                    pageSize={agentColsPg.pageSize}
                    onPageChange={agentColsPg.setCurrentPage}
                    onPageSizeChange={agentColsPg.setPageSize}
                  />
                </div>
              ) : (
                <div className="panel">
                  <div className="panelhead">
                    <div>
                      <h3>Assigned Borrowers ({filteredLoans.length})</h3>
                      <div className="muted">Collect daily or periodic loan instalments</div>
                    </div>
                  </div>

                  <div className="toolbar">
                    <input
                      type="search"
                      value={search}
                      onChange={(e) => setSearch(e.target.value)}
                      placeholder="Search customer, phone, or loan account..."
                    />
                    <select aria-label="Filter borrower loans by due status" value={filter} onChange={(e) => setFilter(e.target.value)}>
                      <option value="ALL">All ({assignedLoans.length})</option>
                      <option value="PENDING">Due Today</option>
                      <option value="OVERDUE">Overdue</option>
                      <option value="PAID">Paid</option>
                    </select>
                  </div>

                  <div className="tablewrap">
                    <table>
                      <thead>
                        <tr>
                          <th>Loan #</th>
                          <th>Customer</th>
                          <th>Progress</th>
                          <th>Due Today</th>
                          <th>Status</th>
                          <th>Actions</th>
                        </tr>
                      </thead>
                      <tbody>
                        {loading ? (
                          <tr><td colSpan={6} className="empty">Loading assigned borrowers...</td></tr>
                        ) : filteredLoans.length === 0 ? (
                          <tr><td colSpan={6} className="empty">No matching borrowers found</td></tr>
                        ) : (
                          agentLoansPg.paginatedItems.map((loan) => {
                            const due = Number(loan.current_due_amount || 0);
                            const isOverdue = loan.oldest_pending_date && loan.oldest_pending_date < todayStr && due > 0;
                            const isPaid = due <= 0;
                            const completedDays = Number(loan.completed_installments || 0);
                            const totalDays = Number(loan.total_installments || loan.tenure_periods || 0);
                            const balanceToClose = Number(loan.principal_outstanding || 0) + Number(loan.interest_outstanding || 0);

                            return (
                              <tr key={loan.id}>
                                <td><span className="pill">{loan.loan_account_number}</span></td>
                                <td>
                                  <b>{loan.customer_name}</b>
                                  {loan.customer_phone && <div className="muted" style={{ fontSize: 11 }}>{loan.customer_phone}</div>}
                                </td>
                                <td>{totalDays > 0 ? `${completedDays} / ${totalDays}` : 'Active'}</td>
                                <td>
                                  <b>{isPaid ? formatCurrency(balanceToClose) : formatCurrency(due)}</b>
                                  <div className="muted" style={{ fontSize: 11 }}>
                                    {isPaid ? 'Balance to close' : `Inst: ${formatCurrency(loan.installment_amount)}`}
                                  </div>
                                </td>
                                <td>
                                  <span
                                    className="pill"
                                    style={
                                      isPaid
                                        ? { background: '#effaf5', color: '#16845b', borderColor: '#cfe9dc' }
                                        : isOverdue
                                        ? { background: '#fff0f0', color: '#b34b52', borderColor: '#f7d6d8' }
                                        : undefined
                                    }
                                  >
                                    {isPaid ? 'Paid' : isOverdue ? 'Overdue' : 'Due Today'}
                                  </span>
                                </td>
                                <td>
                                  <div className="actions">
                                    <button
                                      type="button"
                                      className={isPaid ? 'secondary' : ''}
                                      onClick={() => openCollectSheet(loan)}
                                    >
                                      {isPaid ? '+ Advance' : 'Collect'}
                                    </button>
                                    <button
                                      type="button"
                                      className="secondary"
                                      onClick={() => setInfoLoan(loan)}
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
                    currentPage={agentLoansPg.currentPage}
                    totalItems={agentLoansPg.totalItems}
                    pageSize={agentLoansPg.pageSize}
                    onPageChange={agentLoansPg.setCurrentPage}
                    onPageSizeChange={agentLoansPg.setPageSize}
                  />
                </div>
              )}
            </>
          )}
        </div>
      </main>

      {/* Record Collection Modal matching Admin Panel #modal .modal > .dialog */}
      {selectedLoan && (
        <div id="modal">
          <div className="modal" onClick={(e) => { if (e.target === e.currentTarget) setSelectedLoan(null); }}>
            <div className="dialog">
              <button type="button" className="close" onClick={() => setSelectedLoan(null)}>✕</button>
              <h2>Record Loan Payment</h2>
              {collectError && (
                <div className="note" style={{ borderColor: '#f7d6d8', background: '#fff0f0', color: '#a63e3e' }}>
                  {collectError}
                </div>
              )}
              <form onSubmit={handleCollectFormSubmit}>
                <div className="formgrid">
                  <div className="field">
                    <label>Customer</label>
                    <input readOnly value={selectedLoan.customer_name || ''} />
                  </div>
                  <div className="field">
                    <label>Due today / Balance</label>
                    <input
                      readOnly
                      value={`${formatCurrency(selectedLoan.current_due_amount || 0)} · Balance ${formatCurrency(Number(selectedLoan.principal_outstanding || 0) + Number(selectedLoan.interest_outstanding || 0))}`}
                    />
                  </div>
                  <div className="field">
                    <label>Amount (₹) *</label>
                    <input
                      type="number"
                      required
                      min="1"
                      step="0.01"
                      value={amountStr}
                      onChange={(e) => setAmountStr(e.target.value)}
                      autoFocus
                    />
                  </div>
                  <div className="field">
                    <label>Payment mode *</label>
                    <select aria-label="Payment mode" value={paymentMethod} onChange={(e) => setPaymentMethod(e.target.value)}>
                      <option value="CASH">Cash</option>
                      <option value="UPI">UPI</option>
                      <option value="BANK_TRANSFER">Bank Transfer</option>
                    </select>
                  </div>
                  <div className="field">
                    <label>Reference # (optional)</label>
                    <input value={referenceNo} onChange={(e) => setReferenceNo(e.target.value)} placeholder="Optional transaction ref" />
                  </div>
                  <div className="field">
                    <label>Note (optional)</label>
                    <input value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="Optional note" />
                  </div>
                </div>
                <div className="actions">
                  <button type="submit" disabled={submitting}>
                    {submitting ? 'Saving...' : `Collect ${amountStr ? formatCurrency(amountStr) : ''}`}
                  </button>
                  <button type="button" className="secondary" onClick={() => setSelectedLoan(null)}>
                    Cancel
                  </button>
                </div>
              </form>
            </div>
          </div>
        </div>
      )}

      {/* Quick Loan Info Dialog */}
      {infoLoan && (
        <div className="app-dialog-backdrop" onClick={() => setInfoLoan(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">₹</div>
              <div className="app-dialog-head-copy">
                <h3>{infoLoan.customer_name}</h3>
                <div className="app-dialog-sub">Loan Account {infoLoan.loan_account_number}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setInfoLoan(null)} aria-label="Close">
                ✕
              </button>
            </div>

            <div className="app-dialog-kv">
              <div className="app-dialog-row">
                <span>Phone</span>
                <b>{infoLoan.customer_phone || '—'}</b>
              </div>
              <div className="app-dialog-row">
                <span>Instalment</span>
                <b>{formatCurrency(infoLoan.installment_amount)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Due Today</span>
                <b className="positive">{formatCurrency(infoLoan.current_due_amount || 0)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Principal Outstanding</span>
                <b>{formatCurrency(infoLoan.principal_outstanding || 0)}</b>
              </div>
              <div className="app-dialog-row">
                <span>Interest Outstanding</span>
                <b>{formatCurrency(infoLoan.interest_outstanding || 0)}</b>
              </div>
            </div>

            <div className="app-dialog-actions">
              <button
                type="button"
                onClick={() => {
                  const l = infoLoan;
                  setInfoLoan(null);
                  openCollectSheet(l);
                }}
              >
                Collect Payment
              </button>
              <button type="button" className="secondary" onClick={() => setInfoLoan(null)}>
                Close
              </button>
            </div>
          </section>
        </div>
      )}

      {/* Success Receipt Dialog */}
      {lastReceipt && (
        <div className="app-dialog-backdrop" onClick={() => setLastReceipt(null)}>
          <section className="app-dialog" role="dialog" aria-modal="true" onClick={(e) => e.stopPropagation()}>
            <div className="app-dialog-head">
              <div className="app-dialog-mark">✓</div>
              <div className="app-dialog-head-copy">
                <h3>Payment Recorded</h3>
                <div className="app-dialog-sub">{lastReceipt.loan_account_number}</div>
              </div>
              <button type="button" className="app-dialog-close" onClick={() => setLastReceipt(null)} aria-label="Close">
                ✕
              </button>
            </div>

            <div className="app-dialog-kv">
              <div className="app-dialog-row">
                <span>Customer</span>
                <b>{lastReceipt.customer_name}</b>
              </div>
              <div className="app-dialog-row">
                <span>Amount Collected</span>
                <b className="positive">{formatCurrency(lastReceipt.amount_collected)} ({lastReceipt.payment_method})</b>
              </div>
              <div className="app-dialog-row">
                <span>Receipt No</span>
                <b>{lastReceipt.receipt_number || '—'}</b>
              </div>
            </div>

            <div className="app-dialog-actions">
              {lastReceipt.customer_phone && (
                <button
                  type="button"
                  className="wa-btn"
                  onClick={() => {
                    const r = lastReceipt;
                    setLastReceipt(null);
                    setWaRecipients([
                      {
                        key: r.receipt_number || r.customer_phone,
                        name: r.customer_name || 'Customer',
                        phone: r.customer_phone,
                        message: buildFinLendWhatsAppText(r),
                      },
                    ]);
                  }}
                >
                  WhatsApp Receipt
                </button>
              )}
              <button type="button" className="secondary" onClick={() => setLastReceipt(null)}>
                Done
              </button>
            </div>
          </section>
        </div>
      )}

      <WhatsAppNotifyModal
        isOpen={waRecipients.length > 0}
        onClose={() => setWaRecipients([])}
        recipients={waRecipients}
      />

      <ConfirmModal
        isOpen={showCollectConfirm}
        onClose={() => !submitting && setShowCollectConfirm(false)}
        onConfirm={executeCollection}
        isLoading={submitting}
        title="Confirm Loan Collection"
        message={`Save payment of ${formatCurrency(amountStr)} (${paymentMethod}) from ${selectedLoan?.customer_name || 'borrower'}?`}
        confirmLabel="Confirm & Save"
      />

      <ConfirmModal
        isOpen={showLogoutConfirm}
        onClose={() => setShowLogoutConfirm(false)}
        onConfirm={handleConfirmLogout}
        title="Confirm Sign Out"
        message="Are you sure you want to end your FinLend Pro agent session?"
        confirmLabel="Yes, Sign Out"
        cancelLabel="Stay Logged In"
        variant="danger"
      />
    </div>
  );
}
