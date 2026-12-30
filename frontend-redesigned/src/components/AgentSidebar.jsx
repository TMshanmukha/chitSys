import React from 'react';
import { useLocation, useNavigate, Link } from 'react-router-dom';
import {
  CheckSquare,
  History,
  CalendarDays,
  Banknote,
  Bell,
} from 'lucide-react';
import { useNotifications } from '../context/NotificationContext';

const AGENT_NAV_ITEMS = [
  { name: 'Collect & Chits', path: '/agent/tasks', icon: CheckSquare },
  { name: 'Collections', path: '/agent/history', icon: History },
  { name: 'Day Closing', path: '/agent/day-closing', icon: Banknote },
  { name: 'Leave Calendar', path: '/agent/leaves', icon: CalendarDays },
  { name: 'Notifications', path: '/agent/notifications', icon: Bell, badgeKey: 'notifications' },
];

export default function AgentSidebar({ onClose }) {
  const { unreadCount } = useNotifications();
  const location = useLocation();
  const navigate = useNavigate();

  const handleNav = (path) => {
    navigate(path);
    if (onClose && window.innerWidth < 760) onClose();
  };

  return (
    <aside className="side" id="agent-navigation-sidebar" aria-label="Agent Navigation Sidebar">
      <div className="brand">
        <Link to="/agent/tasks" style={{ color: 'inherit', textDecoration: 'none' }}>
          CHIT <span>MANAGER</span>
        </Link>
      </div>

      <div className="navlabel">AGENT PORTAL</div>
      <nav className="nav" id="nav">
        {AGENT_NAV_ITEMS.map((item) => {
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
              {showBadge && <span className="pill">{unreadCount}</span>}
            </button>
          );
        })}
      </nav>
    </aside>
  );
}
