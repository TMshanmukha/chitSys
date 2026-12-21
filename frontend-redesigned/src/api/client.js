import axios from 'axios';
import { setServerTime, initServerTimeSync } from '../utils/dateUtils';

const PRODUCTION_FALLBACK_API = 'https://chitfund-backend-vb2t.onrender.com/api';

const isCapacitorPlatform = () => {
  if (typeof window === 'undefined') return false;
  return (
    window.location.protocol === 'capacitor:' ||
    window.location.protocol === 'ionic:' ||
    (window.location.hostname === 'localhost' && !window.location.port) ||
    Boolean(window.Capacitor?.isNativePlatform?.())
  );
};

const resolveApiBase = () => {
  if (isCapacitorPlatform()) {
    return PRODUCTION_FALLBACK_API;
  }
  if (typeof window !== 'undefined' && /\.vercel\.app$/i.test(window.location.hostname)) {
    return '/api';
  }
  const envUrl = import.meta.env.VITE_API_BASE_URL;
  if (envUrl && typeof envUrl === 'string' && envUrl.startsWith('http')) {
    return envUrl;
  }
  return envUrl || '/api';
};

// Configured for Web, Vercel proxy, and Capacitor Android/iOS Native Apps
const api = axios.create({
  baseURL: resolveApiBase(),
  withCredentials: true,
  headers: {
    'Content-Type': 'application/json',
  },
});

// Request interceptor to attach JWT token if stored (enables bulletproof cross-origin auth)
api.interceptors.request.use((config) => {
  try {
    const token = localStorage.getItem('chit_token');
    if (token && !config.headers.Authorization) {
      config.headers.Authorization = `Bearer ${token}`;
    }
  } catch (e) {
    // Ignore storage errors in restrictive environments
  }
  // Allow browser to set multipart/form-data boundary cleanly for FormData payloads
  if (typeof FormData !== 'undefined' && config.data instanceof FormData && config.headers) {
    if (typeof config.headers.delete === 'function') {
      config.headers.delete('Content-Type');
    } else {
      delete config.headers['Content-Type'];
    }
  }
  return config;
});

// Response interceptor with HTML catch and automatic retry for transient network hiccups or proxy cold-starts
api.interceptors.response.use(
  (response) => {
    // Synchronize client clock with authoritative server time header
    const serverTimeHeader = response.headers?.['x-server-time'] || response.headers?.['date'];
    if (serverTimeHeader) {
      setServerTime(serverTimeHeader);
    }

    // If Vercel SPA rewrite or misconfigured proxy returned index.html instead of JSON data
    if (
      typeof response.data === 'string' &&
      (response.data.trim().startsWith('<!doctype') ||
        response.data.trim().startsWith('<html') ||
        response.data.trim().startsWith('<!DOCTYPE'))
    ) {
      return Promise.reject(
        new Error(
          'API returned HTML instead of JSON. Please verify that VITE_API_BASE_URL points to the deployed backend server.'
        )
      );
    }
    return response;
  },
  async (error) => {
    const config = error.config;

    // Handle 401 Unauthorized for expired or revoked sessions
    if (error.response?.status === 401) {
      const url = config?.url || '';
      // Only trigger session expiration for authenticated app routes (not login/me checks or logout)
      if (!url.includes('/auth/login') && !url.includes('/auth/me') && !url.includes('/auth/logout')) {
        try {
          localStorage.removeItem('chit_token');
        } catch (_) {}
        if (typeof window !== 'undefined') {
          window.dispatchEvent(new CustomEvent('auth:unauthorized'));
        }
      }
      return Promise.reject(error);
    }
    
    // Do not retry if already retried 2 times or explicitly disabled
    if (!config || config._retryCount >= 2 || config._skipRetry) {
      return Promise.reject(error);
    }

    // Identify transient errors: network drops, timeouts, 502/503/504, or blank 500 proxy reset
    const isNetworkError =
      !error.response ||
      error.code === 'ERR_NETWORK' ||
      error.code === 'ECONNABORTED' ||
      error.message?.toLowerCase().includes('network error');

    const isTransientServerStatus =
      error.response &&
      (error.response.status === 502 ||
        error.response.status === 503 ||
        error.response.status === 504 ||
        (error.response.status === 500 && !error.response.data?.message));

    if (isNetworkError || isTransientServerStatus) {
      config._retryCount = (config._retryCount || 0) + 1;
      const delayMs = config._retryCount * 1500;
      await new Promise((resolve) => setTimeout(resolve, delayMs));
      return api(config);
    }

    return Promise.reject(error);
  }
);

export default api;

// Kick off immediate authoritative server time synchronization
initServerTimeSync(api);
