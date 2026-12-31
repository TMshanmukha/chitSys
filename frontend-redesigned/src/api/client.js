import axios from 'axios';
import { setServerTime, initServerTimeSync } from '../utils/dateUtils';
import { getFriendlyErrorMessage } from '../utils/friendlyError';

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

// Request interceptor to attach JWT token and auto-invalidate GET cache on mutations
api.interceptors.request.use((config) => {
  try {
    const token = localStorage.getItem('chit_token');
    if (token && !config.headers.Authorization) {
      config.headers.Authorization = `Bearer ${token}`;
    }
  } catch (e) {
    // Ignore storage errors in restrictive environments
  }
  const method = String(config.method || 'get').toLowerCase();
  if (method !== 'get' && method !== 'head' && method !== 'options') {
    clearApiCache();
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

// =========================================================================
// FAST CLIENT-SIDE MEMORY CACHE + IN-FLIGHT GET DEDUPLICATION
// Cuts tab/page switching latency from ~1-2s down to <1ms while keeping
// strict per-token isolation and instant invalidation on mutations/sync.
// =========================================================================
const DEFAULT_GET_TTL_MS = 60000;
const STALE_WHILE_REVALIDATE_MS = 300000;
const MAX_CACHE_ENTRIES = 250;
const getCache = new Map();
const inflightGets = new Map();
let lastUnauthorizedEventAt = 0;

function getTokenScope() {
  try {
    const t = localStorage.getItem('chit_token') || '';
    return t ? t.slice(-16) : 'anon';
  } catch {
    return 'anon';
  }
}

function stableParamsString(params) {
  if (!params || typeof params !== 'object') return '';
  const keys = Object.keys(params).sort();
  return keys
    .filter((k) => params[k] !== undefined && params[k] !== null && params[k] !== '')
    .map((k) => `${k}=${String(params[k])}`)
    .join('&');
}

function buildGetCacheKey(url, config = {}) {
  const qs = stableParamsString(config?.params);
  return `${getTokenScope()}::${url}${qs ? (url.includes('?') ? '&' : '?') + qs : ''}`;
}

export function clearApiCache() {
  getCache.clear();
}

export function invalidateApiCache(pattern) {
  if (!pattern) {
    getCache.clear();
    return;
  }
  const needle = String(pattern).toLowerCase();
  for (const key of getCache.keys()) {
    if (key.toLowerCase().includes(needle)) {
      getCache.delete(key);
    }
  }
}

const rawGet = api.get.bind(api);
api.get = function cachedGet(url, config = {}) {
  const cleanUrl = String(url || '');
  const bypass =
    Boolean(config?.forceRefresh || config?.noCache) ||
    cleanUrl.includes('/auth/') ||
    cleanUrl.includes('fresh=1');

  if (bypass) {
    return rawGet(url, config);
  }

  const key = buildGetCacheKey(cleanUrl, config);
  const ttl = Number(config?.cacheTtlMs || DEFAULT_GET_TTL_MS);
  const cached = getCache.get(key);
  const age = cached ? Date.now() - cached.ts : Infinity;

  if (cached && age < ttl) {
    return Promise.resolve(cached.response);
  }

  // Stale-while-revalidate: serve recent cached data immediately (<1ms) and refresh silently
  if (cached && age < STALE_WHILE_REVALIDATE_MS) {
    if (!inflightGets.has(key)) {
      const bgPromise = rawGet(url, config)
        .then((res) => {
          if (res && res.status === 200) {
            getCache.set(key, { ts: Date.now(), response: res });
          }
          return res;
        })
        .catch(() => {})
        .finally(() => {
          inflightGets.delete(key);
        });
      inflightGets.set(key, bgPromise);
    }
    return Promise.resolve(cached.response);
  }

  if (inflightGets.has(key)) {
    return inflightGets.get(key);
  }

  const promise = rawGet(url, config)
    .then((res) => {
      if (res && res.status === 200) {
        if (getCache.size >= MAX_CACHE_ENTRIES) {
          const firstKey = getCache.keys().next().value;
          if (firstKey) getCache.delete(firstKey);
        }
        getCache.set(key, { ts: Date.now(), response: res });
      }
      return res;
    })
    .finally(() => {
      inflightGets.delete(key);
    });

  inflightGets.set(key, promise);
  return promise;
};

// Response interceptor with HTML catch and automatic retry for transient network hiccups or proxy cold-starts
api.interceptors.response.use(
  (response) => {
    const reqMethod = String(response?.config?.method || 'get').toLowerCase();
    if (reqMethod !== 'get' && reqMethod !== 'head' && reqMethod !== 'options') {
      clearApiCache();
    }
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

    // Normalize any technical/SQL/network error on the response object globally
    // so every page & modal shows simple human words even if it reads err.response.data.message or err.message.
    const rawErrorMessage = String(error?.message || '');
    try {
      const cleaned = getFriendlyErrorMessage(error);
      error.friendlyMessage = cleaned;
      error.message = cleaned;
      if (error.response?.data && typeof error.response.data === 'object' && error.response.data.message) {
        error.response.data.message = getFriendlyErrorMessage(error, cleaned);
      }
    } catch (_) {}

    // Handle 401 Unauthorized for expired or revoked sessions (debounced to avoid storm)
    if (error.response?.status === 401) {
      clearApiCache();
      const url = config?.url || '';
      if (!url.includes('/auth/login') && !url.includes('/auth/me') && !url.includes('/auth/session') && !url.includes('/auth/logout')) {
        try {
          localStorage.removeItem('chit_token');
        } catch (_) {}
        const now = Date.now();
        if (typeof window !== 'undefined' && now - lastUnauthorizedEventAt > 1500) {
          lastUnauthorizedEventAt = now;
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
      rawErrorMessage.toLowerCase().includes('network error');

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
