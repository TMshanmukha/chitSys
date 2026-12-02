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

  // Define the 4 core tabs according to the current user role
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
      { label: 'Tasks', path: '/agent/tasks', icon: CheckSquare },
      { label: 'History', path: '/agent/history', icon: Clock },
      { label: 'Routes', path: '/agent/routes', icon: Compass },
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
      className="lg:hidden fixed bottom-0 left-0 right-0 z-40 bg-white/95 dark:bg-[#0c1220]/95 backdrop-blur-xl border-t border-slate-200/80 dark:border-slate-800/80 px-2 pt-1 pb-[max(env(safe-area-inset-bottom,0px),8px)] shadow-[0_-4px_24px_rgba(0,0,0,0.06)] dark:shadow-[0_-4px_24px_rgba(0,0,0,0.4)] transition-all"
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
                className="flex-1 flex flex-col items-center justify-center py-1.5 px-1 rounded-xl text-slate-500 dark:text-slate-400 hover:text-blue-600 dark:hover:text-blue-400 active:scale-95 transition-all cursor-pointer"
              >
                <div className="relative p-1 rounded-xl bg-slate-100/80 dark:bg-slate-800/80 mb-0.5">
                  <Icon className="w-5 h-5 text-slate-700 dark:text-slate-300" />
                </div>
                <span className="text-[11px] font-bold tracking-tight text-slate-700 dark:text-slate-300">
                  {tab.label}
                </span>
              </button>
            );
          }

          const isActive = pathname === tab.path || (tab.path !== '/' && pathname.startsWith(tab.path));

          return (
            <NavLink
              key={idx}
              to={tab.path}
              onClick={() => triggerHaptic('light')}
              className={`flex-1 flex flex-col items-center justify-center py-1.5 px-1 rounded-xl transition-all active:scale-95 ${
                isActive
                  ? 'text-blue-600 dark:text-blue-400 font-bold'
                  : 'text-slate-500 dark:text-slate-400 font-medium hover:text-slate-700 dark:hover:text-slate-300'
              }`}
            >
              <div
                className={`relative p-1 rounded-xl transition-all ${
                  isActive
                    ? 'bg-blue-50 dark:bg-blue-950/60 shadow-xs scale-105'
                    : 'bg-transparent'
                } mb-0.5`}
              >
                <Icon
                  className={`w-5 h-5 transition-transform ${
                    isActive
                      ? 'text-blue-600 dark:text-blue-400 stroke-[2.4]'
                      : 'text-slate-500 dark:text-slate-400'
                  }`}
                />
                {isActive && (
                  <span className="absolute -top-0.5 -right-0.5 w-1.5 h-1.5 rounded-full bg-blue-600 dark:bg-blue-400 animate-pulse" />
                )}
              </div>
              <span className="text-[11px] tracking-tight truncate max-w-[64px]">
                {tab.label}
              </span>
            </NavLink>
          );
        })}
      </div>
    </nav>
  );
}
