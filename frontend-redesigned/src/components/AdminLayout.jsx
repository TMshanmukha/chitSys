import React, { useState } from 'react';
import { Outlet, useLocation } from 'react-router-dom';
import Sidebar from './Sidebar';
import Navbar from './Navbar';
import WelcomeCelebrationModal from './WelcomeCelebrationModal';
import ErrorBoundary from './ErrorBoundary';
import MobileBottomNav from './MobileBottomNav';

const TITLE_MAP = {
'/admin/dashboard': 'Dashboard',
'/admin/tracking': 'Route & Agent Tracking',
'/admin/chit-groups': 'Chit Groups',
'/admin/auctions': 'Auction Management',
'/admin/users': 'Agents',
'/admin/agents': 'Agents',
'/admin/leaves': 'Leave Approvals',
'/admin/holidays': 'Holidays',
'/admin/day-reviews': 'Day Close Approvals',
'/admin/collection-edits': 'Collection Edit Requests',
'/admin/edit-requests': 'Collection Edit Requests',
'/admin/members': 'Members',
'/admin/collections': 'Collections',
'/admin/profile': 'Admin Profile',
'/admin/commissions': 'Admin Profile',
'/admin/earnings': 'Admin Profile',
'/admin/reports': 'Reports',
'/admin/notifications': 'Notification Center',
'/admin/audit': 'Logs & Audit',
'/admin/logs': 'Logs & Audit',
'/admin/settings': 'Settings',
};

export default function AdminLayout() {
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const location = useLocation();
  const currentTitle = TITLE_MAP[location.pathname] || 'Dashboard';

  return (
    <div className="cm-shell">
      <WelcomeCelebrationModal />
      <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />

      <div className="cm-main">
        <Navbar
          onToggleSidebar={() => setSidebarOpen(!sidebarOpen)}
          pageTitle={currentTitle}
        />

        <main className="cm-content">
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </main>
      </div>

      <MobileBottomNav onToggleSidebar={() => setSidebarOpen(!sidebarOpen)} />
    </div>
  );
}
