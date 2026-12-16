import React from 'react';
import { NavLink } from 'react-router-dom';
import { Home, HandCoins, Users, BarChart3, MoreHorizontal } from 'lucide-react';

export default function BottomNav() {
  const tabs = [
    { label: 'Home', path: '/interest/home', icon: Home },
    { label: 'Collect', path: '/interest/collect', icon: HandCoins },
    { label: 'Customers', path: '/interest/customers', icon: Users },
    { label: 'Reports', path: '/interest/reports', icon: BarChart3 },
    { label: 'More', path: '/interest/more', icon: MoreHorizontal },
  ];

  return (
    <nav
      className="md:hidden fixed bottom-0 left-0 right-0 z-40 bg-white border-t border-[#e8ebf0] px-2 py-1.5"
      aria-label="Mobile Navigation"
    >
      <div className="flex items-center justify-around max-w-md mx-auto">
        {tabs.map((tab) => {
          const Icon = tab.icon;
          return (
            <NavLink
              key={tab.path}
              to={tab.path}
              className={({ isActive }) =>
`flex flex-col items-center justify-center py-1 px-3 rounded-xl min-w-[56px] cursor-pointer ${
                  isActive ? 'text-[#2463c7] font-bold' : 'text-[#5d687b]'
                }`
              }
            >
              {({ isActive }) => (
                <>
                  <div
                    className={`w-10 h-7 rounded-xl flex items-center justify-center ${
                      isActive ? 'bg-[#edf3ff]' : ''
                    }`}
                  >
                    <Icon className="w-5 h-5" />
                  </div>
                  <span className="text-[10px] mt-0.5">{tab.label}</span>
                </>
              )}
            </NavLink>
          );
        })}
      </div>
    </nav>
  );
}
