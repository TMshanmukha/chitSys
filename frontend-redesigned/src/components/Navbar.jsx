import React, { useState, useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { LogOut } from 'lucide-react';
import ConfirmModal from './ConfirmModal';
import NotificationBell from './NotificationBell';

export default function Navbar({ onToggleSidebar, pageTitle }) {
  const { user, logout } = useAuth();
  const location = useLocation();
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);
  const [searchText, setSearchText] = useState('');

  const isDashboard = location.pathname === '/admin/dashboard';

  useEffect(() => {
    setSearchText('');
    document.querySelectorAll('#content tr, #content .card').forEach((el) => {
      el.style.display = '';
    });
  }, [location.pathname]);

  const applyPageSearch = (val) => {
    const q = String(val ?? searchText).trim().toLowerCase();
    document.querySelectorAll('#content tr').forEach((el) => {
      if (el.closest('thead')) return;
      el.style.display = !q || el.innerText.toLowerCase().includes(q) ? '' : 'none';
    });
    document.querySelectorAll('#content .card').forEach((el) => {
      el.style.display = !q || el.innerText.toLowerCase().includes(q) ? '' : 'none';
    });
  };

  return (
    <>
      <div className="top">
        <div>
          <h1 id="pageTitle">{pageTitle || 'Dashboard'}</h1>
          <div className="muted">Chit operations at a glance</div>
        </div>

        <div className="actions no-print">
          {!isDashboard && (
            <span className="top-search" id="topSearch">
              <input
                id="pageSearchInput"
                type="search"
                aria-label="Search this page"
                value={searchText}
                onChange={(e) => {
                  setSearchText(e.target.value);
                  applyPageSearch(e.target.value);
                }}
                onKeyDown={(e) => {
                  if (e.key === 'Enter') applyPageSearch(searchText);
                }}
                placeholder="Search this page..."
              />
              <button type="button" className="secondary" id="pageSearchBtn" onClick={() => applyPageSearch(searchText)}>
                Search
              </button>
            </span>
          )}

          <button
            type="button"
            id="mobile-sidebar-toggle"
            onClick={onToggleSidebar}
            aria-label="Toggle navigation menu"
            className="secondary lg:hidden"
          >
            Menu
          </button>

          <NotificationBell />

          <span className="userchip" id="userChip">
            <b>{user?.full_name || user?.username || 'Administrator'}</b>
            <small>{user?.role === 'SUPER_ADMIN' ? 'Owner / Admin' : user?.role}</small>
          </span>

          <button
            type="button"
            id="admin-logout-btn"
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
        </div>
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
