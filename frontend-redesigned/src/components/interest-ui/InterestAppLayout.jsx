import React, { useState } from 'react';
import { Outlet, Link, useNavigate, useLocation } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';
import ErrorBoundary from '../ErrorBoundary';
import DesktopRail from './DesktopRail';
import BottomNav from './BottomNav';
import FinLendChangePasswordModal from './FinLendChangePasswordModal';
import NotificationBell from '../NotificationBell';
import ConfirmModal from '../ConfirmModal';
import { LogOut, Layers } from 'lucide-react';

const INTEREST_TITLES = {
'/interest/home': 'FinLend Overview',
'/interest/collect': 'Daily Collections',
'/interest/customers': 'Borrowers & Customers',
'/interest/reports': 'Lending Reports',
'/interest/notifications': 'Notification Center',
'/interest/day-closing': 'Day Closing',
'/interest/day-closings': 'Day Close Approvals',
'/interest/more': 'More & Configuration',
'/interest/more/loan-types': 'Loan Schemes',
'/interest/more/users': 'Staff & Agents',
'/interest/more/agents': 'Staff & Agents',
};

export default function InterestAppLayout() {
  const { user, logout } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [pwdForcedClosed, setPwdForcedClosed] = useState(false);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);

  const mustChangePassword =
    Boolean(user?.interest_profile?.must_change_password) && !pwdForcedClosed;

  const handleConfirmLogout = async () => {
    setShowLogoutConfirm(false);
    await logout();
    navigate('/login?business=interest');
  };

  const pageTitle =
    INTEREST_TITLES[location.pathname] ||
    (location.pathname.startsWith('/interest/customers/') ? 'Customer Passbook' : 'FinLend Pro');

  return (
    <div className="cm-shell">
      <FinLendChangePasswordModal
        isOpen={mustChangePassword}
        onClose={() => setPwdForcedClosed(true)}
        forced={true}
      />

      <DesktopRail />

      <div className="flex-1 md:ml-[258px] md:w-[calc(100%-258px)] flex flex-col min-w-0 bg-[#f5f6f8]">
        {/* Unified Calm Porcelain Sticky Header */}
        <div className="cm-top-wrap">
          <header className="cm-top">
            <div className="flex items-center gap-3 min-w-0">
              <div className="min-w-0">
                <h1>{pageTitle}</h1>
                <div className="cm-subtitle hidden sm:block">
                  Interest &amp; loan operations workspace
                </div>
              </div>
            </div>

            <div className="flex items-center gap-2 shrink-0">
              <Link
                to="/admin/dashboard"
                className="hidden sm:inline-flex cm-btn-secondary text-xs"
                title="Switch to ChitFund Pro"
              >
                <Layers className="w-3.5 h-3.5 text-[#2463c7]" />
                <span>ChitFund Pro</span>
              </Link>

              <NotificationBell />

              <button
                type="button"
                onClick={() => setShowLogoutConfirm(true)}
                className="cm-btn-secondary text-xs"
                aria-label="Logout"
              >
                <LogOut className="w-3.5 h-3.5" />
                <span className="hidden sm:inline">Log out</span>
              </button>
            </div>
          </header>
        </div>

        <main className="cm-content pb-24 md:pb-10">
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </main>
      </div>

      <BottomNav />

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
        subtext="Active loan and collection records are already saved."
      />
    </div>
  );
}
