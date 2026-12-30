import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import cookieParser from 'cookie-parser';
import { env } from './config/env.js';
import { corsOptions, isAllowedOrigin } from './config/cors.js';
import { apiRateLimiter } from './middleware/rateLimiter.js';
import { testConnection } from './config/db.js';
import { logger } from './utils/logger.js';
import { errorHandler } from './middleware/errorHandler.js';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import zlib from 'zlib';
import { invalidateCacheOnWrite } from './middleware/responseCache.js';
import authRoutes from './routes/authRoutes.js';
import adminRoutes from './routes/adminRoutes.js';
import agentRoutes from './routes/agentRoutes.js';
import notificationRoutes from './routes/notificationRoutes.js';
import interestRoutes from './routes/interestRoutes.js';
import uploadRoutes from './routes/uploadRoutes.js';
import { getTodayIST } from './utils/dateUtils.js';
import { initRealtimeService } from './services/realtimeService.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);


const app = express();

// Trust proxy for rate limiting behind reverse proxy if applicable
app.set('trust proxy', 1);

// Security Headers
app.use(
  helmet({
    contentSecurityPolicy: {
      directives: {
        defaultSrc: ["'self'"],
        scriptSrc: ["'self'", "'unsafe-inline'", "https://cdnjs.cloudflare.com"],
        styleSrc: ["'self'", "'unsafe-inline'", "https://fonts.googleapis.com"],
        fontSrc: ["'self'", "https://fonts.gstatic.com", "data:"],
        imgSrc: ["'self'", "data:", "blob:", "https:"],
        connectSrc: [
          "'self'",
          "https://chitsys-frontend.vercel.app",
          "https://chitfund-backend-vb2t.onrender.com",
          "wss://chitfund-backend-vb2t.onrender.com",
          "http://localhost:*",
          "ws://localhost:*",
          "http://127.0.0.1:*",
          "ws://127.0.0.1:*"
        ],
        frameAncestors: ["'self'"],
        objectSrc: ["'none'"],
        baseUri: ["'self'"],
        formAction: ["'self'"],
        upgradeInsecureRequests: [],
      },
    },
    frameguard: { action: 'sameorigin' },
    xContentTypeOptions: true,
    referrerPolicy: { policy: 'strict-origin-when-cross-origin' },
    crossOriginOpenerPolicy: { policy: 'same-origin-allow-popups' },
    crossOriginResourcePolicy: { policy: 'cross-origin' },
    crossOriginEmbedderPolicy: false,
  })
);

// Fail-safe CORS preflight & header middleware using strict origin allowlist
app.use((req, res, next) => {
  const origin = req.headers.origin;
  if (origin && isAllowedOrigin(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Access-Control-Allow-Credentials', 'true');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Requested-With, Accept, Origin, Cache-Control, Pragma');
    res.setHeader('Access-Control-Expose-Headers', 'set-cookie, x-server-time, Date, X-Cache');
  }

  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  next();
});

// Fast built-in Gzip compression for API JSON payloads (>1KB) to cut WAN transfer latency
app.use('/api', (req, res, next) => {
  const acceptEncoding = String(req.headers['accept-encoding'] || '');
  if (!acceptEncoding.includes('gzip') || req.originalUrl.includes('/health')) {
    return next();
  }
  const origJson = res.json.bind(res);
  res.json = (body) => {
    try {
      const jsonStr = JSON.stringify(body);
      if (jsonStr.length < 1024 || res.headersSent) {
        return origJson(body);
      }
      zlib.gzip(jsonStr, (err, compressed) => {
        if (err || res.headersSent) {
          return origJson(body);
        }
        res.setHeader('Content-Encoding', 'gzip');
        res.setHeader('Vary', 'Accept-Encoding');
        res.setHeader('Content-Type', 'application/json; charset=utf-8');
        res.setHeader('Content-Length', compressed.length);
        res.end(compressed);
      });
    } catch {
      return origJson(body);
    }
  };
  next();
});

// Automatically invalidate RAM GET cache whenever any write succeeds
app.use('/api', invalidateCacheOnWrite);

app.use(cors(corsOptions));
app.use('/api', apiRateLimiter);



// Body Parsing & Cookies
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));
app.use(cookieParser(env.COOKIE_SECRET));

// Server Authoritative Time Header for client-server clock synchronization
app.use((req, res, next) => {
  res.setHeader('x-server-time', new Date().toISOString());
  next();
});

// Request logging (sanitized)
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const duration = Date.now() - start;
    logger.info(`${req.method} ${req.originalUrl} - ${res.statusCode} (${duration}ms)`);
  });
  next();
});

// Health check endpoints for cloud monitoring
app.get(['/health', '/api/health'], (req, res) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    service: 'chitfund-backend',
    version: '1.0.0',
    environment: env.NODE_ENV,
  });
});

// Authoritative Server Time endpoint (ensures calendars and dates match server time)
app.get(['/time', '/api/time', '/server-time', '/api/server-time'], (req, res) => {
  const now = new Date();
  const todayIST = getTodayIST(now);
  res.status(200).json({
    status: 'ok',
    serverTime: now.toISOString(),
    timestamp: now.getTime(),
    currentDate: todayIST,
    timezone: 'Asia/Kolkata',
  });
});

// Skip non-/api legacy route mounts when a browser directly navigates to SPA HTML routes (e.g. /agent/tasks, /admin/dashboard, /interest/loans)
const mountLegacyApi = (router) => (req, res, next) => {
  if (
    req.method === 'GET' &&
    !req.headers.authorization &&
    (req.headers.accept || '').includes('text/html')
  ) {
    return next();
  }
  return router(req, res, next);
};

// Mount Routes (support both /api/path and /path in case proxy rewrites differ)
app.use('/api/auth', authRoutes);
app.use('/auth', mountLegacyApi(authRoutes));
app.use('/api/admin', adminRoutes);
app.use('/admin', mountLegacyApi(adminRoutes));
app.use('/api/agent', agentRoutes);
app.use('/agent', mountLegacyApi(agentRoutes));
app.use('/api/notifications', notificationRoutes);
app.use('/notifications', mountLegacyApi(notificationRoutes));
app.use('/api/interest', interestRoutes);
app.use('/interest', mountLegacyApi(interestRoutes));
app.use('/api/upload', uploadRoutes);
app.use('/upload', mountLegacyApi(uploadRoutes));


// Serve frontend static assets (Vite production build)
const candidateDistDirs = [
  path.resolve(process.cwd(), 'frontend/dist'),
  path.resolve(process.cwd(), 'dist'),
  path.resolve(__dirname, '../../../frontend/dist'),
  path.resolve(__dirname, '../../frontend/dist'),
  path.resolve(__dirname, '../frontend/dist'),
];
const distDir = candidateDistDirs.find((d) => {
  try {
    return fs.existsSync(d) && fs.existsSync(path.join(d, 'index.html'));
  } catch (_) {
    return false;
  }
});

if (distDir) {
  logger.info(`Serving static frontend build from: ${distDir}`);
  app.use(express.static(distDir));
  app.get('*', (req, res, next) => {
    if (req.originalUrl.startsWith('/api')) {
      return next();
    }
    res.sendFile(path.join(distDir, 'index.html'));
  });
} else {
  // Graceful fallback for root and index.html in serverless environment
  app.get(['/', '/index.html'], (req, res) => {
    res.status(200).send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>ChitFund Pro - Loading</title>
  <meta http-equiv="refresh" content="1; url=/" />
  <style>
    body { font-family: system-ui, sans-serif; background: #0b0f19; color: #f8fafc; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; }
    .card { background: #131b2e; border: 1px solid #1e293b; padding: 2rem; border-radius: 12px; text-align: center; max-width: 420px; box-shadow: 0 10px 25px rgba(0,0,0,0.5); }
    h1 { color: #f59e0b; font-size: 1.5rem; margin-bottom: 0.5rem; }
    p { color: #94a3b8; font-size: 0.95rem; line-height: 1.5; }
    .btn { display: inline-block; margin-top: 1rem; padding: 0.6rem 1.4rem; background: #f59e0b; color: #000; font-weight: 600; text-decoration: none; border-radius: 8px; }
  </style>
</head>
<body>
  <div class="card">
    <h1>ChitFund Pro</h1>
    <p>Application is initializing. If you are not redirected automatically, click below to open ChitFund Pro.</p>
    <a href="/" class="btn">Open App</a>
  </div>
</body>
</html>`);
  });

  // Catch-all for non-API routes when static dir is unbundled
  app.get('*', (req, res, next) => {
    if (req.originalUrl.startsWith('/api')) {
      return next();
    }
    res.redirect('/');
  });
}

// 404 Handler for undefined API routes
app.use('/api/*', (req, res) => {
  res.status(404).json({
    success: false,
    message: `API endpoint '${req.originalUrl}' does not exist.`,
  });
});

// Centralized Error Handler
app.use(errorHandler);

// Server Startup
async function startServer() {
  logger.info('🚀 Starting Chit Fund Management Backend Server...');

  // Start HTTP listener immediately so cloud health checks (Back4App) succeed in <100ms
  const server = app.listen(env.PORT, '0.0.0.0', () => {
    logger.info(`✨ Server running on http://0.0.0.0:${env.PORT}`);
    logger.info(`🔒 Allowed Frontend Origin: ${env.FRONTEND_ORIGIN}`);
    logger.info(`🌐 Health check available at: http://0.0.0.0:${env.PORT}/`);
  });

  // Initialize Socket.IO bidirectional real-time communication
  initRealtimeService(server, corsOptions);

  // Also bind to port 80 and 8080 if permitted so any cloud platform port setting works
  const alternatePorts = [80, 8080].filter((p) => p !== env.PORT);
  for (const altPort of alternatePorts) {
    try {
      const altServer = app.listen(altPort, '0.0.0.0', () => {
        logger.info(`✨ Cloud health probe listener active on http://0.0.0.0:${altPort}/`);
      });
      altServer.on('error', () => {
        // Silently skip if alternate port cannot be bound (e.g. non-root on local dev)
      });
    } catch (_) {
      // Silently ignore
    }
  }

  // Handle server-level errors such as port collisions gracefully
  server.on('error', (err) => {
    if (err.code === 'EADDRINUSE') {
      logger.error(`❌ Port ${env.PORT} is already in use by another running process.`);
      logger.info(`💡 Please terminate any existing node processes using port ${env.PORT} or change PORT in .env.`);
    } else {
      logger.error(`❌ Server listener error: ${err.message}`);
    }
    process.exit(1);
  });

  // Test MySQL connection, run migrations, and auto-repair missing loan schedules
  (async () => {
    const dbConnected = await testConnection();
    if (!dbConnected) {
      logger.warn('⚠️ Server started without active MySQL connection. Some routes will fail until database is available.');
    } else {
      if (env.AUTO_MIGRATE === 'true') {
        try {
          const { runMigrations } = await import('./scripts/migrate.js');
          await runMigrations();
          logger.info('✅ Auto-migrations completed on startup.');
        } catch (migErr) {
          logger.error('❌ Auto-migration error on startup:', { message: migErr.message });
        }
      }

      // Reconcile and auto-generate schedules for any loans created without schedules
      try {
        const { repairMissingLoanSchedules } = await import('./controllers/interestController.js');
        await repairMissingLoanSchedules();
      } catch (repErr) {
        logger.error('⚠️ Loan schedule auto-repair check error:', { message: repErr.message });
      }
    }
  })();

  // Graceful shutdown
  const shutdown = () => {
    logger.info('Shutting down server gracefully...');
    server.close(() => {
      logger.info('HTTP server closed.');
      process.exit(0);
    });
  };

  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
}

// Only start when executed directly (not when imported for tests or Vercel serverless)
const isMain = process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1];

if (isMain) {
  startServer();
}

export { app, startServer };
export default app;

