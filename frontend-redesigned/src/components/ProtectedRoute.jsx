import React from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { Loader2 } from 'lucide-react';

export default function ProtectedRoute({ children, allowedRoles, businessScope }) {
  const { user, loading } = useAuth();
  const location = useLocation();

  if (loading) {
    return (
      <main className="min-h-screen flex flex-col items-center justify-center bg-[#f5f6f8] text-[#172033]">
        <Loader2 className="w-9 h-9 text-[#2463c7] animate-spin mb-3" />
        <p className="text-sm text-[#566378] font-medium tracking-wide">
          Verifying secure session...
        </p>
      </main>
    );
  }

  if (!user) {
    return <Navigate to="/login" state={{ from: location }} replace />;
  }

  // Strict business segregation guard for collection agents
  // Administrators (SUPER_ADMIN, ADMIN) have global multi-business access.
  if (user.role === 'COLLECTION_AGENT' && businessScope) {
    const assigned = (user.assigned_business || 'CHITFUND').toUpperCase();
    if (businessScope === 'interest' && assigned === 'CHITFUND') {
      return <Navigate to="/agent/dashboard" replace />;
    }
    if (businessScope === 'chitfund' && assigned === 'INTEREST') {
      return <Navigate to="/interest/agent/collections" replace />;
    }
  }

  if (allowedRoles && !allowedRoles.includes(user.role)) {
    // If agent tries to access admin route, redirect to agent dashboard
    if (user.role === 'COLLECTION_AGENT') {
      const assigned = (user.assigned_business || 'CHITFUND').toUpperCase();
      return <Navigate to={assigned === 'INTEREST' ? '/interest/agent/collections' : '/agent/dashboard'} replace />;
    }
    // If admin tries to access agent route, redirect to admin dashboard
    if (user.role === 'SUPER_ADMIN' || user.role === 'ADMIN') {
      return <Navigate to="/admin/dashboard" replace />;
    }
    return <Navigate to="/login" replace />;
  }

  return children;
}
