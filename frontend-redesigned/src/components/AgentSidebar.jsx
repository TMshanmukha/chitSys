import React from 'react';
import { NavLink } from 'react-router-dom';
import {
  CheckSquare,
  AlertCircle,
  Compass,
  UserCheck,
  History,
  CalendarDays,
  Banknote,
  X,
  LogOut,
  Bell,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useNotifications } from '../context/NotificationContext';

const AGENT_NAV_ITEMS = [
  { name: "Today's Tasks", path: '/agent/tasks', icon: CheckSquare },
  { name: 'Chit Routes', path: '/agent/routes', icon: Compass },
  { name: 'Pending Dues', path: '/agent/pending-dues', icon: AlertCircle },
  { name: 'Day Closing', path: '/agent/day-closing', icon: Banknote },
  { name: 'Leave Calendar', path: '/agent/leaves', icon: CalendarDays },
  { name: 'Collection History', path: '/agent/history', icon: History },
  { name: 'Notifications', path: '/agent/notifications', icon: Bell, badgeKey: 'notifications' },
  { name: 'My Profile', path: '/agent/profile', icon: UserCheck },
];

export default function AgentSidebar({ isOpen, onClose }) {
  const { user, logout } = useAuth();
  const { unreadCount } = useNotifications();

  return (
    <>
      {isOpen && (
        <div
          role="presentation"
          aria-hidden="true"
          onClick={onClose}
          className="fixed inset-0 bg-slate-900/40 z-40 lg:hidden"
        />
      )}

      <aside
        id="agent-navigation-sidebar"
        aria-label="Agent Navigation Sidebar"
        className={`fixed top-0 bottom-0 left-0 z-50 w-[258px] bg-white border-r border-[#e8ebf0] flex flex-col ${
          isOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
        }`}
      >
        {/* Brand Header */}
        <div className="flex items-center justify-between px-5 pt-5 pb-4 border-b border-[#f0f2f5] shrink-0">
          <NavLink to="/agent/tasks" onClick={onClose} className="block">
            <div className="text-[18px] font-extrabold tracking-tight text-[#18243a] leading-none">
              CHIT <span className="text-[#2463c7]">MANAGER</span>
            </div>
            <span className="block text-[11px] font-medium text-[#748096] mt-1">
              Collection Agent Portal
            </span>
          </NavLink>

          <button
            type="button"
            onClick={onClose}
            aria-label="Close navigation menu"
            className="lg:hidden p-1.5 rounded-lg text-[#5d687b] hover:bg-[#f3f6fb]"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Agent Info Summary */}
        <div className="mx-3 mt-3 p-3 rounded-xl bg-[#f8f9fb] border border-[#e6eaf0] flex items-center gap-2.5">
          <div className="w-9 h-9 rounded-lg bg-[#2463c7] text-white flex items-center justify-center font-bold text-sm shrink-0">
            {user?.full_name?.charAt(0) || 'A'}
          </div>
          <div className="min-w-0 flex-1">
            <p className="font-bold text-xs text-[#18243a] truncate">
              {user?.full_name || 'Field Agent'}
            </p>
            <p className="text-[11px] text-[#748096] truncate">
              @{user?.username || 'agent'}
            </p>
          </div>
        </div>

        {/* Navigation Menu */}
        <nav aria-label="Agent Main Menu" className="flex-1 overflow-y-auto px-3 py-2">
          <div className="cm-navlabel">OVERVIEW</div>
          <div className="cm-nav">
            {AGENT_NAV_ITEMS.map((item) => {
              const Icon = item.icon;
              return (
                <NavLink
                  key={item.path}
                  to={item.path}
                  onClick={() => {
                    if (window.innerWidth < 1024) onClose();
                  }}
                  className={({ isActive }) => `cm-nav-item ${isActive ? 'active' : ''}`}
                >
                  {({ isActive }) => (
                    <>
                      <Icon
                        className={`w-[18px] h-[18px] shrink-0 ${
                          isActive ? 'text-[#2159b3]' : 'text-[#748096]'
                        }`}
                      />
                      <span className="truncate">{item.name}</span>
                      {item.badgeKey === 'notifications' && unreadCount > 0 && (
                        <span className="ml-auto px-2 py-0.5 rounded-full text-[10px] font-bold bg-[#fff0f0] text-[#b43f48] border border-[#f7d6d8]">
                          {unreadCount > 99 ? '99+' : unreadCount}
                        </span>
                      )}
                    </>
                  )}
                </NavLink>
              );
            })}
          </div>
        </nav>

        {/* Footer Account Sign Out */}
        <div className="p-3 border-t border-[#f0f2f5] shrink-0">
          <button
            type="button"
            onClick={logout}
            className="cm-btn-danger w-full"
          >
            <LogOut className="w-4 h-4" />
            <span>Log out</span>
          </button>
        </div>
      </aside>
    </>
  );
}
