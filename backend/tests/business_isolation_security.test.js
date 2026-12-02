import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'http';
import bcrypt from 'bcryptjs';
import app from '../src/server.js';
import { pool } from '../src/config/db.js';
import { signUserToken } from '../src/utils/jwt.js';
import { DEFAULT_ROLE_PERMISSIONS } from '../src/middleware/interestAuthMiddleware.js';

let server;
let baseUrl;

const createdUserIds = [];
const createdNotificationIds = [];

async function makeTempUser({ username, role, assignedBusiness, interestRole = null }) {
  const hash = await bcrypt.hash('TestPass#123', 10);
  await pool.execute('DELETE FROM users WHERE username = ?', [username]);
  const [res] = await pool.execute(
    `INSERT INTO users (full_name, username, password_hash, role, assigned_business, phone, is_active)
     VALUES (?, ?, ?, ?, ?, '9000000000', 1)`,
    [`Test ${username}`, username, hash, role, assignedBusiness]
  );
  const userId = res.insertId;
  createdUserIds.push(userId);

  if (interestRole) {
    const perms = JSON.stringify(DEFAULT_ROLE_PERMISSIONS[interestRole] || DEFAULT_ROLE_PERMISSIONS.AGENT);
    await pool.execute(
      `INSERT INTO interest_user_profiles (user_id, role, permissions, is_active, must_change_password)
       VALUES (?, ?, ?, 1, 0)`,
      [userId, interestRole, perms]
    );
  }

  const { token } = signUserToken({ id: userId, username, role });
  return { userId, token };
}

async function reqJson(path, { method = 'GET', token, body } = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  let data = null;
  try {
    data = await res.json();
  } catch (_) {}
  return { status: res.status, data };
}

test.before(async () => {
  await new Promise((resolve) => {
    server = http.createServer(app);
    server.listen(0, () => {
      baseUrl = `http://localhost:${server.address().port}`;
      resolve();
    });
  });
});

test.after(async () => {
  for (const nid of createdNotificationIds) {
    await pool.execute('DELETE FROM notifications WHERE id = ?', [nid]).catch(() => {});
  }
  for (const uid of createdUserIds) {
    await pool.execute('DELETE FROM interest_user_profiles WHERE user_id = ?', [uid]).catch(() => {});
    await pool.execute('DELETE FROM users WHERE id = ?', [uid]).catch(() => {});
  }
  if (server) {
    await new Promise((resolve) => server.close(resolve));
  }
  await pool.end();
});

test('Strict business & role isolation blocks cross-business API calls and privilege escalation', async () => {
  const suffix = Date.now().toString().slice(-6);
  const chitAdmin = await makeTempUser({
    username: `iso_chit_adm_${suffix}`,
    role: 'ADMIN',
    assignedBusiness: 'CHITFUND',
  });
  const chitAgent = await makeTempUser({
    username: `iso_chit_agt_${suffix}`,
    role: 'COLLECTION_AGENT',
    assignedBusiness: 'CHITFUND',
  });
  const finOwner = await makeTempUser({
    username: `iso_fin_own_${suffix}`,
    role: 'ADMIN',
    assignedBusiness: 'INTEREST',
    interestRole: 'OWNER',
  });
  const finManager = await makeTempUser({
    username: `iso_fin_mgr_${suffix}`,
    role: 'ADMIN',
    assignedBusiness: 'INTEREST',
    interestRole: 'MANAGER',
  });
  const finAgent = await makeTempUser({
    username: `iso_fin_agt_${suffix}`,
    role: 'COLLECTION_AGENT',
    assignedBusiness: 'INTEREST',
    interestRole: 'AGENT',
  });
  const finViewer = await makeTempUser({
    username: `iso_fin_vwr_${suffix}`,
    role: 'COLLECTION_AGENT',
    assignedBusiness: 'INTEREST',
    interestRole: 'VIEWER',
  });

  // 1. CHITFUND ADMIN & AGENT cannot hit FinLend /api/interest/* endpoints
  const chitAdmToFin = await reqJson('/api/interest/dashboard', { token: chitAdmin.token });
  assert.equal(chitAdmToFin.status, 403);
  const chitAgtToFin = await reqJson('/api/interest/loans', { token: chitAgent.token });
  assert.equal(chitAgtToFin.status, 403);

  // 2. INTEREST OWNER/MANAGER (even with users.role='ADMIN') & AGENT cannot hit ChitFund /api/admin/* or /api/agent/*
  const finOwnToChitAdmin = await reqJson('/api/admin/overview', { token: finOwner.token });
  assert.equal(finOwnToChitAdmin.status, 403);
  const finMgrToChitMembers = await reqJson('/api/admin/members', { token: finManager.token });
  assert.equal(finMgrToChitMembers.status, 403);
  const finAgtToChitAgent = await reqJson('/api/agent/my-routes', { token: finAgent.token });
  assert.equal(finAgtToChitAgent.status, 403);

  // 3. FinLend MANAGER cannot bypass OWNER-only endpoints
  const mgrCreateUser = await reqJson('/api/interest/users', {
    method: 'POST',
    token: finManager.token,
    body: { full_name: 'Bad', username: `bad_${suffix}`, temp_password: 'Password1', role: 'OWNER' },
  });
  assert.equal(mgrCreateUser.status, 403);
  const mgrResetPwd = await reqJson(`/api/interest/users/${finOwner.userId}/reset-password`, {
    method: 'POST',
    token: finManager.token,
    body: { new_password: 'HackedPassword' },
  });
  assert.equal(mgrResetPwd.status, 403);

  // 4. GET /api/interest/users/:id MUST NOT auto-provision profile for CHITFUND-only users
  const inspectChitAgent = await reqJson(`/api/interest/users/${chitAgent.userId}`, {
    token: finOwner.token,
  });
  assert.equal(inspectChitAgent.status, 404);
  const [[autoProfile]] = await pool.query(
    'SELECT id FROM interest_user_profiles WHERE user_id = ? LIMIT 1',
    [chitAgent.userId]
  );
  assert.equal(autoProfile, undefined);

  // 5. FinLend VIEWER is blocked from mutating day-closing and uploads
  const viewerDaySubmit = await reqJson('/api/interest/day-submit', {
    method: 'POST',
    token: finViewer.token,
    body: {},
  });
  assert.equal(viewerDaySubmit.status, 403);
  const viewerUpload = await reqJson('/api/upload/photo', {
    method: 'POST',
    token: finViewer.token,
    body: {},
  });
  assert.equal(viewerUpload.status, 403);

  // 6. Notifications strictly respect req.user.assigned_business & ownership (anti-IDOR)
  const [chitNotifRes] = await pool.execute(
    `INSERT INTO notifications (user_id, target_role, title, message, type, business, is_read)
     VALUES (NULL, 'ADMIN', 'Chit Private', 'Chit Secret Info', 'SYSTEM', 'chitfund', 0)`
  );
  createdNotificationIds.push(chitNotifRes.insertId);

  const finSpoofNotifs = await reqJson('/api/notifications?business=chitfund', {
    token: finOwner.token,
  });
  assert.equal(finSpoofNotifs.status, 200);
  const leaked = (finSpoofNotifs.data?.notifications || []).some((n) => n.id === chitNotifRes.insertId);
  assert.equal(leaked, false);

  const idorRead = await reqJson(`/api/notifications/${chitNotifRes.insertId}/read`, {
    method: 'PUT',
    token: finOwner.token,
    body: { is_read: true },
  });
  assert.equal(idorRead.status, 404);
});
