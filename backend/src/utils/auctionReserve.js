/**
 * Authoritative auction carry-forward & reserve calculation utilities.
 * Ensures Period carry-forward, opening carry, and remaining chit group reserve
 * remain consistent across Dashboard, Chit Group Details, Auctions, and DB.
 */

export function computeGroupReserveSummary(auctions = [], groupPoolAmount = 0) {
  const poolBase = Number(groupPoolAmount || 0);
  const periodBuckets = new Map();

  for (const raw of auctions) {
    const pNum = Number(raw.period_number || 1);
    if (!periodBuckets.has(pNum)) periodBuckets.set(pNum, []);
    periodBuckets.get(pNum).push(raw);
  }

  const sortedPeriods = Array.from(periodBuckets.keys()).sort((a, b) => a - b);
  let reserveBalance = 0;
  const periodMap = new Map();
  const auctionMetaMap = new Map();

  for (const pNum of sortedPeriods) {
    const draws = periodBuckets
      .get(pNum)
      .slice()
      .sort((a, b) => Number(a.draw_number || 1) - Number(b.draw_number || 1) || Number(a.id || 0) - Number(b.id || 0));

    const firstDraw = draws[0];
    const hasRegularDraw = draws.some(
      (d) => Number(d.draw_number || 1) === 1 && String(d.auction_type || '').toUpperCase() !== 'SAVED_RESERVE'
    );
    const basePoolAdded = hasRegularDraw ? poolBase : 0;

    const storedAvailable =
      firstDraw?.available_pool_amount !== null && firstDraw?.available_pool_amount !== undefined
        ? Number(firstDraw.available_pool_amount)
        : null;
    const storedOpening = Number(firstDraw?.opening_carry || 0);

    const availablePool =
      storedAvailable !== null && storedAvailable > 0
        ? storedAvailable
        : Math.max(0, basePoolAdded + storedOpening);

    const openingCarryUsed = Math.max(0, Math.round((availablePool - basePoolAdded) * 100) / 100);

    const usedByWinners = draws.reduce(
      (sum, d) => sum + Number(d.net_payable_amount || 0) + Number(d.foreman_commission || 0),
      0
    );

    const distributedDividend = draws.reduce(
      (maxDiv, d) => Math.max(maxDiv, Number(d.total_dividend || 0)),
      0
    );

    const explicitCarry = draws.reduce(
      (maxCar, d) => Math.max(maxCar, Number(d.double_chit_reserve || 0)),
      0
    );

    let carryForward = 0;
    if (explicitCarry > 0) {
      carryForward = Math.round(explicitCarry * 100) / 100;
    } else if (distributedDividend > 0) {
      // Bid discount / leftover was divided among members, so nothing is added to carry-forward
      carryForward = 0;
    } else {
      carryForward = Math.max(0, Math.round((availablePool - usedByWinners) * 100) / 100);
    }

    reserveBalance = Math.max(
      0,
      Math.round((reserveBalance - openingCarryUsed + carryForward) * 100) / 100
    );

    periodMap.set(pNum, {
      periodNumber: pNum,
      basePoolAdded,
      openingCarryUsed,
      availablePool,
      usedByWinners: Math.round(usedByWinners * 100) / 100,
      distributedDividend: Math.round(distributedDividend * 100) / 100,
      carryForward,
      runningGroupReserve: reserveBalance,
    });

    const lastIdx = draws.length - 1;
    draws.forEach((d, idx) => {
      auctionMetaMap.set(Number(d.id), {
        opening_carry: openingCarryUsed,
        effective_pool_amount: idx === 0 ? availablePool : Math.max(0, availablePool - Number(draws[0].net_payable_amount || 0) - Number(draws[0].foreman_commission || 0)),
        effective_carry_forward: idx === lastIdx ? carryForward : 0,
      });
    });
  }

  return {
    currentCarryBalance: Math.round(reserveBalance * 100) / 100,
    periodMap,
    auctionMetaMap,
  };
}
