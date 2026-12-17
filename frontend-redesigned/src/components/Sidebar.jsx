import React, { useState } from 'react';
import { NavLink, Link } from 'react-router-dom';
import {
  LayoutDashboard,
  Layers,
  UserCheck,
  Users,
  Receipt,
  FileBarChart,
  Shield,
  Settings,
  X,
  Compass,
  Gavel,
  History,
  Bell,
  CalendarDays,
  ClipboardCheck,
  ArrowRight,
  FilePenLine,
  Palmtree,
  ChevronDown,
  ChevronUp,
} from 'lucide-react';
import FinLendLogo from './FinLendLogo';
import { useNotifications } from '../context/NotificationContext';

const OVERVIEW_ITEMS = [
  { name: 'Dashboard', path: '/admin/dashboard', icon: LayoutDashboard },
  { name: 'Chit Groups', path: '/admin/chit-groups', icon: Layers },
  { name: 'Members', path: '/admin/members', icon: Users },
  { name: 'Agents', path: '/admin/users', icon: UserCheck },
  { name: 'Leave approvals', path: '/admin/leaves', icon: CalendarDays },
  { name: 'Day close approvals', path: '/admin/day-reviews', icon: ClipboardCheck },
  { name: 'Collections', path: '/admin/collections', icon: Receipt },
  { name: 'Auctions', path: '/admin/auctions', icon: Gavel },
  { name: 'Reports', path: '/admin/reports', icon: FileBarChart },
];

const MORE_ITEMS = [
  { name: 'Live Tracking', path: '/admin/tracking', icon: Compass },
  { name: 'Holidays', path: '/admin/holidays', icon: Palmtree },
  { name: 'Edit Requests', path: '/admin/collection-edits', icon: FilePenLine },
  { name: 'Admin Profile', path: '/admin/profile', icon: Shield },
  { name: 'Notifications', path: '/admin/notifications', icon: Bell, badgeKey: 'notifications' },
  { name: 'Logs & Audit', path: '/admin/audit', icon: History },
  { name: 'Settings', path: '/admin/settings', icon: Settings },
];

export default function Sidebar({ isOpen, onClose }) {
  const { unreadCount } = useNotifications();
  const [showMore, setShowMore] = useState(false);

  return (
    <>
      {isOpen && (
        <div
          className="fixed inset-0 z-40 bg-slate-900/40 lg:hidden"
          onClick={onClose}
          aria-hidden="true"
        />
      )}

      <aside
        className={`fixed top-0 bottom-0 left-0 z-50 w-[258px] bg-white border-r border-[#e8ebf0] flex flex-col overflow-hidden ${
          isOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
        }`}
      >
        {/* Clean Reference Wordmark */}
        <div className="flex items-center justify-between px-5 pt-5 pb-4 border-b border-[#f0f2f5] shrink-0">
          <Link to="/admin/dashboard" onClick={onClose} className="block">
            <div className="text-[18px] font-extrabold tracking-tight text-[#18243a] leading-none">
              CHIT <span className="text-[#2463c7]">MANAGER</span>
            </div>
            <span className="block text-[11px] font-medium text-[#748096] mt-1">
              ChitFund Pro Workspace
            </span>
          </Link>

          <button
            type="button"
            onClick={onClose}
            className="lg:hidden p-1.5 rounded-lg text-[#5d687b] hover:bg-[#f3f6fb]"
            aria-label="Close navigation"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Calm Reference Nav Items */}
        <nav className="flex-1 px-3 py-2 overflow-y-auto">
          <div className="mb-1">
            <div className="cm-navlabel">OVERVIEW</div>
            <div className="cm-nav">
              {OVERVIEW_ITEMS.map((item) => {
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
                            isActive ? 'text-[#2463c7]' : 'text-[#657187]'
                          }`}
                        />
                        <span className="truncate flex-1">{item.name}</span>
                      </>
                    )}
                  </NavLink>
                );
              })}
            </div>
          </div>

          <div className="mt-2 pt-2 border-t border-[#f0f2f5]">
            <button
              type="button"
              onClick={() => setShowMore((prev) => !prev)}
              className="w-full flex items-center justify-between px-2.5 py-2 text-[10px] font-extrabold uppercase tracking-wider text-[#9aa5b6] hover:text-[#2463c7] transition-colors cursor-pointer"
            >
              <span>More Tools</span>
              {showMore ? <ChevronUp className="w-3.5 h-3.5" /> : <ChevronDown className="w-3.5 h-3.5" />}
            </button>

            {showMore && (
              <div className="cm-nav mt-1">
                {MORE_ITEMS.map((item) => {
                  const Icon = item.icon;
                  const showBadge = item.badgeKey === 'notifications' && unreadCount > 0;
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
                              isActive ? 'text-[#2463c7]' : 'text-[#657187]'
                            }`}
                          />
                          <span className="truncate flex-1">{item.name}</span>
                          {showBadge && (
                            <span className="px-1.5 py-0.5 rounded-full text-[10px] font-bold bg-[#2463c7] text-white">
                              {unreadCount}
                            </span>
                          )}
                        </>
                      )}
                    </NavLink>
                  );
                })}
              </div>
            )}
          </div>
        </nav>

        {/* Workspace Switcher Footer */}
        <div className="p-3 border-t border-[#f0f2f5] bg-[#fafbfd] shrink-0">
          <Link
            to="/interest/home"
            className="flex items-center justify-between p-2.5 rounded-xl bg-white hover:bg-[#f3f6fb] border border-[#e6eaf0] text-[#18243a]"
            title="Switch to FinLend Pro (Interest Business & Loans)"
          >
            <div className="flex items-center gap-2.5 min-w-0">
              <FinLendLogo size={26} variant="app-icon" className="shrink-0" />
              <div className="min-w-0">
                <span className="block text-xs font-bold text-[#18243a] truncate">
                  FinLend Pro
                </span>
                <span className="block text-[10px] text-[#748096]">
                  Loans &amp; Interest Workspace
                </span>
              </div>
            </div>
            <ArrowRight className="w-3.5 h-3.5 text-[#748096] shrink-0" />
          </Link>
        </div>
      </aside>
    </>
  );
}
