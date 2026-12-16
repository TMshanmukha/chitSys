import React from 'react';
import { NavLink, Link, useNavigate } from 'react-router-dom';
import {
  Home,
  Coins,
  Users,
  UserCheck,
  FileText,
  MoreHorizontal,
  Layers,
  LogOut,
  Bell,
} from 'lucide-react';
import FinLendLogo from '../FinLendLogo';
import { useAuth } from '../../context/AuthContext';
import { useNotifications } from '../../context/NotificationContext';
import RoleChip from './RoleChip';

export default function DesktopRail() {
  const { user, logout } = useAuth();
  const { unreadCount } = useNotifications();
  const navigate = useNavigate();

  const handleLogout = async () => {
    await logout();
    navigate('/login?business=interest');
  };

  const interestRole =
    user?.interest_profile?.role ||
    (user?.role === 'COLLECTION_AGENT' ? 'AGENT' : 'OWNER');
  const canManageStaff =
    interestRole === 'OWNER' ||
    Boolean(user?.interest_profile?.permissions?.manage_users);

  const navItems = [
    { label: 'Home', path: '/interest/home', icon: Home },
    { label: 'Collect', path: '/interest/collect', icon: Coins },
    { label: 'Customers', path: '/interest/customers', icon: Users },
    ...(canManageStaff
      ? [{ label: 'Staff & Agents', path: '/interest/more/users', icon: UserCheck }]
      : []),
    { label: 'Reports', path: '/interest/reports', icon: FileText },
    {
      label: 'Notifications',
      path: '/interest/notifications',
      icon: Bell,
      badgeKey: 'notifications',
    },
    { label: 'More', path: '/interest/more', icon: MoreHorizontal },
  ];

  return (
    <aside className="hidden md:flex flex-col fixed top-0 left-0 bottom-0 w-[258px] bg-white border-r border-[#e8ebf0] z-40 select-none">
      {/* Clean Reference Wordmark */}
      <div className="px-5 pt-5 pb-4 border-b border-[#f0f2f5] shrink-0">
        <Link to="/interest/home" className="flex items-center gap-2.5">
          <FinLendLogo size={32} variant="app-icon" className="shrink-0" />
          <div className="min-w-0">
            <div className="text-[18px] font-extrabold tracking-tight text-[#18243a] leading-none">
              FINLEND <span className="text-[#2463c7]">PRO</span>
            </div>
            <span className="block text-[11px] font-medium text-[#748096] mt-1">
              Lending &amp; Collections
            </span>
          </div>
        </Link>
      </div>

      {/* Operations Menu */}
      <nav className="flex-1 px-3 py-2 overflow-y-auto">
        <div className="cm-navlabel">OPERATIONS</div>
        <div className="cm-nav">
          {navItems.map((item) => {
            const Icon = item.icon;
            return (
              <NavLink
                key={item.path}
                to={item.path}
                className={({ isActive }) => `cm-nav-item ${isActive ? 'active' : ''}`}
              >
                {({ isActive }) => (
                  <>
                    <Icon
                      className={`w-[18px] h-[18px] shrink-0 ${
                        isActive ? 'text-[#2159b3]' : 'text-[#748096]'
                      }`}
                    />
                    <span className="truncate flex-1">{item.label}</span>
                    {item.badgeKey === 'notifications' && unreadCount > 0 && (
                      <span className="px-2 py-0.5 rounded-full text-[10px] font-bold bg-[#fff0f0] text-[#b43f48] border border-[#f7d6d8]">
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

      {/* Bottom Footer Section */}
      <div className="p-3 border-t border-[#f0f2f5] bg-[#fafbfd] space-y-2.5 shrink-0">
        <Link
          to="/admin/dashboard"
          className="w-full flex items-center justify-between px-3 py-2 rounded-xl bg-white hover:bg-[#f3f6fb] border border-[#e6eaf0] text-xs font-semibold text-[#18243a]"
          title="Switch to ChitFund Pro"
        >
          <div className="flex items-center gap-2">
            <Layers className="w-4 h-4 text-[#16845b] shrink-0" />
            <span>ChitFund Pro</span>
          </div>
          <span className="cm-pill">Chits</span>
        </Link>

        <div className="p-2.5 rounded-xl bg-white border border-[#e6eaf0] space-y-2">
          <div className="flex items-center gap-2.5">
            <div className="w-8 h-8 rounded-lg bg-[#2463c7] text-white font-bold text-xs flex items-center justify-center shrink-0">
              {user?.full_name ? user.full_name[0].toUpperCase() : 'A'}
            </div>
            <div className="min-w-0 flex-1">
              <div className="text-xs font-bold text-[#18243a] truncate">
                {user?.full_name || 'Administrator'}
              </div>
              <div className="mt-0.5">
                <RoleChip role={interestRole} />
              </div>
            </div>
          </div>

          <button
            type="button"
            onClick={handleLogout}
            className="cm-btn-danger w-full text-xs"
            title="Sign Out"
          >
            <LogOut className="w-3.5 h-3.5" />
            <span>Log out</span>
          </button>
        </div>
      </div>
    </aside>
  );
}
