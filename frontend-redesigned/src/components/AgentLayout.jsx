import React, { useState } from 'react';
import { Outlet, useLocation, useNavigate } from 'react-router-dom';
import AgentSidebar from './AgentSidebar';
import WelcomeCelebrationModal from './WelcomeCelebrationModal';
import ErrorBoundary from './ErrorBoundary';
import NotificationBell from './NotificationBell';
import { useAuth } from '../context/AuthContext';
import ConfirmModal from './ConfirmModal';
import MobileBottomNav from './MobileBottomNav';

const AGENT_PAGE_TITLES = {
  '/agent/tasks': 'Collect & Chits',
  '/agent/routes': 'Chit Schemes',
  '/agent/pending-dues': 'Pending Dues',
  '/agent/day-closing': 'Daily day close',
  '/agent/leaves': 'Leave requests',
  '/agent/history': 'Collections',
  '/agent/notifications': 'Notifications',
  '/agent/profile': 'Agent Summary',
  '/agent/dashboard': 'Collect & Chits',
};

export default function AgentLayout() {
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);
  const location = useLocation();
  const navigate = useNavigate();
  const { user, logout } = useAuth();

  const currentTitle = AGENT_PAGE_TITLES[location.pathname] || 'Dashboard';

  return (
    <div className="cm-ref shell">
      <WelcomeCelebrationModal />
      <AgentSidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />

      <main>
        <div className="top">
          <div>
            <h1 id="pageTitle">{currentTitle}</h1>
            <div className="muted">{user?.full_name || 'Collection Agent'} · Field operations</div>
          </div>

          <div className="actions no-print">
            <NotificationBell />

            <span className="userchip">
              <b>{user?.full_name || 'Agent'}</b>
              <small>Collection Agent</small>
            </span>

            <button
              type="button"
              className="secondary"
              onClick={() => setShowLogoutConfirm(true)}
            >
              Log out
            </button>

            <button
              type="button"
              className="secondary"
              onClick={() => window.location.reload()}
            >
              Refresh data
            </button>

            <button
              type="button"
              onClick={() => navigate('/agent/day-closing')}
            >
              Day close
            </button>
          </div>
        </div>

        <div id="content">
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </div>
      </main>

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
