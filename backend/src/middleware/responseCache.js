/**
 * Authenticated Per-User / Per-Business In-Memory Response Cache & Invalidation
 *
 * Cuts remote TiDB Cloud read latency from ~300-1700ms down to ~1-3ms for repeat
 * GET requests without ever loosening authentication or business isolation:
 *  - Cache keys ALWAYS include userId + role + assigned_business + full URL.
 *  - Concurrent identical GET requests coalesce onto one shared DB query.
 *  - Any mutating request (POST, PUT, PATCH, DELETE) clears the cache immediately
 *    once the response finishes so stale data is never served after writes.
 */

import { invalidateAuthCache } from './authMiddleware.js';

const cacheStore = new Map();
const inflightStore = new Map();
const MAX_ENTRIES = 600;
const DEFAULT_TTL_MS = 60000;

export function clearResponseCache() {
  cacheStore.clear();
  inflightStore.clear();
}

export function userResponseCache(ttlMs = DEFAULT_TTL_MS) {
  return (req, res, next) => {
    // Only cache idempotent authenticated GET requests
    if (req.method !== 'GET' || !req.user?.id) {
      return next();
    }

    // Allow explicit bypass via query param or Cache-Control header
    if (
      req.query?.fresh === '1' ||
      String(req.headers['cache-control'] || '').includes('no-cache')
    ) {
      return next();
    }

    const scopeBusiness = String(req.user.assigned_business || 'CHITFUND').toUpperCase();
    const key = `${req.user.id}:${req.user.role}:${scopeBusiness}:${req.baseUrl}${req.url}`;

    const sendJson = res.json.bind(res);
    const hit = cacheStore.get(key);
    if (hit && Date.now() - hit.ts < ttlMs) {
      res.setHeader('X-Cache', 'HIT');
      res.status(hit.status);
      return sendJson(hit.body);
    }

    // Coalesce simultaneous identical requests onto the in-flight promise
    const inflight = inflightStore.get(key);
    if (inflight) {
      inflight
        .then((entry) => {
          if (res.headersSent) return;
          if (entry) {
            res.setHeader('X-Cache', 'COALESCED');
            res.status(entry.status);
            sendJson(entry.body);
          } else {
            next();
          }
        })
        .catch(() => {
          if (!res.headersSent) next();
        });
      return;
    }

    let resolveInflight;
    const inflightPromise = new Promise((resolve) => {
      resolveInflight = resolve;
    });
    inflightStore.set(key, inflightPromise);

    let settled = false;
    const finishInflight = (entry) => {
      if (settled) return;
      settled = true;
      inflightStore.delete(key);
      resolveInflight(entry);
    };

    res.on('close', () => finishInflight(null));

    res.json = (body) => {
      const entry = {
        ts: Date.now(),
        status: res.statusCode,
        body,
      };
      if (res.statusCode >= 200 && res.statusCode < 300 && body && body.success !== false) {
        if (cacheStore.size >= MAX_ENTRIES) {
          const oldestKey = cacheStore.keys().next().value;
          if (oldestKey) cacheStore.delete(oldestKey);
        }
        cacheStore.set(key, entry);
      }
      finishInflight(entry);
      return sendJson(body);
    };

    res.setHeader('X-Cache', 'MISS');
    next();
  };
}

export function invalidateCacheOnWrite(req, res, next) {
  if (req.method !== 'GET' && req.method !== 'HEAD' && req.method !== 'OPTIONS') {
    res.on('finish', () => {
      if (res.statusCode < 400) {
        clearResponseCache();
        const url = String(req.originalUrl || '');
        if (
          url.includes('/users') ||
          url.includes('/agents') ||
          url.includes('/security') ||
          url.includes('/profile') ||
          url.includes('/auth/')
        ) {
          invalidateAuthCache();
        }
      }
    });
  }
  next();
}
