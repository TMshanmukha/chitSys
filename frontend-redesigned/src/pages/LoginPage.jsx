import React, { useState, useEffect } from 'react';
import { useNavigate, useSearchParams, Link } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import {
  ShieldCheck,
  UserCheck,
  Lock,
  User,
  Eye,
  EyeOff,
  AlertCircle,
  CheckCircle2,
  Loader2,
  ArrowRight,
  Layers,
  ArrowLeft,
} from 'lucide-react';
import FinLendLogo from '../components/FinLendLogo';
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
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [successMessage, setSuccessMessage] = useState('');

  useEffect(() => {
    const qb = searchParams.get('business');
    if (qb === 'interest' || qb === 'chitfund') {
      setBusiness(qb);
    }
  }, [searchParams]);

  const handleSwitchBusiness = (newBiz) => {
    setBusiness(newBiz);
    setSearchParams({ business: newBiz });
    setError('');
    setSuccessMessage('');
  };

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

  const handleRoleChange = (newRole) => {
    setSelectedRole(newRole);
    setError('');
    setSuccessMessage('');
    setUsername('');
    setPassword('');
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setSuccessMessage('');

    if (!username.trim()) {
      setError(
        selectedRole === 'ADMIN'
          ? 'Please enter your administrator username.'
          : 'Please enter your assigned collection agent username or ID.'
      );
      return;
    }

    if (!password) {
      setError(
        selectedRole === 'ADMIN'
          ? 'Please enter your administrator password.'
          : 'Please enter your assigned agent password or PIN.'
      );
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

      setSuccessMessage('Login verified. Accessing system dashboard...');

      if (res.user.role === 'SUPER_ADMIN' || res.user.role === 'ADMIN') {
        navigate(business === 'interest' ? '/interest/home' : '/admin/dashboard', { replace: true });
      } else {
        navigate(business === 'interest' ? '/interest/agent/collections' : '/agent/dashboard', { replace: true });
      }
    } catch (err) {
      setError(getFriendlyErrorMessage(err, 'Authentication failed. Please verify your credentials and try again.'));
    } finally {
      setIsSubmitting(false);
    }
  };

  const isInterest = business === 'interest';

  return (
    <div className="min-h-screen w-full flex flex-col justify-between items-center bg-[#f5f6f8] text-[#172033] p-4 sm:p-6">
      <header className="w-full max-w-4xl flex items-center justify-between py-2">
        <Link to="/" className="cm-btn-secondary text-xs">
          <ArrowLeft className="w-3.5 h-3.5" />
          <span>All Businesses</span>
        </Link>

        <div className="text-xs font-semibold text-[#748096]">
          {isInterest ? 'FinLend Pro Workspace' : 'ChitFund Pro Workspace'}
        </div>
      </header>

      <main className="w-full max-w-[440px] my-auto py-4">
        <div className="bg-white rounded-[23px] border border-[#e8edf3] shadow-[0_18px_50px_rgba(26,44,74,0.08)] p-7 sm:p-8 space-y-5">
          {/* Calm Brand Title */}
          <div>
            <div className="text-[19px] font-extrabold tracking-tight text-[#18243a]">
              {isInterest ? (
                <>FINLEND <span className="text-[#2463c7]">PRO</span></>
              ) : (
                <>CHIT <span className="text-[#2463c7]">MANAGER</span></>
              )}
            </div>
            <h1 className="text-2xl font-extrabold text-[#17243a] mt-3 tracking-tight">
              Welcome back
            </h1>
            <p className="text-xs text-[#748096] mt-1">
              {isInterest
                ? 'Sign in to manage lending schemes, loans & customer passbooks'
                : 'Sign in to continue to your chit schemes, auctions & collections'}
            </p>
          </div>

          {/* Workspace Switcher — flat underline tabs (no nested box) */}
          <div className="grid grid-cols-2 border-b border-[#e6eaf0]">
            <button
              type="button"
              onClick={() => handleSwitchBusiness('chitfund')}
              className={`flex items-center justify-center gap-1.5 py-2.5 px-3 text-xs font-bold border-b-2 -mb-px transition-colors cursor-pointer focus:outline-none ${
                !isInterest
                  ? 'border-[#2463c7] text-[#2463c7]'
                  : 'border-transparent text-[#5d687b] hover:text-[#172033]'
              }`}
            >
              <Layers className="w-3.5 h-3.5" />
              <span>ChitFund Pro</span>
            </button>

            <button
              type="button"
              onClick={() => handleSwitchBusiness('interest')}
              className={`flex items-center justify-center gap-1.5 py-2.5 px-3 text-xs font-bold border-b-2 -mb-px transition-colors cursor-pointer focus:outline-none ${
                isInterest
                  ? 'border-[#2463c7] text-[#2463c7]'
                  : 'border-transparent text-[#5d687b] hover:text-[#172033]'
              }`}
            >
              <FinLendLogo size={15} variant="symbol" />
              <span>FinLend Pro</span>
            </button>
          </div>

          {/* Role Selector — direct side-by-side buttons (no outer track box) */}
          <div>
            <label className="block text-[11px] font-bold text-[#5a6880] uppercase tracking-wider mb-1.5">
              Login as
            </label>
            <div className="grid grid-cols-2 gap-2.5">
              <button
                type="button"
                onClick={() => handleRoleChange('ADMIN')}
                className={`flex items-center justify-center gap-1.5 min-h-[42px] px-3 rounded-[11px] text-xs border transition-colors cursor-pointer focus:outline-none ${
                  selectedRole === 'ADMIN'
                    ? 'bg-[#edf3ff] border-[#2463c7] text-[#2463c7] font-bold'
                    : 'bg-white border-[#dfe4ec] text-[#5d687b] font-semibold hover:bg-[#f8f9fb]'
                }`}
              >
                <ShieldCheck className="w-4 h-4 shrink-0" />
                <span>Administrator</span>
              </button>

              <button
                type="button"
                onClick={() => handleRoleChange('COLLECTION_AGENT')}
                className={`flex items-center justify-center gap-1.5 min-h-[42px] px-3 rounded-[11px] text-xs border transition-colors cursor-pointer focus:outline-none ${
                  selectedRole === 'COLLECTION_AGENT'
                    ? 'bg-[#edf3ff] border-[#2463c7] text-[#2463c7] font-bold'
                    : 'bg-white border-[#dfe4ec] text-[#5d687b] font-semibold hover:bg-[#f8f9fb]'
                }`}
              >
                <UserCheck className="w-4 h-4 shrink-0" />
                <span>Collection Agent</span>
              </button>
            </div>
          </div>

          {error && (
            <div className="flex items-start gap-2.5 p-3 rounded-xl bg-[#fff0f0] border border-[#f7d6d8] text-[#b43f48] text-xs">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
              <span className="font-medium">{error}</span>
            </div>
          )}

          {successMessage && (
            <div className="flex items-center gap-2 p-3 rounded-xl bg-[#effaf5] border border-[#d5eee1] text-[#16845b] text-xs">
              <CheckCircle2 className="w-4 h-4 shrink-0" />
              <span className="font-semibold">{successMessage}</span>
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label htmlFor="login-username" className="block text-xs font-bold text-[#40516b] mb-1.5">
                {selectedRole === 'ADMIN' ? 'Admin username' : 'Agent username'}
              </label>
              <div className="relative">
                <User className="w-4 h-4 text-[#748096] absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  id="login-username"
                  type="text"
                  required
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                  placeholder={selectedRole === 'ADMIN' ? 'Enter admin username' : 'Enter agent username'}
                  className="w-full min-h-[44px] pl-10 pr-4 py-2.5 bg-white border border-[#dfe4ec] rounded-[11px] text-sm text-[#172033]"
                />
              </div>
            </div>

            <div>
              <label htmlFor="login-password" className="block text-xs font-bold text-[#40516b] mb-1.5">
                Password / PIN
              </label>
              <div className="relative">
                <Lock className="w-4 h-4 text-[#748096] absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  id="login-password"
                  type={showPassword ? 'text' : 'password'}
                  required
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="Enter password"
                  className="w-full min-h-[44px] pl-10 pr-10 py-2.5 bg-white border border-[#dfe4ec] rounded-[11px] text-sm text-[#172033]"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword(!showPassword)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-[#748096] hover:text-[#18243a]"
                >
                  {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                </button>
              </div>
            </div>

            <button
              type="submit"
              disabled={isSubmitting}
              className="cm-btn-primary w-full min-h-[44px] text-sm"
            >
              {isSubmitting ? (
                <>
                  <Loader2 className="w-4 h-4" />
                  <span>Signing in...</span>
                </>
              ) : (
                <>
                  <span>Sign in</span>
                  <ArrowRight className="w-4 h-4" />
                </>
              )}
            </button>
          </form>
        </div>
      </main>

      <footer className="w-full text-center py-2 text-xs text-[#748096]">
        © {new Date().getFullYear()} {isInterest ? 'FinLend Pro' : 'ChitFund Pro'}
      </footer>
    </div>
  );
}
