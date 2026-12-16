import React, { useState, useEffect } from 'react';
import { useAuth } from '../context/AuthContext';
import { useRealtimeSync } from '../context/RealtimeContext';
import api from '../api/client';
import {
  Layers,
  Users,
  UserCheck,
  Receipt,
  PlusCircle,
  MapPin,
  CheckCircle2,
  Wallet,
  Smartphone,
  ArrowRight,
  TrendingUp,
  Gavel,
  Compass,
  Coins,
  Split,
  Radio,
  Eye,
  RefreshCw,
  Clock,
  Filter,
  RotateCcw,
  Calendar,
  Sparkles,
  Target,
  AlertCircle,
  Award,
  Search,
} from 'lucide-react';
import { Link } from 'react-router-dom';
import { formatDate, formatTime, getServerDate } from '../utils/dateUtils';
import Pagination from '../components/Pagination';
import ShowMoreText from '../components/ShowMoreText';
import { smoothScrollTo } from '../utils/scrollHelper';

export default function AdminDashboard() {
  const { user } = useAuth();
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [lastUpdated, setLastUpdated] = useState(getServerDate());

  // Pagination states for dashboard overview tables
  const [groupsPage, setGroupsPage] = useState(1);
  const [groupsPageSize, setGroupsPageSize] = useState(5);
  const [recentCollPage, setRecentCollPage] = useState(1);
  const [recentCollPageSize, setRecentCollPageSize] = useState(5);

  const [overviewFilters, setOverviewFilters] = useState({
    groupId: '',
    startDate: '',
    endDate: '',
    frequency: '',
    agentId: '',
  });

  const fetchDashboard = async (isManual = false, filters = overviewFilters) => {
    try {
      if (isManual) setRefreshing(true);
      else setLoading(true);

      const params = Object.fromEntries(Object.entries(filters).filter(([, val]) => Boolean(val)));
      const res = await api.get('/admin/overview', { params });
      if (res.data?.success) {
        setData(res.data.data);
        setLastUpdated(getServerDate());
      }
    } catch (err) {
      console.error('Failed to load dashboard overview:', err);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  const updateFilter = (key, value) => {
    const updated = { ...overviewFilters, [key]: value };
    setOverviewFilters(updated);
    setGroupsPage(1);
    setRecentCollPage(1);
    fetchDashboard(true, updated);
  };

  const setQuickFrequency = (freq) => {
    const updated = { ...overviewFilters, frequency: freq };
    setOverviewFilters(updated);
    setGroupsPage(1);
    setRecentCollPage(1);
    fetchDashboard(true, updated);
  };

  const clearAllFilters = () => {
    const reset = { groupId: '', startDate: '', endDate: '', frequency: '', agentId: '' };
    setOverviewFilters(reset);
    setGroupsPage(1);
    setRecentCollPage(1);
    fetchDashboard(true, reset);
  };

  useEffect(() => {
    fetchDashboard(false);
  }, []);

  useRealtimeSync(['auctions', 'collections', 'groups', 'members', 'agents', 'day_closing', 'commissions'], () => {
    fetchDashboard(true);
  });

  const totalGroups = Number(data?.totalGroups) || 0;
  const dailyChitGroups = Number(data?.dailyChitGroups ?? data?.dailyRoutes) || 0;
  const auctionChitGroups = Number(data?.monthlyChitGroups ?? data?.auctionChitGroups ?? data?.monthlyRoutes) || 0;
  const doubleChitGroups = Number(data?.doubleChitGroups) || 0;
  const totalMembers = Number(data?.totalMembers) || 0;
  const totalAgents = Number(data?.totalAgents) || 0;
  const todayCash = parseFloat(data?.todayCash || 0) || 0;
  const todayOnline = parseFloat(data?.todayOnline || 0) || 0;
  const todayAdvanceTotal = parseFloat(data?.todayAdvanceTotal || 0) || 0;
  const todayTotal = parseFloat(data?.todayTotal || 0) || 0;
  const expectedTarget = parseFloat(data?.expectedDailyTarget || 0) || 0;
  const progressPercent = expectedTarget > 0 ? Math.min(Math.round((todayTotal / expectedTarget) * 100), 100) : 0;
  const dailyOverview = {
    target: parseFloat(data?.dailyOverview?.target ?? expectedTarget) || 0,
    cash: parseFloat(data?.dailyOverview?.cash ?? todayCash) || 0,
    online: parseFloat(data?.dailyOverview?.online ?? todayOnline) || 0,
    total: parseFloat(data?.dailyOverview?.total ?? todayTotal) || 0,
    progressPercent: Number(data?.dailyOverview?.progressPercent ?? progressPercent) || 0,
  };
  const monthlyOverview = {
    target: parseFloat(data?.monthlyOverview?.target ?? data?.expectedMonthlyTarget ?? 0) || 0,
    cash: parseFloat(data?.monthlyOverview?.cash ?? 0) || 0,
    online: parseFloat(data?.monthlyOverview?.online ?? 0) || 0,
    total: parseFloat(data?.monthlyOverview?.total ?? 0) || 0,
    progressPercent: Number(data?.monthlyOverview?.progressPercent ?? 0) || 0,
  };
  const totalAuctionsCount = Number(data?.totalAuctionsCount) || 0;
  const totalDividendsGenerated = parseFloat(data?.totalDividendsGenerated || 0) || 0;
  const totalPrizeMoneyDisbursed = parseFloat(data?.totalPrizeMoneyDisbursed || 0) || 0;
  const recentCollections = Array.isArray(data?.recentCollections) ? data.recentCollections.filter(Boolean) : [];
  const groupsList = Array.isArray(data?.groupsList) ? data.groupsList.filter(Boolean) : [];
  const agentsSummary = Array.isArray(data?.agentsSummary) ? data.agentsSummary.filter(Boolean) : [];

  const paginatedGroups = groupsList.slice(
    (groupsPage - 1) * groupsPageSize,
    groupsPage * groupsPageSize
  );

  const paginatedCollections = recentCollections.slice(
    (recentCollPage - 1) * recentCollPageSize,
    recentCollPage * recentCollPageSize
  );

  return (
    <div className="space-y-5">
      {/* Top Operations Header Bar */}
      <div className="cm-panel flex flex-col sm:flex-row sm:items-center justify-between gap-4 my-0">
        <div>
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-[11px] font-bold text-[#2463c7] uppercase tracking-wider">
              ChitFund Pro Workspace
            </span>
            <span className="text-[#cbd5e1]">·</span>
            <span className="text-[11px] font-mono text-[#748096] flex items-center gap-1">
              <Clock className="w-3 h-3 text-[#16845b]" />
              Synced {formatTime(lastUpdated)}
            </span>
          </div>
          <h2 className="text-xl sm:text-2xl font-bold text-[#18243a] mt-0.5">
            Welcome, {user?.full_name || 'Administrator'}
          </h2>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => fetchDashboard(true)}
            disabled={refreshing}
            className="cm-btn-secondary text-xs"
            title="Refresh Metrics"
          >
            <RefreshCw className="w-3.5 h-3.5" />
            <span>{refreshing ? 'Refreshing...' : 'Refresh'}</span>
          </button>
          <Link to="/admin/tracking" className="cm-btn-secondary text-xs">
            <Compass className="w-3.5 h-3.5 text-[#16845b]" />
            <span>Live Tracking</span>
          </Link>
          <Link to="/admin/auctions" className="cm-btn-secondary text-xs">
            <Gavel className="w-3.5 h-3.5 text-[#2463c7]" />
            <span>Auctions</span>
          </Link>
          <Link to="/admin/chit-groups" className="cm-btn-primary text-xs">
            <PlusCircle className="w-3.5 h-3.5" />
            <span>New Scheme</span>
          </Link>
        </div>
      </div>

      {/* Primary Collection & Cash Highlights (Calm Reference Cards) */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="cm-card cm-balance-highlight">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5a6880] uppercase tracking-wider">
              Today&apos;s Receipts
            </span>
            <Wallet className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="cm-metric text-[#1d54af]">
            {loading ? '...' : `₹${todayTotal.toLocaleString('en-IN')}`}
          </div>
          <div className="text-[11px] text-[#748096] mt-1">
            Flexible any-amount collections
          </div>
        </div>

        <div className="cm-card cm-carry-highlight">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5a6880] uppercase tracking-wider">
              Cash &amp; UPI Split
            </span>
            <CheckCircle2 className="w-4 h-4 text-[#16845b]" />
          </div>
          <div className="cm-metric text-[#16845b]">
            {loading ? '...' : `₹${todayTotal.toLocaleString('en-IN')}`}
          </div>
          {todayAdvanceTotal > 0 && (
            <div className="text-[11px] font-semibold text-[#16845b] mt-0.5">
              Incl. ₹{todayAdvanceTotal.toLocaleString('en-IN')} Advance
            </div>
          )}
          <div className="flex items-center gap-2 mt-2 pt-2 border-t border-[#dcefe5] text-[11px] font-semibold">
            <span className="text-[#16845b]">Cash: ₹{todayCash.toLocaleString('en-IN')}</span>
            <span className="text-[#cbd5e1]">|</span>
            <span className="text-[#2463c7]">UPI: ₹{todayOnline.toLocaleString('en-IN')}</span>
          </div>
        </div>

        <div className="cm-card">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-bold text-[#5a6880] uppercase tracking-wider">
              Pending Recoveries
            </span>
            <AlertCircle className="w-4 h-4 text-[#b57b14]" />
          </div>
          <div className="cm-metric text-[#9e6811]">
            {loading ? '...' : `₹${Number(data?.totalPendingAdvances || 0).toLocaleString('en-IN')}`}
          </div>
          <div className="text-[11px] text-[#748096] mt-1">
            Admin-covered installment advances
          </div>
        </div>
      </div>

      {/* Scheme, People & Auction KPIs */}
      <div className="cm-cards my-0">
        <div className="cm-card">
          <div className="flex items-center justify-between">
            <small className="text-[11px] font-bold text-[#748096] uppercase">Total Schemes</small>
            <Layers className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="cm-metric">{loading ? '...' : totalGroups}</div>
          <div className="text-[11px] text-[#748096] mt-1">
            {dailyChitGroups} Daily · {auctionChitGroups} Monthly
          </div>
        </div>

        <Link to="/admin/agents" className="cm-card hover:border-[#2463c7] block">
          <div className="flex items-center justify-between">
            <small className="text-[11px] font-bold text-[#748096] uppercase">Route Agents</small>
            <UserCheck className="w-4 h-4 text-[#16845b]" />
          </div>
          <div className="cm-metric">{loading ? '...' : totalAgents}</div>
          <div className="text-[11px] font-semibold text-[#2463c7] mt-1 flex items-center gap-1">
            <span>View Agents</span>
            <ArrowRight className="w-3 h-3" />
          </div>
        </Link>

        <Link to="/admin/members" className="cm-card hover:border-[#2463c7] block">
          <div className="flex items-center justify-between">
            <small className="text-[11px] font-bold text-[#748096] uppercase">Registered Members</small>
            <Users className="w-4 h-4 text-[#2463c7]" />
          </div>
          <div className="cm-metric">{loading ? '...' : totalMembers}</div>
          <div className="text-[11px] font-semibold text-[#2463c7] mt-1 flex items-center gap-1">
            <span>View Members</span>
            <ArrowRight className="w-3 h-3" />
          </div>
        </Link>

        <Link to="/admin/auctions" className="cm-card hover:border-[#2463c7] block">
          <div className="flex items-center justify-between">
            <small className="text-[11px] font-bold text-[#748096] uppercase">Auctions Completed</small>
            <Gavel className="w-4 h-4 text-[#9e6811]" />
          </div>
          <div className="cm-metric">{loading ? '...' : (Number(data?.monthlyAuctionsCount || totalAuctionsCount) || 0)}</div>
          <div className="text-[11px] text-[#748096] mt-1">
            Today: {Number(data?.todayAuctionsCount) || 0} · Daily: {Number(data?.dailyAuctionsCount) || 0}
          </div>
        </Link>
      </div>

      {/* Workspace Shortcuts (Reference Action Hub) & Route Summary */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div className="lg:col-span-2 cm-panel my-0 space-y-4">
          <div className="cm-panelhead mb-0">
            <div>
              <span className="text-[10px] font-extrabold tracking-widest text-[#2463c7] uppercase">
                Workspace Shortcuts
              </span>
              <h3 className="mt-0.5">What would you like to manage?</h3>
            </div>
            <Link to="/admin/reports" className="cm-btn-secondary text-xs">
              <span>View Full Reports</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <Link
              to="/admin/chit-groups"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#edf3ff] text-[#2463c7] flex items-center justify-center shrink-0">
                  <Layers className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Chit Schemes</div>
                  <div className="text-[11px] text-[#748096] font-normal">Create or manage chit groups</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>

            <Link
              to="/admin/members"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#effaf5] text-[#16845b] flex items-center justify-center shrink-0">
                  <Users className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Member Passbooks</div>
                  <div className="text-[11px] text-[#748096] font-normal">Enrollments &amp; balance ledgers</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>

            <Link
              to="/admin/collections"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#edf3ff] text-[#2463c7] flex items-center justify-center shrink-0">
                  <Receipt className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Field Collections</div>
                  <div className="text-[11px] text-[#748096] font-normal">Record cash or UPI payments</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>

            <Link
              to="/admin/auctions"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#fff8e8] text-[#9e6811] flex items-center justify-center shrink-0">
                  <Gavel className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Auctions &amp; Dividends</div>
                  <div className="text-[11px] text-[#748096] font-normal">Winners, bids &amp; carry-forward</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>

            <Link
              to="/admin/agents"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#f3f6fb] text-[#2463c7] flex items-center justify-center shrink-0">
                  <UserCheck className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Collection Agents</div>
                  <div className="text-[11px] text-[#748096] font-normal">Manage staff accounts &amp; leaves</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>

            <Link
              to="/admin/day-reviews"
              className="flex items-center justify-between p-3.5 rounded-xl bg-[#f8f9fb] hover:bg-[#edf3ff] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
            >
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-[#effaf5] text-[#16845b] flex items-center justify-center shrink-0">
                  <CheckCircle2 className="w-4 h-4" />
                </div>
                <div>
                  <div className="font-bold">Day Close Approvals</div>
                  <div className="text-[11px] text-[#748096] font-normal">Verify cash handovers from agents</div>
                </div>
              </div>
              <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
            </Link>
          </div>
        </div>

        {/* Clean Route Tracking Card (No Dark Canvas / No Ping Animations) */}
        <div className="cm-panel my-0 flex flex-col justify-between space-y-4">
          <div className="cm-panelhead mb-0">
            <div className="flex items-center gap-2">
              <Compass className="w-4 h-4 text-[#16845b]" />
              <h3>Route &amp; Territory Map</h3>
            </div>
            <span className="cm-pill">2D Overview</span>
          </div>

          <div className="p-4 rounded-xl bg-[#f8f9fb] border border-[#e6eaf0] space-y-2 text-xs text-[#5d687b]">
            <div className="flex items-center justify-between font-semibold text-[#18243a]">
              <span>Active Daily Schemes</span>
              <span>{dailyChitGroups}</span>
            </div>
            <div className="flex items-center justify-between font-semibold text-[#18243a]">
              <span>Active Monthly Schemes</span>
              <span>{auctionChitGroups}</span>
            </div>
            <div className="flex items-center justify-between font-semibold text-[#18243a]">
              <span>Double Draw Schemes</span>
              <span>{doubleChitGroups}</span>
            </div>
          </div>

          <Link to="/admin/tracking" className="cm-btn-primary w-full text-xs">
            <span>Open Route Tracking</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>
      </div>

      {/* Active Groups Overview Table with Automatic Window Move */}
      <div id="dashboard-schemes-table" className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs overflow-hidden scroll-mt-6">
        <div className="p-5 border-b border-slate-200 dark:border-slate-800 flex items-center justify-between">
          <div>
            <h3 className="font-bold text-slate-900 dark:text-white text-base">
              Active Chit Schemes ({groupsList.length})
            </h3>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Running schemes from MySQL database
            </p>
          </div>
          <Link
            to="/admin/chit-groups"
            className="text-xs font-semibold text-blue-600 dark:text-blue-400 hover:underline flex items-center gap-1"
          >
            <span>Manage All Groups</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#f8f9fb] text-[#5b667a] uppercase tracking-wider font-semibold border-b border-[#e6eaf0]">
              <tr>
                <th>Scheme Code</th>
                <th className="py-3 px-4">Group Name</th>
                <th className="py-3 px-4">Chit Scheme Type</th>
                <th className="py-3 px-4">Route Track</th>
                <th className="py-3 px-4">Location</th>
                <th className="py-3 px-4">Installment</th>
                <th className="py-3 px-4">Enrolled Members</th>
                <th className="py-3 px-4">Collection Access</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-slate-700 dark:text-slate-300">
              {groupsList.length === 0 ? (
                <tr>
                  <td colSpan="8" className="py-8 text-center text-slate-500 dark:text-slate-400">
                    No active chit groups created yet. Click "New Scheme" to start your first scheme.
                  </td>
                </tr>
              ) : (
                paginatedGroups.map((group) => {
                  if (!group) return null;
                  return (
                    <tr key={group.id} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/40 transition-colors">
                      <td className="py-3 px-4 font-semibold text-blue-600 dark:text-blue-400 font-mono">
                        {group.group_code || '-'}
                      </td>
                      <td className="py-3 px-4 font-semibold text-slate-900 dark:text-white">
                        {group.group_name || 'Unnamed Chit Scheme'}
                      </td>
                      <td className="whitespace-nowrap">
                        <span className="inline-flex items-center px-2 py-0.5 rounded text-[11px] font-bold uppercase bg-[#edf3ff] text-[#2463c7]">
                          {group.chit_type === 'DAILY_CHIT'
                            ? 'Daily Chit'
                            : group.chit_type === 'DOUBLE_CHIT'
                            ? 'Double Chit'
                            : 'Auction Chit'}
                        </span>
                      </td>
                      <td className="py-3 px-4">
                        <span className="inline-block px-2 py-0.5 rounded text-[10px] font-semibold uppercase bg-slate-100 dark:bg-slate-800 text-slate-600 dark:text-slate-300">
                          {group.route_category === 'DAILY_ROUTE' ? 'Daily Route' : 'Monthly Route'}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-slate-600 dark:text-slate-400 flex items-center gap-1.5">
                        <MapPin className="w-3.5 h-3.5 text-slate-400 shrink-0" />
                        <span>{group.location_name || '-'}</span>
                      </td>
                      <td className="py-3 px-4 font-semibold text-slate-900 dark:text-white">
                        ₹{(parseFloat(group.installment_amount) || 0).toLocaleString('en-IN')}
                      </td>
                      <td className="py-3 px-4 font-medium text-slate-800 dark:text-slate-200">
                        {group.enrolled_members || 0} Members
                      </td>
                      <td className="py-3 px-4 text-slate-600 dark:text-slate-400">
                        <span className="inline-flex items-center gap-1 text-[11px] px-2 py-0.5 rounded-md bg-emerald-50 dark:bg-emerald-950/40 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-800 font-medium">
                          All Field Agents
                        </span>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        <Pagination
          currentPage={groupsPage}
          totalItems={groupsList.length}
          pageSize={groupsPageSize}
          onPageChange={(page) => {
            setGroupsPage(page);
            smoothScrollTo('dashboard-schemes-table', { offset: 32, behavior: 'smooth' });
          }}
          onPageSizeChange={setGroupsPageSize}
          pageSizeOptions={[5, 10, 20]}
        />
      </div>

      {/* Recent Collections Table with Automatic Window Move */}
      <div id="dashboard-collections-table" className="rounded-2xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-800 shadow-xs overflow-hidden scroll-mt-6">
        <div className="p-5 border-b border-slate-200 dark:border-slate-800 flex items-center justify-between">
          <div>
            <h3 className="font-bold text-slate-900 dark:text-white text-base">
              Recent Collections ({recentCollections.length})
            </h3>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Latest payment records stored in MySQL
            </p>
          </div>
          <Link
            to="/admin/collections"
            className="text-xs font-semibold text-blue-600 dark:text-blue-400 hover:underline flex items-center gap-1"
          >
            <span>All Collections</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#f8f9fb] text-[#5b667a] uppercase tracking-wider font-semibold border-b border-[#e6eaf0]">
              <tr>
                <th>Receipt No.</th>
                <th className="py-3 px-4">Member Name</th>
                <th className="py-3 px-4">Chit Group</th>
                <th className="py-3 px-4">Amount</th>
                <th className="py-3 px-4">Method</th>
                <th className="py-3 px-4">Collector</th>
                <th className="py-3 px-4">Time</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-slate-800 text-slate-700 dark:text-slate-300">
              {recentCollections.length === 0 ? (
                <tr>
                  <td colSpan="7" className="py-8 text-center text-slate-500 dark:text-slate-400">
                    No collection records yet today. Go to "Collections" to record payments.
                  </td>
                </tr>
              ) : (
                paginatedCollections.map((c) => {
                  if (!c) return null;
                  return (
                    <tr key={c.id} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/40 transition-colors">
                      <td className="py-3 px-4 font-mono font-medium text-blue-600 dark:text-blue-400">
                        {c.receipt_number || '-'}
                      </td>
                      <td className="py-3 px-4 font-semibold text-slate-900 dark:text-white">
                        {c.member_name || 'Subscriber'}
                      </td>
                      <td className="py-3 px-4 text-slate-600 dark:text-slate-400">
                        {c.group_name || 'Scheme'} {c.group_code ? `(${c.group_code})` : ''}
                      </td>
                      <td className="py-3 px-4 font-bold text-slate-900 dark:text-white">
                        ₹{(parseFloat(c.amount) || 0).toLocaleString('en-IN')}
                      </td>
                      <td className="py-3 px-4">
                        <span
                          className={`inline-block px-2 py-0.5 rounded text-[10px] font-semibold uppercase ${c.payment_method === 'CASH'
                            ? 'bg-emerald-50 text-emerald-700 dark:bg-emerald-950/60 dark:text-emerald-300'
                            : 'bg-blue-50 text-blue-700 dark:bg-blue-950/60 dark:text-blue-300'
                            }`}
                        >
                          {c.payment_method || 'CASH'}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-slate-600 dark:text-slate-400">
                        {c.agent_name || 'Admin'}
                      </td>
                      <td className="py-3 px-4 text-slate-500 font-mono whitespace-nowrap">
                        {formatDate(c.collection_date || c.created_at)} {c.collection_time ? `· ${formatTime(c.collection_time)}` : ''}
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>

        <Pagination
          currentPage={recentCollPage}
          totalItems={recentCollections.length}
          pageSize={recentCollPageSize}
          onPageChange={(page) => {
            setRecentCollPage(page);
            smoothScrollTo('dashboard-collections-table', { offset: 32, behavior: 'smooth' });
          }}
          onPageSizeChange={setRecentCollPageSize}
          pageSizeOptions={[5, 10, 20]}
        />
      </div>
    </div>
  );
}
