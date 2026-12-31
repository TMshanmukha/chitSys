import React, { useState, useEffect } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

export default function LoginPage() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const { login, isAuthenticated, isAdmin, isAgent } = useAuth();

  const initialBusiness = searchParams.get('business') === 'interest' ? 'interest' : 'chitfund';
  const [business, setBusiness] = useState(initialBusiness);
  const [selectedRole, setSelectedRole] = useState('ADMIN');
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  useEffect(() => {
    const qb = searchParams.get('business');
    if (qb === 'interest' || qb === 'chitfund') {
      setBusiness(qb);
    }
  }, [searchParams]);

  // Warm up backend & DB connection while user types credentials
  useEffect(() => {
    fetch('/api/health').catch(() => {});
  }, []);

  useEffect(() => {
    if (isAuthenticated) {
      if (business === 'interest') {
        if (isAdmin) navigate('/interest/home', { replace: true });
        else if (isAgent) navigate('/interest/agent/collections', { replace: true });
      } else {
        if (isAdmin) navigate('/admin/dashboard', { replace: true });
        else if (isAgent) navigate('/agent/dashboard', { replace: true });
      }
    }
  }, [isAuthenticated, isAdmin, isAgent, business, navigate]);

  const handleSwitchBusiness = (newBiz) => {
    setBusiness(newBiz);
    setSearchParams({ business: newBiz });
    setError('');
  };

  const handleRoleChange = (newRole) => {
    setSelectedRole(newRole);
    setError('');
    setUsername('');
    setPassword('');
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');

    if (!username.trim()) {
      setError(
        selectedRole === 'ADMIN'
          ? 'Please enter your administrator username.'
          : 'Please enter your collection agent username.'
      );
      return;
    }

    if (!password) {
      setError('Please enter your password.');
      return;
    }

    setIsSubmitting(true);
    try {
      const res = await login({
        role: selectedRole,
        username: username.trim(),
        password,
        business,
      });

      if (res.user.role === 'SUPER_ADMIN' || res.user.role === 'ADMIN') {
        navigate(business === 'interest' ? '/interest/home' : '/admin/dashboard', { replace: true });
      } else {
        navigate(business === 'interest' ? '/interest/agent/collections' : '/agent/dashboard', { replace: true });
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Invalid username or password.'));
    } finally {
      setIsSubmitting(false);
    }
  };

  const isInterest = business === 'interest';

  return (
    <main className="cm-ref loginview">
      <form className="loginbox" id="loginForm" onSubmit={handleSubmit}>
        <div className="brand" style={{ padding: '0 0 18px' }}>
          {isInterest ? (
            <>FINLEND <span>PRO</span></>
          ) : (
            <>CHIT <span>MANAGER</span></>
          )}
        </div>

        <h1>Welcome back</h1>
        <div className="muted">Sign in to continue</div>

        <div className="field">
          <label htmlFor="loginWorkspace">Workspace</label>
          <select
            id="loginWorkspace"
            aria-label="Workspace"
            value={business}
            onChange={(e) => handleSwitchBusiness(e.target.value)}
          >
            <option value="chitfund">ChitFund Pro</option>
            <option value="interest">FinLend Pro (Loans &amp; Interest)</option>
          </select>
        </div>

        <div className="field">
          <label htmlFor="loginRole">Login as</label>
          <select
            id="loginRole"
            aria-label="Login as"
            value={selectedRole}
            onChange={(e) => handleRoleChange(e.target.value)}
          >
            <option value="ADMIN">Administrator</option>
            <option value="COLLECTION_AGENT">Collection Agent</option>
          </select>
        </div>

        <div className="field" id="loginUserField">
          <label htmlFor="loginUser">{selectedRole === 'ADMIN' ? 'Admin username' : 'Agent username'}</label>
          <input
            id="loginUser"
            type="text"
            autoComplete="username"
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            placeholder={selectedRole === 'ADMIN' ? 'Enter admin username' : 'Enter agent username'}
          />
        </div>

        <div className="field">
          <label id="loginPasswordLabel" htmlFor="loginPassword">Password</label>
          <input
            id="loginPassword"
            type="password"
            autoComplete="current-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Enter password"
          />
        </div>

        <div id="loginError" className="negative" role="alert" style={{ fontSize: 12, minHeight: 18 }}>
          {error}
        </div>

        <button type="submit" disabled={isSubmitting}>
          {isSubmitting ? 'Signing in...' : 'Sign in'}
        </button>
      </form>
    </main>
  );
}
