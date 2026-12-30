import React, { useState } from 'react';
import { Outlet, NavLink, useNavigate, Link, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import AnimatedFinLendBackground from './AnimatedFinLendBackground';
import ErrorBoundary from './ErrorBoundary';
import ConfirmModal from './ConfirmModal';
import {
  LayoutDashboard,
  Percent,
  Users,
  Coins,
  Receipt,
  FileBarChart2,
  LogOut,
  Menu,
  X,
  Sun,
  Moon,
  Landmark,
  Layers,
  Sparkles,
  ChevronRight,
  ShieldCheck,
  UserCheck,
} from 'lucide-react';

const TITLE_MAP = {
'/interest/admin/dashboard': {
    section: 'Operations',
    title: 'Financial Overview & KPIs',
  },
'/interest/admin/schemes': {
    section: 'Configuration',
    title: 'Scheme Builder & Lending Rules',
  },
'/interest/admin/customers': {
    section: 'Directory',
    title: 'Borrowers & KYC Roster',
  },
'/interest/admin/loans': {
    section: 'Ledger',
    title: 'Loan Accounts & Repayment Ledger',
  },
'/interest/admin/collections': {
    section: 'Cash Desk',
    title: 'Daily Collections & Receipts',
  },
'/interest/admin/reports': {
    section: 'Analytics',
    title: 'Financial Statements & Audit Ledgers',
  },
'/interest/admin/users': {
    section: 'Staff',
    title: 'User Management (Agents)',
  },
'/interest/admin/agents': {
    section: 'Staff',
    title: 'User Management (Agents)',
  },
};

export default function InterestAdminLayout() {
  const { user, logout } = useAuth();
  const { isDark, toggleTheme } = useTheme();
  const navigate = useNavigate();
  const location = useLocation();
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);

  const handleConfirmLogout = async () => {
    setShowLogoutConfirm(false);
    await logout();
    navigate('/login?business=interest');
  };

  const navItems = [
    { label: 'Dashboard', path: '/interest/admin/dashboard', icon: LayoutDashboard },
    { label: 'Scheme Builder', path: '/interest/admin/schemes', icon: Percent },
    { label: 'Customers & KYC', path: '/interest/admin/customers', icon: Users },
    { label: 'Loan Accounts', path: '/interest/admin/loans', icon: Coins },
    { label: 'Collections Center', path: '/interest/admin/collections', icon: Receipt },
    { label: 'User Management (Agents)', path: '/interest/admin/users', icon: UserCheck },
    { label: 'Reports & Ledgers', path: '/interest/admin/reports', icon: FileBarChart2 },
  ];

  const currentMeta = TITLE_MAP[location.pathname] || {
    section: 'FinLend Pro',
    title: 'Lending Management',
  };

  return (
    <div className="cm-shell">
      {sidebarOpen && (
        <div
          className="fixed inset-0 z-40 bg-slate-900/40 lg:hidden"
          onClick={() => setSidebarOpen(false)}
          aria-hidden="true"
        />
      )}

      <aside
        className={`cm-side ${
          sidebarOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
        }`}
      >
        {/* Brand Header */}
        <div className="px-4 pt-3 pb-4 flex items-center justify-between border-b border-[#f0f2f5] shrink-0">
          <Link
            to="/interest/admin/dashboard"
            onClick={() => setSidebarOpen(false)}
            className="flex items-center gap-2.5"
          >
            <div className="w-8 h-8 rounded-lg bg-[#2463c7] flex items-center justify-center text-white">
              <Landmark className="w-4 h-4" />
            </div>
            <div>
              <div className="font-extrabold text-base tracking-tight text-[#18243a]">
                FINLEND <span className="text-[#2463c7]">PRO</span>
              </div>
              <span className="text-[10px] text-[#748096] font-medium block">
                Interest &amp; Lending
              </span>
            </div>
          </Link>

          <button
            type="button"
            onClick={() => setSidebarOpen(false)}
            className="lg:hidden p-1.5 rounded-lg text-slate-400 hover:text-slate-600 dark:hover:text-white"
            aria-label="Close menu"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Section Label */}
        <div className="px-4 pt-5 pb-2 text-[10px] font-black uppercase tracking-wider text-slate-400 dark:text-slate-500 font-heading">
          Lending Operations
        </div>

        {/* Navigation Items - Clean Full-Width Links */}
        <nav className="flex-1 px-3 py-1 space-y-1 overflow-y-auto">
          {navItems.map((item) => {
            const Icon = item.icon;
            return (
              <NavLink
                key={item.path}
                to={item.path}
                onClick={() => setSidebarOpen(false)}
                className={({ isActive }) =>
`flex items-center gap-3 px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold transition-colors cursor-pointer ${
                    isActive
                      ? 'bg-[#edf3ff] text-[#2463c7] font-bold border border-[#cfe0fb]'
                      : 'text-[#5b667a] hover:bg-[#f0f4fa] hover:text-[#18243a]'
                  }`
                }
              >
                {({ isActive }) => (
                  <>
                    <Icon className={`w-4 h-4 shrink-0 ${isActive ? 'text-[#2463c7]' : 'text-[#748096]'}`} />
                    <span className="truncate">{item.label}</span>
                    {isActive && (
                      <span className="ml-auto w-1.5 h-1.5 rounded-full bg-[#2463c7]" />
                    )}
                  </>
                )}
              </NavLink>
            );
          })}
        </nav>

        {/* Bottom Sidebar Footer: ChitFund Pro Switcher Card & DB Isolation Pill */}
        <div className="p-3 border-t border-slate-200/70 dark:border-white/10 bg-slate-50/50 dark:bg-white/[0.01] space-y-2 shrink-0">
          {/* Quick Business Switcher Button to ChitFund Pro */}
          <Link
            to="/admin/dashboard"
            className="flex items-center justify-between p-2.5 rounded-xl bg-emerald-50/90 dark:bg-emerald-950/40 hover:bg-emerald-100 dark:hover:bg-emerald-900/60 border border-emerald-200/80 dark:border-emerald-800/80 text-emerald-800 dark:text-emerald-300 transition-all hover:shadow-[0_4px_16px_rgba(16,185,129,0.2)] group cursor-pointer"
            title="Switch to ChitFund Pro (Chits & Auctions)"
          >
            <div className="flex items-center gap-2.5">
              <div className="w-7 h-7 rounded-lg bg-emerald-600 text-white flex items-center justify-center shadow-xs">
                <Layers className="w-4 h-4" />
              </div>
              <div className="text-left">
                <span className="block text-xs font-bold font-heading leading-tight">
                  ChitFund Pro
                </span>
                <span className="block text-[10px] text-emerald-600 dark:text-emerald-400 font-semibold leading-tight">
                  Chits & Auctions Suite
                </span>
              </div>
            </div>
            <ChevronRight className="w-4 h-4 text-emerald-600 dark:text-emerald-400 opacity-60 group-hover:opacity-100  transition-all" />
          </Link>

          {/* Isolated Database Security Badge */}
          <div className="px-2.5 py-1.5 rounded-lg bg-white/70 dark:bg-white/[0.02] border border-slate-200/60 dark:border-white/5 flex items-center gap-2 text-[10px] text-slate-500 dark:text-slate-400">
            <ShieldCheck className="w-3.5 h-3.5 text-indigo-500 shrink-0" />
            <span className="truncate">Isolated DB • Zero Data Leakage</span>
          </div>
        </div>
      </aside>

      {/* ========================================================================= */}
      {/* MAIN VIEWPORT: Docked to Sidebar, Full Width, Clean Layout                */}
      {/* ========================================================================= */}
      <div className="lg:pl-64 flex flex-col flex-1 min-h-screen relative z-10 transition-all">
        {/* Full-Width Top Navbar */}
        <header className="sticky top-0 z-30 h-16 w-full px-4 sm:px-8 flex items-center justify-between bg-white/75 dark:bg-slate-900/75  border-b border-slate-200/70 dark:border-white/10 text-slate-800 dark:text-slate-100 shadow-[0_4px_20px_rgba(0,0,0,0.02)] shrink-0">
          {/* Left: Mobile Toggle & Page Breadcrumbs */}
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setSidebarOpen(true)}
              className="lg:hidden p-2 rounded-xl text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-800 transition-colors cursor-pointer"
              aria-label="Open navigation menu"
            >
              <Menu className="w-5 h-5" />
            </button>

            <div>
              <div className="flex items-center gap-2 text-[10px] font-bold text-slate-400 dark:text-slate-500 uppercase tracking-wider font-heading">
                <span>FinLend Pro</span>
                <span>/</span>
                <span className="text-indigo-600 dark:text-indigo-400">{currentMeta.section}</span>
              </div>
              <h1 className="text-sm sm:text-base font-extrabold text-slate-900 dark:text-white font-heading tracking-tight leading-tight">
                {currentMeta.title}
              </h1>
            </div>
          </div>

          <div className="flex items-center gap-2 sm:gap-3">
            <Link
              to="/admin/dashboard"
              className="cm-btn-secondary text-xs"
              title="Switch to ChitFund Pro"
            >
              <Layers className="w-3.5 h-3.5 text-[#16845b]" />
              <span className="hidden sm:inline">ChitFund Pro</span>
            </Link>

            <div className="flex items-center gap-2 px-3 py-1.5 rounded-xl bg-[#f8f9fb] border border-[#e6eaf0]">
              <div className="w-6 h-6 rounded-md bg-[#2463c7] text-white flex items-center justify-center font-bold text-xs">
                {user?.full_name ? user.full_name[0].toUpperCase() : 'A'}
              </div>
              <div className="hidden md:block text-left text-xs">
                <span className="font-bold text-[#18243a] block leading-tight">
                  {user?.full_name || 'Administrator'}
                </span>
                <span className="text-[10px] text-[#748096] font-semibold uppercase">
                  FinLend Admin
                </span>
              </div>
            </div>

            <button
              type="button"
              onClick={() => setShowLogoutConfirm(true)}
              className="cm-btn-danger text-xs"
              title="Sign Out"
            >
              <LogOut className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">Log out</span>
            </button>
          </div>
        </header>

        <main className="cm-content py-6">
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </main>
      </div>

      <ConfirmModal
        isOpen={showLogoutConfirm}
        onClose={() => setShowLogoutConfirm(false)}
        onConfirm={handleConfirmLogout}
        title="Confirm Sign Out"
        message="Are you sure you want to end your FinLend Pro administrator session?"
        confirmLabel="Yes, Sign Out"
        cancelLabel="Stay Logged In"
        variant="danger"
        icon={LogOut}
      />
    </div>
  );
}
