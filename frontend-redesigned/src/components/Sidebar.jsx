import React, { useState } from 'react';
import { useLocation, useNavigate, Link } from 'react-router-dom';
import {
  LayoutDashboard,
  Layers,
  UserCheck,
  Users,
  Receipt,
  FileBarChart,
  Shield,
  Settings,
  Compass,
  Gavel,
  History,
  Bell,
  CalendarDays,
  ClipboardCheck,
  FilePenLine,
  Palmtree,
  ChevronDown,
  ChevronUp,
  ArrowUpRight,
  BookOpen,
} from 'lucide-react';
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
  { name: 'Payouts', path: '/admin/payouts', icon: ArrowUpRight },
  { name: 'Member Passbook', path: '/admin/passbook', icon: BookOpen },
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
  const location = useLocation();
  const navigate = useNavigate();

  const handleNav = (path) => {
    navigate(path);
    if (window.innerWidth < 760) onClose();
  };

  return (
    <>
      {isOpen && (
        <div
          className="fixed inset-0 z-40 bg-slate-900/40 lg:hidden"
          onClick={onClose}
          aria-hidden="true"
        />
      )}

      <aside className={`side ${isOpen ? 'open' : ''}`}>
        <div className="brand">
          <Link to="/admin/dashboard" onClick={onClose} style={{ color: 'inherit', textDecoration: 'none' }}>
            CHIT <span>MANAGER</span>
          </Link>
        </div>

        <div className="navlabel">OVERVIEW</div>
        <nav className="nav" id="nav">
          {OVERVIEW_ITEMS.map((item) => {
            const Icon = item.icon;
            const active = location.pathname === item.path;
            return (
              <button
                key={item.path}
                type="button"
                className={active ? 'active' : ''}
                onClick={() => handleNav(item.path)}
              >
                <span className="nav-ico">
                  <Icon />
                </span>
                <span>{item.name}</span>
              </button>
            );
          })}
        </nav>

        <div className="navlabel" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', cursor: 'pointer' }} onClick={() => setShowMore((p) => !p)}>
          <span>MORE TOOLS</span>
          {showMore ? <ChevronUp size={13} /> : <ChevronDown size={13} />}
        </div>

        {showMore && (
          <nav className="nav">
            {MORE_ITEMS.map((item) => {
              const Icon = item.icon;
              const active = location.pathname === item.path;
              const showBadge = item.badgeKey === 'notifications' && unreadCount > 0;
              return (
                <button
                  key={item.path}
                  type="button"
                  className={active ? 'active' : ''}
                  onClick={() => handleNav(item.path)}
                >
                  <span className="nav-ico">
                    <Icon />
                  </span>
                  <span style={{ flex: 1 }}>{item.name}</span>
                  {showBadge && (
                    <span className="pill">{unreadCount}</span>
                  )}
                </button>
              );
            })}
          </nav>
        )}

        <div className="navlabel">ACCOUNT</div>
        <nav className="nav">
          <button type="button" onClick={() => handleNav('/interest/home')}>
            <span className="nav-ico">
              <Layers />
            </span>
            <span>FinLend Pro ↗</span>
          </button>
        </nav>
      </aside>
    </>
  );
}
