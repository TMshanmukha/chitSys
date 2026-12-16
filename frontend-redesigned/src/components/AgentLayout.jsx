import React, { useState } from 'react';
import { Outlet, useLocation, Link } from 'react-router-dom';
import AgentSidebar from './AgentSidebar';
import WelcomeCelebrationModal from './WelcomeCelebrationModal';
import ErrorBoundary from './ErrorBoundary';
import NotificationBell from './NotificationBell';
import { useAuth } from '../context/AuthContext';
import { Menu, LogOut, CalendarDays } from 'lucide-react';
import ConfirmModal from './ConfirmModal';
import MobileBottomNav from './MobileBottomNav';

const AGENT_PAGE_TITLES = {
'/agent/tasks': "Today's Tasks",
'/agent/routes': 'Chit Routes',
'/agent/pending-dues': 'Pending Dues',
'/agent/day-closing': 'Day Closing',
'/agent/leaves': 'Leave Calendar',
'/agent/history': 'Collection History',
'/agent/notifications': 'Notification Center',
'/agent/profile': 'My Profile',
'/agent/dashboard': 'Agent Portal',
};

export default function AgentLayout() {
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);
  const location = useLocation();
  const { user, logout } = useAuth();

  const currentTitle = AGENT_PAGE_TITLES[location.pathname] || "Today's Tasks";

  return (
    <div className="cm-shell">
      <WelcomeCelebrationModal />
      <AgentSidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />

      <div className="cm-main">
        <div className="cm-top-wrap">
          <header className="cm-top">
            <div className="flex items-center gap-3 min-w-0">
              <button
                type="button"
                id="agent-mobile-sidebar-toggle"
                onClick={() => setSidebarOpen(!sidebarOpen)}
                aria-label="Toggle agent navigation menu"
                className="lg:hidden cm-btn-secondary px-2.5 py-2"
              >
                <Menu className="w-5 h-5" />
              </button>

              <div className="min-w-0">
                <div className="flex items-center gap-2 flex-wrap">
                  <h1>{currentTitle}</h1>
                  <span className="cm-pill hidden sm:inline-flex">Agent Portal</span>
                </div>
                <div className="cm-subtitle hidden sm:block">
                  {user?.full_name || 'Collection Agent'}
                </div>
              </div>
            </div>

            <div className="flex items-center gap-2 flex-wrap shrink-0">
              <Link to="/agent/leaves" className="hidden sm:inline-flex cm-btn-secondary text-xs">
                <CalendarDays className="w-3.5 h-3.5" />
                <span>Leaves</span>
              </Link>

              <NotificationBell />

              <Link
                to="/agent/profile"
                className="hidden sm:inline-flex items-center gap-2 px-3 py-1.5 rounded-xl bg-[#f8f9fb] border border-[#e6eaf0] text-xs font-bold text-[#18243a]"
                title="View your profile"
              >
                <div className="w-6 h-6 rounded-md bg-[#2463c7] text-white flex items-center justify-center text-[11px] font-bold">
                  {user?.full_name?.charAt(0) || 'A'}
                </div>
                <span className="truncate max-w-[110px]">{user?.full_name?.split(' ')[0]}</span>
              </Link>

              <button
                type="button"
                onClick={() => setShowLogoutConfirm(true)}
                aria-label="Logout"
                className="cm-btn-danger text-xs"
              >
                <LogOut className="w-3.5 h-3.5" />
                <span className="hidden sm:inline">Log out</span>
              </button>
            </div>
          </header>
        </div>

        <main className="cm-content">
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </main>
      </div>

      <MobileBottomNav onToggleSidebar={() => setSidebarOpen(!sidebarOpen)} />

      <ConfirmModal
        isOpen={showLogoutConfirm}
        onClose={() => setShowLogoutConfirm(false)}
        title="Confirm Agent Logout"
        message="Are you sure you want to end your active field collection session?"
        confirmLabel="Yes, Log out"
        cancelLabel="Stay Logged In"
        variant="danger"
        onConfirm={() => {
          setShowLogoutConfirm(false);
          logout();
        }}
      />
    </div>
  );
}
