import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { Menu, LogOut, Plus } from 'lucide-react';
import FinLendLogo from './FinLendLogo';
import ConfirmModal from './ConfirmModal';
import NotificationBell from './NotificationBell';

export default function Navbar({ onToggleSidebar, pageTitle }) {
  const { user, logout } = useAuth();
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);

  return (
    <>
      <div className="cm-top-wrap">
        <header className="cm-top">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              id="mobile-sidebar-toggle"
              onClick={onToggleSidebar}
              aria-label="Toggle navigation menu"
              className="lg:hidden cm-btn-secondary px-2.5 py-2"
            >
              <Menu className="w-5 h-5" />
            </button>

            <div className="min-w-0">
              <h1>{pageTitle || 'Dashboard'}</h1>
              <div className="cm-subtitle hidden sm:block">
                Chit operations at a glance
              </div>
            </div>
          </div>

          <div className="flex items-center gap-2 flex-wrap">
            {(user?.role === 'SUPER_ADMIN' || user?.role === 'ADMIN') && (
              <Link
                to="/interest/home"
                className="cm-btn-secondary text-xs"
                title="Switch to FinLend Pro (Interest Business & Loans)"
              >
                <FinLendLogo size={16} variant="symbol" />
                <span className="hidden sm:inline">FinLend Pro</span>
              </Link>
            )}

            <NotificationBell />

            <div className="hidden sm:flex items-center gap-2 px-3 py-1.5 rounded-xl bg-[#f8f9fb] border border-[#e6eaf0]">
              <div className="w-6 h-6 rounded-md bg-[#2463c7] text-white flex items-center justify-center font-bold text-xs">
                {user?.full_name?.charAt(0) || 'A'}
              </div>
              <div className="text-left leading-tight">
                <div className="text-xs font-bold text-[#18243a]">
                  {user?.full_name || user?.username}
                </div>
                <div className="text-[10px] font-semibold text-[#5d687b]">
                  {user?.role === 'SUPER_ADMIN' ? 'Owner / Admin' : user?.role}
                </div>
              </div>
            </div>

            <button
              type="button"
              id="admin-logout-btn"
              onClick={() => setShowLogoutConfirm(true)}
              aria-label="Log out"
              className="cm-btn-secondary text-xs"
            >
              <LogOut className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">Log out</span>
            </button>

            <Link
              to="/admin/collections"
              className="cm-btn-primary text-xs"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>Add collection</span>
            </Link>
          </div>
        </header>
      </div>

      <ConfirmModal
        isOpen={showLogoutConfirm}
        onClose={() => setShowLogoutConfirm(false)}
        onConfirm={logout}
        title="Confirm Sign Out"
        message="Are you sure you want to end your administrator session?"
        confirmLabel="Yes, Sign Out"
        cancelLabel="Stay Logged In"
        variant="danger"
        icon={LogOut}
        subtext="Active collections and database changes are already saved."
      />
    </>
  );
}
