import test from 'node:test';
import assert from 'node:assert';
import { roundMoney, calculateLoanSchedule } from '../src/services/interestCalculationEngine.js';
import { previewSchemeCalculation } from '../src/controllers/interestController.js';

function createMockRes() {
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

test('FinLend Calculation Engine & Preview Validation Suite (No DB)', async (t) => {
  await t.test('1. roundMoney rounds half-up cleanly to 2 decimals', () => {
    assert.strictEqual(roundMoney(10.005), 10.01);
    assert.strictEqual(roundMoney('2450.5'), 2450.5);
    assert.strictEqual(roundMoney('not-a-number'), 0);
  });

  await t.test('2. FLAT monthly calculation matches principal + rate * tenure', () => {
    const out = calculateLoanSchedule({
      principal: 100000,
      interest_rate: 2,
      rate_period: 'MONTHLY',
      calculation_method: 'FLAT',
      repayment_frequency: 'MONTHLY',
      tenure_periods: 12,
      start_date: '2026-12-01',
    });
    assert.strictEqual(out.total_interest_expected, 24000);
    assert.strictEqual(out.total_payable, 124000);
    assert.strictEqual(out.schedules.length, 12);
  });

  await t.test('3. REDUCING_BALANCE & INTEREST_ONLY generate valid schedules matching tenure', () => {
    const emi = calculateLoanSchedule({
      principal: 50000,
      interest_rate: 18,
      rate_period: 'ANNUAL',
      calculation_method: 'REDUCING_BALANCE',
      repayment_frequency: 'MONTHLY',
      tenure_periods: 12,
      start_date: '2026-12-01',
    });
    assert.strictEqual(emi.schedules.length, 12);
    assert.ok(emi.total_payable > 50000);

    const bullet = calculateLoanSchedule({
      principal: 100000,
      interest_rate: 2,
      rate_period: 'MONTHLY',
      calculation_method: 'INTEREST_ONLY',
      repayment_frequency: 'MONTHLY',
      tenure_periods: 6,
      start_date: '2026-12-01',
    });
    assert.strictEqual(bullet.schedules.length, 6);
    assert.strictEqual(bullet.total_interest_expected, 12000);
    assert.strictEqual(bullet.total_payable, 112000);
  });

  await t.test('4. previewSchemeCalculation accepts principal_amount alias accurately', async () => {
    const req = {
      body: {
        principal_amount: 100000,
        interest_rate: 2,
        rate_period: 'MONTHLY',
        calculation_method: 'FLAT',
        repayment_frequency: 'MONTHLY',
        tenure_periods: 12,
      },
    };
    const res = createMockRes();
    await previewSchemeCalculation(req, res);
    assert.strictEqual(res.statusCode, 200);
    assert.strictEqual(res.body.success, true);
    assert.strictEqual(res.body.data.total_payable, 124000);
  });

  await t.test('5. previewSchemeCalculation rejects negative principal or zero tenure with 400', async () => {
    const req = {
      body: {
        principal_amount: -1000,
        interest_rate: 10,
        tenure_periods: 0,
      },
    };
    const res = createMockRes();
    await previewSchemeCalculation(req, res);
    assert.strictEqual(res.statusCode, 400);
    assert.strictEqual(res.body.success, false);
  });
});
