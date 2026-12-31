import test from 'node:test';
import assert from 'node:assert';
import { getFriendlyErrorMessage } from '../src/utils/friendlyError.js';

test('Frontend Friendly Error Translator Suite', async (t) => {
  await t.test('1. Reports Axios network errors clearly', () => {
    const msg = getFriendlyErrorMessage({ code: 'ERR_NETWORK', message: 'Network Error' });
    assert.strictEqual(msg, 'Network issue. Please check your internet connection and try again.');
  });

  await t.test('2. Reports timeouts clearly', () => {
    const msg = getFriendlyErrorMessage({ code: 'ECONNABORTED', message: 'timeout of 15000ms exceeded' });
    assert.strictEqual(msg, 'Connection timed out. Please check your network and try again.');
  });

  await t.test('3. Shields raw SQL / DB table errors from users', () => {
    const msg = getFriendlyErrorMessage({
      response: { status: 500, data: { message: "Table 'chitfund_db.loans' doesn't exist" } },
    });
    assert.strictEqual(msg, 'Something went wrong. Please try again.');
  });

  await t.test('4. Shields Cloudinary configuration errors from users', () => {
    const msg = getFriendlyErrorMessage({
      response: { status: 503, data: { message: 'Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET' } },
    });
    assert.strictEqual(msg, 'Something went wrong. Please try again.');
    assert.ok(!msg.includes('CLOUDINARY'));
  });

  await t.test('5. Preserves clean 4xx validation messages', () => {
    const msg = getFriendlyErrorMessage({
      response: { status: 400, data: { message: 'Please enter a valid 10-digit phone number.' } },
    });
    assert.strictEqual(msg, 'Please enter a valid 10-digit phone number.');
  });
});
