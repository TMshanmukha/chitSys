import React, { Suspense, lazy } from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import { RealtimeProvider } from './context/RealtimeContext';
import { ThemeProvider } from './context/ThemeContext';
import { NotificationProvider } from './context/NotificationContext';
import ProtectedRoute from './components/ProtectedRoute';
import LoginPage from './pages/LoginPage';

// Code-split layouts & secondary routes so /login and first paint load with minimal JS
const AdminLayout = lazy(() => import('./components/AdminLayout'));
const AgentLayout = lazy(() => import('./components/AgentLayout'));
const InterestAppLayout = lazy(() => import('./components/interest-ui/InterestAppLayout'));
const BusinessSelectorPage = lazy(() => import('./pages/BusinessSelectorPage'));
const AdminDashboard = lazy(() => import('./pages/AdminDashboard'));
const AgentDashboard = lazy(() => import('./pages/AgentDashboard'));
const AuctionsPage = lazy(() => import('./pages/AuctionsPage'));
const UsersPage = lazy(() => import('./pages/UsersPage'));
const AuditLogsPage = lazy(() => import('./pages/AuditLogsPage'));
const ChitGroupsPage = lazy(() => import('./pages/ChitGroupsPage'));
const MembersPage = lazy(() => import('./pages/MembersPage'));
const CollectionsPage = lazy(() => import('./pages/CollectionsPage'));
const PayoutsPage = lazy(() => import('./pages/PayoutsPage'));
const PassbookPage = lazy(() => import('./pages/PassbookPage'));
const ReportsPage = lazy(() => import('./pages/ReportsPage'));
const SettingsPage = lazy(() => import('./pages/SettingsPage'));
const NotificationsPage = lazy(() => import('./pages/NotificationsPage'));
const NotFound = lazy(() => import('./pages/NotFound'));
const LeaveManagementPage = lazy(() => import('./pages/LeaveManagementPage'));
const AgentDayClosingPage = lazy(() => import('./pages/AgentDayClosingPage'));
const AdminDaySubmissionsPage = lazy(() => import('./pages/AdminDaySubmissionsPage'));
const CollectionEditRequestsPage = lazy(() => import('./pages/CollectionEditRequestsPage'));
const HolidaysPage = lazy(() => import('./pages/HolidaysPage'));

const FinLendHomePage = lazy(() => import('./pages/interest/FinLendHomePage'));
const FinLendCollectPage = lazy(() => import('./pages/interest/FinLendCollectPage'));
const FinLendCustomersPage = lazy(() => import('./pages/interest/FinLendCustomersPage'));
const FinLendPassbookPage = lazy(() => import('./pages/interest/FinLendPassbookPage'));
const FinLendReportsPage = lazy(() => import('./pages/interest/FinLendReportsPage'));
const FinLendMorePage = lazy(() => import('./pages/interest/FinLendMorePage'));
const FinLendLoanTypesPage = lazy(() => import('./pages/interest/FinLendLoanTypesPage'));
const FinLendUsersPage = lazy(() => import('./pages/interest/FinLendUsersPage'));
const FinLendAgentDayClosingPage = lazy(() => import('./pages/interest/FinLendAgentDayClosingPage'));
const FinLendAdminDaySubmissionsPage = lazy(() => import('./pages/interest/FinLendAdminDaySubmissionsPage'));
const InterestAgentPortalPage = lazy(() => import('./pages/interest/InterestAgentPortalPage'));

import ScrollToTop from './components/ScrollToTop';
import ErrorBoundary from './components/ErrorBoundary';
import Toast from './components/Toast';
import { initNativeApp } from './utils/nativeApp';

export default function App() {
  const [globalToast, setGlobalToast] = React.useState(null);

  React.useEffect(() => {
    try {
      const link = document.querySelector("link[rel*='icon']") || document.createElement('link');
      link.type = 'image/svg+xml';
      link.rel = 'icon';
      link.href = '/favicon.svg?v=finlend_pro_20261106';
      document.getElementsByTagName('head')[0].appendChild(link);
    } catch (_) {}

    // Initialize Capacitor native mobile interactions (Back button, Splash, StatusBar)
    initNativeApp();

    const handleToastEvent = (e) => {
      if (e?.detail?.message) {
        setGlobalToast({
          title: e.detail.title || 'Notice',
          message: e.detail.message,
          type: e.detail.type || 'info',
        });
      }
    };
    window.addEventListener('chitsys:toast', handleToastEvent);
    return () => window.removeEventListener('chitsys:toast', handleToastEvent);
  }, []);

  return (
    <ThemeProvider>
      <AuthProvider>
        <RealtimeProvider>
          <NotificationProvider>
          <ErrorBoundary>
            {globalToast && <Toast {...globalToast} onClose={() => setGlobalToast(null)} />}
            <BrowserRouter>
              {/* Automatic smooth window move to top on every page transition */}
              <ScrollToTop />
              <Suspense
                fallback={
                  <main className="min-h-screen flex items-center justify-center bg-[#f5f6f8] text-sm font-medium text-[#566378]">
                    Loading workspace...
                  </main>
                }
              >
              <Routes>
                {/* Root opens directly to CHIT MANAGER Login (with Workspace switcher) */}
                <Route path="/" element={<LoginPage />} />
                <Route path="/select-business" element={<BusinessSelectorPage />} />

                {/* Authentication Screen (Supports ?business=chitfund and ?business=interest) */}
                <Route path="/login" element={<LoginPage />} />

                {/* ========================================================================= */}
                {/* BUSINESS A: CHITFUND PRO PROTECTED ADMIN ROUTES                           */}
                {/* ========================================================================= */}
                <Route
                  path="/admin"
                  element={
                    <ProtectedRoute allowedRoles={['SUPER_ADMIN', 'ADMIN']}>
                      <AdminLayout />
                    </ProtectedRoute>
                  }
                >
                  <Route index element={<Navigate to="/admin/dashboard" replace />} />
                  <Route path="dashboard" element={<AdminDashboard />} />
                  <Route path="tracking" element={<Navigate to="/admin/dashboard" replace />} />
                  <Route path="chit-groups" element={<ChitGroupsPage />} />
                  <Route path="auctions" element={<AuctionsPage />} />
                  <Route path="users" element={<UsersPage />} />
                  <Route path="agents" element={<UsersPage />} />
                  <Route path="leaves" element={<LeaveManagementPage />} />
                  <Route path="holidays" element={<HolidaysPage />} />
                  <Route path="day-reviews" element={<AdminDaySubmissionsPage />} />
                  <Route path="collection-edits" element={<CollectionEditRequestsPage />} />
                  <Route path="edit-requests" element={<CollectionEditRequestsPage />} />
                  <Route path="members" element={<MembersPage />} />
                  <Route path="collections" element={<CollectionsPage />} />
                  <Route path="payouts" element={<PayoutsPage />} />
                  <Route path="passbook" element={<PassbookPage />} />
                  <Route path="profile" element={<Navigate to="/admin/dashboard" replace />} />
                  <Route path="commissions" element={<Navigate to="/admin/dashboard" replace />} />
                  <Route path="earnings" element={<Navigate to="/admin/dashboard" replace />} />
                  <Route path="reports" element={<ReportsPage />} />
                  <Route path="notifications" element={<NotificationsPage />} />
                  <Route path="audit" element={<AuditLogsPage />} />
                  <Route path="logs" element={<AuditLogsPage />} />
                  <Route path="settings" element={<SettingsPage />} />
                </Route>

                {/* ========================================================================= */}
                {/* BUSINESS A: CHITFUND PRO PROTECTED AGENT ROUTES                           */}
                {/* ========================================================================= */}
                <Route
                  path="/agent"
                  element={
                    <ProtectedRoute allowedRoles={['COLLECTION_AGENT']} businessScope="chitfund">
                      <AgentLayout />
                    </ProtectedRoute>
                  }
                >
                  <Route index element={<Navigate to="/agent/tasks" replace />} />
                  <Route path="dashboard" element={<Navigate to="/agent/tasks" replace />} />
                  <Route path="tasks" element={<AgentDashboard key="tasks" defaultTab="tasks" />} />
                  <Route path="routes" element={<AgentDashboard key="routes" defaultTab="routes" />} />
                  <Route path="pending-dues" element={<AgentDashboard key="pending-dues" defaultTab="pending-dues" />} />
                  <Route path="leaves" element={<LeaveManagementPage />} />
                  <Route path="holidays" element={<Navigate to="/agent/leaves" replace />} />
                  <Route path="day-closing" element={<AgentDayClosingPage />} />
                  <Route path="notifications" element={<NotificationsPage />} />
                  <Route path="history" element={<AgentDashboard key="history" defaultTab="history" />} />
                  <Route path="profile" element={<AgentDashboard key="profile" defaultTab="profile" />} />
                </Route>

                {/* ========================================================================= */}
                {/* BUSINESS B: FINLEND PRO PROTECTED ADMIN ROUTES (SIMPLIFIED VEECREDIT UI) */}
                {/* ========================================================================= */}
                <Route
                  path="/interest"
                  element={
                    <ProtectedRoute allowedRoles={['SUPER_ADMIN', 'ADMIN']}>
                      <InterestAppLayout />
                    </ProtectedRoute>
                  }
                >
                  <Route index element={<Navigate to="/interest/home" replace />} />
                  <Route path="home" element={<FinLendHomePage />} />
                  <Route path="collect" element={<FinLendCollectPage />} />
                  <Route path="customers" element={<FinLendCustomersPage />} />
                  <Route path="customers/:id" element={<FinLendPassbookPage />} />
                  <Route path="users" element={<Navigate to="/interest/more/users" replace />} />
                  <Route path="agents" element={<Navigate to="/interest/more/users" replace />} />
                  <Route path="reports" element={<FinLendReportsPage />} />
                  <Route path="notifications" element={<NotificationsPage />} />
                  <Route path="day-closing" element={<FinLendAgentDayClosingPage />} />
                  <Route path="day-closings" element={<FinLendAdminDaySubmissionsPage />} />
                  <Route path="more" element={<FinLendMorePage />} />
                  <Route path="more/loan-types" element={<FinLendLoanTypesPage />} />
                  <Route path="more/users" element={<FinLendUsersPage />} />
                  <Route path="more/users/:id" element={<FinLendUsersPage />} />
                  <Route path="more/agents" element={<FinLendUsersPage />} />
                  <Route path="more/day-closings" element={<FinLendAdminDaySubmissionsPage />} />
                  <Route path="more/day-reviews" element={<FinLendAdminDaySubmissionsPage />} />

                  {/* Backward-compatibility redirects for any bookmarked / saved URLs */}
                  <Route path="admin" element={<Navigate to="/interest/home" replace />} />
                  <Route path="admin/dashboard" element={<Navigate to="/interest/home" replace />} />
                  <Route path="admin/collections" element={<Navigate to="/interest/collect" replace />} />
                  <Route path="admin/customers" element={<Navigate to="/interest/customers" replace />} />
                  <Route path="admin/loans" element={<Navigate to="/interest/home" replace />} />
                  <Route path="admin/schemes" element={<Navigate to="/interest/more/loan-types" replace />} />
                  <Route path="admin/users" element={<Navigate to="/interest/more/users" replace />} />
                  <Route path="admin/agents" element={<Navigate to="/interest/more/users" replace />} />
                  <Route path="admin/reports" element={<Navigate to="/interest/reports" replace />} />
                </Route>

                {/* ========================================================================= */}
                {/* BUSINESS B: FINLEND PRO PROTECTED AGENT ROUTES                            */}
                {/* ========================================================================= */}
                <Route
                  path="/interest/agent"
                  element={
                    <ProtectedRoute allowedRoles={['SUPER_ADMIN', 'ADMIN', 'COLLECTION_AGENT']} businessScope="interest">
                      <InterestAgentPortalPage />
                    </ProtectedRoute>
                  }
                >
                  <Route index element={<Navigate to="/interest/agent/collections" replace />} />
                  <Route path="collections" element={<InterestAgentPortalPage />} />
                  <Route path="tasks" element={<InterestAgentPortalPage />} />
                  <Route path="dashboard" element={<InterestAgentPortalPage />} />
                  <Route path="borrowers" element={<InterestAgentPortalPage />} />
                  <Route path="history" element={<InterestAgentPortalPage />} />
                  <Route path="day-closing" element={<FinLendAgentDayClosingPage />} />
                  <Route path="notifications" element={<NotificationsPage />} />
                  <Route path="profile" element={<InterestAgentPortalPage />} />
                </Route>

                {/* 404 Route */}
                <Route path="*" element={<NotFound />} />
              </Routes>
              </Suspense>
            </BrowserRouter>
          </ErrorBoundary>
        </NotificationProvider>
      </RealtimeProvider>
    </AuthProvider>
  </ThemeProvider>
  );
}
