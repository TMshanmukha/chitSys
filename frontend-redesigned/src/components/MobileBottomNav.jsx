import React from 'react';
import { NavLink, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { triggerHaptic } from '../utils/nativeApp';
import {
  LayoutDashboard,
  Wallet,
  Layers,
  Menu,
  CheckSquare,
  Clock,
  Compass,
  Home,
  Users,
} from 'lucide-react';

export default function MobileBottomNav({ onToggleSidebar }) {
  const { user } = useAuth();
  const location = useLocation();
  const pathname = location.pathname;

  const isAdmin = user?.role === 'SUPER_ADMIN' || user?.role === 'ADMIN';
  const isAgent = user?.role === 'COLLECTION_AGENT';
  const isInterestMode = pathname.startsWith('/interest');

  let tabs = [];
  if (isInterestMode) {
    tabs = [
      { label: 'Home', path: '/interest/home', icon: Home },
      { label: 'Collect', path: '/interest/collect', icon: Wallet },
      { label: 'Customers', path: '/interest/customers', icon: Users },
      { label: 'Menu', isAction: true, onClick: onToggleSidebar, icon: Menu },
    ];
  } else if (isAdmin) {
    tabs = [
      { label: 'Overview', path: '/admin/dashboard', icon: LayoutDashboard },
      { label: 'Collections', path: '/admin/collections', icon: Wallet },
      { label: 'Chits', path: '/admin/chit-groups', icon: Layers },
      { label: 'Menu', isAction: true, onClick: onToggleSidebar, icon: Menu },
    ];
  } else if (isAgent) {
    tabs = [
      { label: 'Collect', path: '/agent/tasks', icon: CheckSquare },
      { label: 'History', path: '/agent/history', icon: Clock },
      { label: 'Day Close', path: '/agent/day-closing', icon: Wallet },
      { label: 'Menu', isAction: true, onClick: onToggleSidebar, icon: Menu },
    ];
  } else {
    tabs = [
      { label: 'Home', path: '/', icon: Home },
      { label: 'Menu', isAction: true, onClick: onToggleSidebar, icon: Menu },
    ];
  }

  return (
    <nav
      aria-label="Mobile Bottom Navigation"
      className="md:hidden fixed bottom-0 left-0 right-0 z-40 bg-white border-t border-[#e8ebf0] px-2 pt-1 pb-[max(env(safe-area-inset-bottom,0px),8px)]"
    >
      <div className="flex items-center justify-around max-w-lg mx-auto">
        {tabs.map((tab, idx) => {
          const Icon = tab.icon;
          if (tab.isAction) {
            return (
              <button
                key={idx}
                type="button"
                onClick={() => {
                  triggerHaptic('medium');
                  tab.onClick?.();
                }}
                className="flex-1 flex flex-col items-center justify-center py-1.5 px-1 rounded-xl text-[#5d687b] cursor-pointer"
              >
                <div className="p-1.5 rounded-xl bg-[#f3f6fb] mb-0.5">
                  <Icon className="w-5 h-5 text-[#18243a]" />
                </div>
                <span className="text-[11px] font-bold">{tab.label}</span>
              </button>
            );
          }

          const isActive = pathname === tab.path || (tab.path !== '/' && pathname.startsWith(tab.path));
          return (
            <NavLink
              key={idx}
              to={tab.path}
              onClick={() => triggerHaptic('light')}
              className={`flex-1 flex flex-col items-center justify-center py-1.5 px-1 rounded-xl ${
                isActive ? 'text-[#2463c7] font-bold' : 'text-[#5d687b] font-medium'
              }`}
            >
              <div className={`p-1.5 rounded-xl mb-0.5 ${isActive ? 'bg-[#edf3ff]' : ''}`}>
                <Icon className="w-5 h-5" />
              </div>
              <span className="text-[11px] truncate max-w-[64px]">{tab.label}</span>
            </NavLink>
          );
        })}
      </div>
    </nav>
  );
}
