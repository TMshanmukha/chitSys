import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import api, { clearApiCache } from '../api/client';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

const AuthContext =
  globalThis.__CM_AUTH_CTX__ || (globalThis.__CM_AUTH_CTX__ = createContext(null));

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);
  const [authError, setAuthError] = useState(null);

  // Check existing session cleanly without triggering a browser 401 console error
  const checkAuth = useCallback(async () => {
    try {
      setLoading(true);
      setAuthError(null);
      const res = await api.get('/auth/session');
      if (res.data?.success && res.data?.authenticated && res.data?.user) {
        setUser(res.data.user);
      } else {
        try {
          localStorage.removeItem('chit_token');
        } catch (_) {}
        setUser(null);
      }
    } catch (err) {
      setUser(null);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    checkAuth();

    const handleUnauthorized = () => {
      clearApiCache();
      setUser(null);
      setAuthError('Your session has expired. Please sign in again.');
    };

    window.addEventListener('auth:unauthorized', handleUnauthorized);
    return () => {
      window.removeEventListener('auth:unauthorized', handleUnauthorized);
    };
  }, [checkAuth]);

  // Login action
  const login = async ({ role, username, password, business }) => {
    try {
      clearApiCache();
      setAuthError(null);
      const payloadUsername = role === 'ADMIN' ? (username?.trim() || 'admin') : username?.trim();
      const res = await api.post('/auth/login', { role, username: payloadUsername, password, business });
      if (res.data?.success && res.data?.user) {
        if (res.data.token) {
          try {
            localStorage.setItem('chit_token', res.data.token);
          } catch (e) {
            // Ignore storage errors
          }
        }
        setUser(res.data.user);
        // Prefetch initial dashboard endpoints in parallel with route transition
        try {
          const uRole = res.data.user.role;
          if (uRole === 'SUPER_ADMIN' || uRole === 'ADMIN') {
            if (business === 'interest') {
              api.get('/interest/dashboard').catch(() => {});
            } else {
              api.get('/admin/overview').catch(() => {});
              api.get('/admin/groups').catch(() => {});
            }
          } else if (uRole === 'COLLECTION_AGENT' && business !== 'interest') {
            api.get('/agent/my-routes').catch(() => {});
          }
        } catch (_) {}
        return { success: true, user: res.data.user };
      }
      throw new Error(res.data?.message || 'Authentication failed.');
    } catch (err) {
      const message = getFriendlyErrorMessage(err, 'Invalid username or password. Please verify your credentials and try again.');
      setAuthError(message);
      throw new Error(message);
    }
  };

  // Logout action
  const logout = async () => {
    try {
      await api.post('/auth/logout');
    } catch (_) {
      // Ignore network or expired session error during logout
    } finally {
      try {
        localStorage.removeItem('chit_token');
      } catch (e) {
        // Ignore storage errors
      }
      clearApiCache();
      setUser(null);
      setAuthError(null);
    }
  };

  const value = {
    user,
    loading,
    authError,
    setAuthError,
    login,
    logout,
    checkAuth,
    isAuthenticated: !!user,
    isAdmin: user?.role === 'SUPER_ADMIN' || user?.role === 'ADMIN',
    isAgent: user?.role === 'COLLECTION_AGENT',
  };

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
}

export default AuthContext;
