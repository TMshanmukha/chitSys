import assert from 'node:assert/strict';
import test from 'node:test';
import { computeGroupReserveSummary } from '../src/utils/auctionReserve.js';

test('Auction Reserve & Carry-Forward Calculation Suite (No DB)', async (t) => {
  await t.test('1. Period 1 without dividend carries forward unspent pool (10000 - 9000 = 1000)', () => {
    const res = computeGroupReserveSummary([
      {
        id: 1,
        period_number: 1,
        draw_number: 1,
        auction_type: 'AUCTION',
        net_payable_amount: 8550,
        foreman_commission: 450,
        total_dividend: 0,
        double_chit_reserve: 0,
      },
    ], 10000);
    assert.equal(res.currentCarryBalance, 1000);
    assert.equal(res.auctionMetaMap.get(1).effective_carry_forward, 1000);
  });

  await t.test('2. Period 2 with equal member dividend (2000) adds 0 to carry balance (remains 1000)', () => {
    const res = computeGroupReserveSummary([
      {
        id: 1,
        period_number: 1,
        draw_number: 1,
        auction_type: 'AUCTION',
        net_payable_amount: 8550,
        foreman_commission: 450,
        total_dividend: 0,
        double_chit_reserve: 0,
      },
      {
        id: 2,
        period_number: 2,
        draw_number: 1,
        auction_type: 'AUCTION',
        net_payable_amount: 7600,
        foreman_commission: 400,
        total_dividend: 2000,
        double_chit_reserve: 0,
      },
    ], 10000);
    assert.equal(res.currentCarryBalance, 1000);
    assert.equal(res.auctionMetaMap.get(1).effective_carry_forward, 1000);
    assert.equal(res.auctionMetaMap.get(2).effective_carry_forward, 0);
  });

  await t.test('3. Period 2 consuming opening carry reduces reserve accordingly', () => {
    const res = computeGroupReserveSummary([
      {
        id: 1,
        period_number: 1,
        draw_number: 1,
        auction_type: 'AUCTION',
        net_payable_amount: 8550,
        foreman_commission: 450,
        total_dividend: 0,
        double_chit_reserve: 0,
      },
      {
        id: 2,
        period_number: 2,
        draw_number: 1,
        auction_type: 'AUCTION',
        opening_carry: 1000,
        available_pool_amount: 11000,
        net_payable_amount: 8550,
        foreman_commission: 450,
        total_dividend: 2000,
        double_chit_reserve: 0,
      },
    ], 10000);
    assert.equal(res.currentCarryBalance, 0);
  });
});
