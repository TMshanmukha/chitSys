import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'http';
import app from '../src/server.js';
import { pool } from '../src/config/db.js';
import { env } from '../src/config/env.js';
import {
  CLOUDINARY_FOLDERS,
  detectImageMimeFromMagicBytes,
  isCloudinaryConfigured,
  resolveCloudinaryFolder,
} from '../src/services/cloudinaryService.js';
import { normalizeGender, sanitizePhotoUrl } from '../src/utils/profileUtils.js';
import { uploadPhoto } from '../src/controllers/uploadController.js';

function makeMockRes() {
  return {
    statusCode: 200,
    body: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
}

let server;
let baseUrl;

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
  if (server) {
    await new Promise((resolve) => server.close(resolve));
  }
  await pool.end();
});

test('detectImageMimeFromMagicBytes validates JPEG, PNG, and WebP signatures strictly', () => {
  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);
  const png = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d]);
  const webp = Buffer.concat([
    Buffer.from('RIFF'),
    Buffer.from([0x24, 0x00, 0x00, 0x00]),
    Buffer.from('WEBP'),
    Buffer.from([0x56, 0x50, 0x38, 0x20]),
  ]);
  const htmlSpoof = Buffer.from('<script>alert(1)</script>');

  assert.equal(detectImageMimeFromMagicBytes(jpeg), 'image/jpeg');
  assert.equal(detectImageMimeFromMagicBytes(png), 'image/png');
  assert.equal(detectImageMimeFromMagicBytes(webp), 'image/webp');
  assert.equal(detectImageMimeFromMagicBytes(htmlSpoof), null);
  assert.equal(detectImageMimeFromMagicBytes(Buffer.from([0xff, 0xd8])), null);
});

test('normalizeGender handles variants uniformly and preserves undefined for partial updates', () => {
  assert.equal(normalizeGender(undefined), undefined);
  assert.equal(normalizeGender(null), null);
  assert.equal(normalizeGender(''), null);
  assert.equal(normalizeGender('m'), 'MALE');
  assert.equal(normalizeGender('Female'), 'FEMALE');
  assert.equal(normalizeGender('o'), 'OTHER');
  assert.equal(normalizeGender('unknown'), null);
});

test('sanitizePhotoUrl allows explicit empty clear, HTTPS CDN URLs, small data URIs, and rejects invalid/oversized input', () => {
  assert.equal(sanitizePhotoUrl(undefined), undefined);
  assert.equal(sanitizePhotoUrl(null), null);
  assert.equal(sanitizePhotoUrl(''), null);
  assert.equal(
    sanitizePhotoUrl('  https://res.cloudinary.com/demo/image/upload/v1/sample.jpg  '),
    'https://res.cloudinary.com/demo/image/upload/v1/sample.jpg'
  );

  const smallDataUri = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
  assert.equal(sanitizePhotoUrl(smallDataUri), smallDataUri);

  assert.throws(() => sanitizePhotoUrl('javascript:alert(1)'), (err) => err.statusCode === 400);

  const oversized = `data:image/jpeg;base64,${'A'.repeat(950000)}`;
  assert.throws(() => sanitizePhotoUrl(oversized), (err) => err.statusCode === 413);
});

test('resolveCloudinaryFolder maps business entities and legacy folders cleanly', () => {
  assert.equal(resolveCloudinaryFolder({ folder: 'chitsys/members' }), CLOUDINARY_FOLDERS.CHITFUND_MEMBERS);
  assert.equal(resolveCloudinaryFolder({ folder: 'chitsys/customers' }), CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS);
  assert.equal(resolveCloudinaryFolder({ folder: 'chitsys/agents' }), CLOUDINARY_FOLDERS.CHITFUND_AGENTS);
  assert.equal(resolveCloudinaryFolder({ folder: 'chitsys/staff' }), CLOUDINARY_FOLDERS.FINLEND_STAFF);
  assert.equal(resolveCloudinaryFolder({ business: 'chitfund', category: 'member' }), CLOUDINARY_FOLDERS.CHITFUND_MEMBERS);
  assert.equal(resolveCloudinaryFolder({ business: 'finlend', category: 'customer' }), CLOUDINARY_FOLDERS.FINLEND_CUSTOMERS);
  assert.equal(resolveCloudinaryFolder({ folder: '../../etc/passwd' }), CLOUDINARY_FOLDERS.SHARED_AVATARS);
});

test('uploadPhoto returns 400 when missing file and 503 when Cloudinary env vars are unconfigured', async () => {
  const emptyReq = { body: {} };
  const emptyRes = makeMockRes();
  await uploadPhoto(emptyReq, emptyRes);
  assert.equal(emptyRes.statusCode, 400);
  assert.equal(emptyRes.body.success, false);

  const prev = {
    name: env.CLOUDINARY_CLOUD_NAME,
    key: env.CLOUDINARY_API_KEY,
    secret: env.CLOUDINARY_API_SECRET,
  };
  env.CLOUDINARY_CLOUD_NAME = '';
  env.CLOUDINARY_API_KEY = '';
  env.CLOUDINARY_API_SECRET = '';
  try {
    assert.equal(isCloudinaryConfigured(), false);
    const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);
    const unconfReq = { file: { buffer: jpeg }, body: {} };
    const unconfRes = makeMockRes();
    await uploadPhoto(unconfReq, unconfRes);
    assert.equal(unconfRes.statusCode, 503);
    assert.equal(unconfRes.body.code, 'CLOUDINARY_NOT_CONFIGURED');
  } finally {
    env.CLOUDINARY_CLOUD_NAME = prev.name;
    env.CLOUDINARY_API_KEY = prev.key;
    env.CLOUDINARY_API_SECRET = prev.secret;
  }
});

test('HTTP integration: /api/upload/photo auth & multipart, customer/member photo_url save + explicit clear + gender persistence', async () => {
  // 1. Unauthenticated upload rejected
  const unauthRes = await fetch(`${baseUrl}/api/upload/photo`, { method: 'POST' });
  assert.equal(unauthRes.status, 401);

  // 2. Login as Admin
  const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      role: 'ADMIN',
      username: env.BOOTSTRAP_ADMIN_USERNAME || 'admin',
      password: env.BOOTSTRAP_ADMIN_PASSWORD || 'admin',
    }),
  });
  const loginBody = await loginRes.json();
  assert.equal(loginRes.status, 200);
  assert.ok(loginBody.token);
  const authHeader = { Authorization: `Bearer ${loginBody.token}` };

  // 3. Multipart upload behavior check (if unconfigured -> 503, if spoofed -> 400/503)
  const fd = new FormData();
  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01]);
  fd.append('photo', new Blob([jpeg], { type: 'image/jpeg' }), 'test.jpg');
  const uploadRes = await fetch(`${baseUrl}/api/upload/photo`, {
    method: 'POST',
    headers: authHeader,
    body: fd,
  });
  const uploadJson = await uploadRes.json();
  if (!isCloudinaryConfigured()) {
    assert.equal(uploadRes.status, 503);
    assert.equal(uploadJson.code, 'CLOUDINARY_NOT_CONFIGURED');
  }

  // 4. Customer photo_url + gender CRUD + clear fix
  const uniquePhone = `9${String(Date.now()).slice(-9)}`;
  const sampleUrl = 'https://res.cloudinary.com/demo/image/upload/v1/chitsys/avatars/cust.jpg';
  let createdCustomerId = null;
  let createdMemberId = null;

  try {
    const createCustRes = await fetch(`${baseUrl}/api/interest/customers`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...authHeader },
      body: JSON.stringify({
        full_name: 'Cloudinary Test Borrower',
        phone: uniquePhone,
        photo_url: sampleUrl,
        gender: 'female',
      }),
    });
    const createCustJson = await createCustRes.json();
    assert.equal(createCustRes.status, 201);
    assert.equal(createCustJson.data.photo_url, sampleUrl);
    assert.equal(createCustJson.data.gender, 'FEMALE');
    createdCustomerId = createCustJson.data.id;

    // Verify clear photo bug is fixed (empty string clears photo_url -> null)
    const clearCustRes = await fetch(`${baseUrl}/api/interest/customers/${createdCustomerId}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json', ...authHeader },
      body: JSON.stringify({ photo_url: '' }),
    });
    const clearCustJson = await clearCustRes.json();
    assert.equal(clearCustRes.status, 200);
    assert.equal(clearCustJson.data.photo_url, null);
    assert.equal(clearCustJson.data.gender, 'FEMALE');

    // 5. ChitFund Member photo_url + gender CRUD + clear
    const memPhone = `8${String(Date.now()).slice(-9)}`;
    const memUrl = 'https://res.cloudinary.com/demo/image/upload/v1/chitsys/members/mem.jpg';
    const createMemRes = await fetch(`${baseUrl}/api/admin/members`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...authHeader },
      body: JSON.stringify({
        full_name: 'Cloudinary Test Member',
        phone: memPhone,
        photo_url: memUrl,
        gender: 'male',
      }),
    });
    const createMemJson = await createMemRes.json();
    assert.equal(createMemRes.status, 201);
    assert.equal(createMemJson.photo_url, memUrl);
    assert.equal(createMemJson.gender, 'MALE');
    createdMemberId = createMemJson.memberId;

    const clearMemRes = await fetch(`${baseUrl}/api/admin/members/${createdMemberId}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json', ...authHeader },
      body: JSON.stringify({ photo_url: '' }),
    });
    const clearMemJson = await clearMemRes.json();
    assert.equal(clearMemRes.status, 200);
    assert.equal(clearMemJson.data.photo_url, null);
    assert.equal(clearMemJson.data.gender, 'MALE');
  } finally {
    if (createdCustomerId) {
      await pool.query('DELETE FROM interest_customers WHERE id = ?', [createdCustomerId]).catch(() => {});
    }
    if (createdMemberId) {
      await pool.query('DELETE FROM members WHERE id = ?', [createdMemberId]).catch(() => {});
    }
  }
});
