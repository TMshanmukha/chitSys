import bcrypt from 'bcryptjs';
import { pool, ensureDefaultSchemes, ensureHolidaysTable } from '../src/config/db.js';
import { getTodayIST } from '../src/utils/dateUtils.js';

const FIRST_NAMES_M = [
  'Aarav', 'Karthik', 'Ramesh', 'Suresh', 'Mahesh', 'Naresh', 'Vikram', 'Rohan', 'Prakash', 'Venkat',
  'Srinivas', 'Nikhil', 'Arjun', 'Siddharth', 'Harish', 'Ganesh', 'Rajesh', 'Vijay', 'Anil', 'Kiran',
  'Praveen', 'Chandra', 'Madhav', 'Gopal', 'Mohan', 'Raghav', 'Tarun', 'Deepak', 'Santosh', 'Naveen',
  'Ashok', 'Sunil', 'Ravi', 'Manoj', 'Satish', 'Uday', 'Shiva', 'Bharath', 'Lokesh', 'Dinesh',
  'Pavan', 'Teja', 'Aditya', 'Sai', 'Varun', 'Vivek', 'Surya', 'Phanindra', 'Kalyan', 'Balaji',
];
const FIRST_NAMES_F = [
  'Lakshmi', 'Kavitha', 'Ananya', 'Divya', 'Sneha', 'Priya', 'Padma', 'Swathi', 'Meena', 'Radha',
  'Geetha', 'Saritha', 'Sujatha', 'Nandini', 'Harika', 'Keerthi', 'Sandhya', 'Bhavani', 'Pavani', 'Revathi',
  'Anitha', 'Mamatha', 'Vani', 'Usha', 'Aparna', 'Sravani', 'Deepthi', 'Jyothi', 'Kalyani', 'Pooja',
  'Rani', 'Rekha', 'Shobha', 'Madhavi', 'Archana', 'lavanya', 'Ramya', 'Vijaya', 'Sailaja', 'Sirisha',
];
const LAST_NAMES = [
  'Sharma', 'Reddy', 'Rao', 'Naidu', 'Nair', 'Iyer', 'Verma', 'Gupta', 'Deshmukh', 'Malhotra',
  'Patel', 'Kulkarni', 'Choudhary', 'Babu', 'Varma', 'Prasad', 'Murthy', 'Sastry', 'Pillai', 'Joshi',
];
const STREETS = [
  'Main Bazar', 'Gandhi Nagar', 'Station Road', 'Market Yard', 'Clock Tower', 'Temple Street',
  'Bank Colony', 'Collectorate Road', 'Nehru Chowk', 'Ring Road',
];

function shiftDateYMD(ymdStr, offsetDays) {
  const [y, m, d] = ymdStr.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + offsetDays));
  return dt.toISOString().slice(0, 10);
}

const MIDDLE_INITIALS = 'ABCDEFGHJKLMNPRSTV'.split('');

function buildMemberProfile(index) {
  const isFemale = index % 3 === 1;
  const firstPool = isFemale ? FIRST_NAMES_F : FIRST_NAMES_M;
  const first = firstPool[index % firstPool.length];
  const capitalizedFirst = first.charAt(0).toUpperCase() + first.slice(1);
  const last = LAST_NAMES[Math.floor(index / firstPool.length) % LAST_NAMES.length];
  const cycle = Math.floor(index / (firstPool.length * LAST_NAMES.length));
  const middle = cycle > 0 ? ` ${MIDDLE_INITIALS[(cycle - 1) % MIDDLE_INITIALS.length]}.` : '';
  const tagNum = index + 1;
  const portraitNum = (index % 90) + 1;
  const photo = `https://randomuser.me/api/portraits/${isFemale ? 'women' : 'men'}/${portraitNum}.jpg`;
  const address = `Shop #${tagNum}, ${STREETS[index % STREETS.length]}`;
  return {
    full_name: `${capitalizedFirst}${middle} ${last}`.trim(),
    gender: isFemale ? 'FEMALE' : 'MALE',
    photo_url: photo,
    address,
    phone: String(9100000001 + index),
    member_code: `MEM-${String(tagNum).padStart(4, '0')}`,
    kyc_type: index % 2 === 0 ? 'Aadhaar' : 'PAN',
    kyc_number: index % 2 === 0
      ? `${4200 + (index % 5000)} ${1100 + index} ${7000 + index}`
      : `ABCDE${String(1000 + index).slice(-4)}K`,
  };
}

async function runSeed() {
  await ensureDefaultSchemes();
  await ensureHolidaysTable();

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const today = getTodayIST();
    const d1 = shiftDateYMD(today, -1);
    const d2 = shiftDateYMD(today, -2);
    const d3 = shiftDateYMD(today, -3);
    const d4 = shiftDateYMD(today, -4);
    const d5 = shiftDateYMD(today, -5);
    const plus1 = shiftDateYMD(today, 1);
    const plus3 = shiftDateYMD(today, 3);
    const plus5 = shiftDateYMD(today, 5);

    // Check if verification groups already seeded
    const [[existingVerify]] = await conn.query(
      "SELECT COUNT(*) as cnt FROM chit_groups WHERE group_code = 'DLY-DBL-101'"
    );
    if (existingVerify.cnt > 0) {
      console.log('Verification ChitFund data already exists. Skipping duplicate ChitFund insert.');
    } else {
      const [[adminUser]] = await conn.query(
        "SELECT id FROM users WHERE role IN ('SUPER_ADMIN','ADMIN') ORDER BY id ASC LIMIT 1"
      );
      const adminId = adminUser?.id || 1;
      const passwordHash = await bcrypt.hash('agent123', 10);

      // 1. Seed 3 ChitFund Collection Agents
      const agentSpecs = [
        {
          full_name: 'Venkatesh Rao',
          username: 'agent1',
          phone: '9848011111',
          photo_url: 'https://randomuser.me/api/portraits/men/11.jpg',
          gender: 'MALE',
          created_at: `${shiftDateYMD(today, -20)} 09:00:00`,
        },
        {
          full_name: 'Srinivas Reddy',
          username: 'agent2',
          phone: '9848022222',
          photo_url: 'https://randomuser.me/api/portraits/men/22.jpg',
          gender: 'MALE',
          created_at: `${shiftDateYMD(today, -18)} 09:00:00`,
        },
        {
          full_name: 'Kavitha Devi',
          username: 'agent3',
          phone: '9848033333',
          photo_url: 'https://randomuser.me/api/portraits/women/12.jpg',
          gender: 'FEMALE',
          created_at: `${shiftDateYMD(today, -15)} 09:00:00`,
        },
      ];

      const agentIds = [];
      for (const ag of agentSpecs) {
        const [ex] = await conn.query('SELECT id FROM users WHERE username = ? LIMIT 1', [ag.username]);
        if (ex.length > 0) {
          agentIds.push(ex[0].id);
        } else {
          const [res] = await conn.query(
            `INSERT INTO users (full_name, username, password_hash, role, assigned_business, phone, photo_url, gender, is_active, created_by, created_at)
             VALUES (?, ?, ?, 'COLLECTION_AGENT', 'CHITFUND', ?, ?, ?, 1, ?, ?)`,
            [ag.full_name, ag.username, passwordHash, ag.phone, ag.photo_url, ag.gender, adminId, ag.created_at]
          );
          agentIds.push(res.insertId);
        }
      }

      // 2. Seed 463 Members in 1 bulk insert (20 + 40 + 100 + 300 + 3)
      const totalMembersCount = 20 + 40 + 100 + 300 + 3;
      const memberRows = [];
      for (let i = 0; i < totalMembersCount; i++) {
        const p = buildMemberProfile(i);
        memberRows.push([
          p.member_code,
          p.full_name,
          p.phone,
          null,
          p.address,
          p.kyc_type,
          p.kyc_number,
          p.photo_url,
          p.gender,
          1,
          adminId,
        ]);
      }

      const [memInsert] = await conn.query(
        `INSERT INTO members (member_code, full_name, phone, alternate_phone, address, kyc_type, kyc_number, photo_url, gender, is_active, created_by)
         VALUES ?`,
        [memberRows]
      );
      const firstMemberId = memInsert.insertId;
      const allMemberIds = Array.from({ length: totalMembersCount }, (_, i) => firstMemberId + i);

      // 3. Seed 5 Chit Groups (20, 40, 100, 300, 3 members)
      const groupSpecs = [
        {
          code: 'DLY-DBL-101',
          name: 'Main Bazar Daily 20',
          freq: 'DAILY',
          type: 'DOUBLE_CHIT',
          routeCat: 'DAILY_ROUTE',
          loc: 'Main Bazar',
          inst: 1000,
          pool: 100000,
          duration: 20,
          limit: 20,
          start: shiftDateYMD(today, -15),
          memberCount: 20,
        },
        {
          code: 'MTH-AUC-102',
          name: 'Gandhi Nagar Monthly 40',
          freq: 'MONTHLY',
          type: 'AUCTION_CHIT',
          routeCat: 'MONTHLY_ROUTE',
          loc: 'Gandhi Nagar',
          inst: 10000,
          pool: 400000,
          duration: 40,
          limit: 40,
          start: shiftDateYMD(today, -20),
          memberCount: 40,
        },
        {
          code: 'MTH-AUC-103',
          name: 'Wholesale Traders Big 100',
          freq: 'MONTHLY',
          type: 'AUCTION_CHIT',
          routeCat: 'MONTHLY_ROUTE',
          loc: 'Market Yard',
          inst: 25000,
          pool: 2500000,
          duration: 100,
          limit: 100,
          start: shiftDateYMD(today, -25),
          memberCount: 100,
        },
        {
          code: 'DLY-DBL-104',
          name: 'Metro Mega Pool 300',
          freq: 'DAILY',
          type: 'DOUBLE_CHIT',
          routeCat: 'DAILY_ROUTE',
          loc: 'Ring Road',
          inst: 5000,
          pool: 5000000,
          duration: 300,
          limit: 300,
          start: shiftDateYMD(today, -12),
          memberCount: 300,
        },
        {
          code: 'DLY-DBL-105',
          name: 'Express Mini 3',
          freq: 'DAILY',
          type: 'DOUBLE_CHIT',
          routeCat: 'DAILY_ROUTE',
          loc: 'Station Road',
          inst: 2000,
          pool: 30000,
          duration: 15,
          limit: 3,
          start: shiftDateYMD(today, -10),
          memberCount: 3,
        },
      ];

      const groupIds = [];
      const groupMembersByGroup = [];
      let cursor = 0;

      for (const gs of groupSpecs) {
        const [gRes] = await conn.query(
          `INSERT INTO chit_groups (group_code, group_name, frequency, location_name, installment_amount, total_pool_amount, duration_periods, total_members_limit, start_date, status, created_by, chit_type, route_category, foreman_commission_percent, max_bid_percent)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'ACTIVE', ?, ?, ?, 5.00, 35.00)`,
          [gs.code, gs.name, gs.freq, gs.loc, gs.inst, gs.pool, gs.duration, gs.limit, gs.start, adminId, gs.type, gs.routeCat]
        );
        const gid = gRes.insertId;
        groupIds.push(gid);

        const slice = allMemberIds.slice(cursor, cursor + gs.memberCount);
        cursor += gs.memberCount;
        groupMembersByGroup.push(slice);

        const membershipRows = slice.map((mid, idx) => [
          gid,
          mid,
          idx + 1,
          gs.start,
          'ACTIVE',
          0,
          null,
          null,
        ]);
        await conn.query(
          `INSERT INTO group_memberships (group_id, member_id, ticket_number, joined_date, status, is_prized, prized_period, prized_auction_id)
           VALUES ?`,
          [membershipRows]
        );
      }

      // 4. Collections across days, modes (CASH & UPI), and agents
      const colRows = [];
      let recCounter = 1001;
      const pushCol = (gid, mid, aid, amount, method, dateStr, note) => {
        colRows.push([
          `REC-${today.replace(/-/g, '')}-${recCounter++}`,
          gid,
          mid,
          aid,
          amount,
          amount,
          0,
          0,
          method,
          method === 'UPI' ? `UPI${recCounter}` : null,
          dateStr,
          '10:30:00',
          'RECONCILED',
          adminId,
          note,
        ]);
      };

      // Group 1 (20 members, inst ₹1,000): Total = ₹28,000
      const g1Mems = groupMembersByGroup[0];
      for (let i = 0; i < 10; i++) {
        pushCol(groupIds[0], g1Mems[i], agentIds[0], 1000, 'CASH', d4, 'Day 1 instalment');
        pushCol(groupIds[0], g1Mems[i], agentIds[0], 1000, i % 2 === 0 ? 'CASH' : 'UPI', d2, 'Day 2 instalment');
      }
      for (let i = 10; i < 15; i++) {
        pushCol(groupIds[0], g1Mems[i], agentIds[1], 1000, 'CASH', d1, 'Regular instalment');
      }
      for (let i = 0; i < 3; i++) {
        pushCol(groupIds[0], g1Mems[i], agentIds[0], 1000, i === 2 ? 'UPI' : 'CASH', today, 'Today collection');
      }

      // Group 2 (40 members, inst ₹10,000): Total = ₹3,15,000
      const g2Mems = groupMembersByGroup[1];
      for (let i = 0; i < 25; i++) {
        pushCol(groupIds[1], g2Mems[i], agentIds[i % 2], 10000, i % 3 === 0 ? 'UPI' : 'CASH', d3, 'Monthly round 1');
      }
      for (let i = 25; i < 30; i++) {
        pushCol(groupIds[1], g2Mems[i], agentIds[2], 5000, 'CASH', d1, 'Partial monthly payment');
      }
      for (let i = 30; i < 34; i++) {
        pushCol(groupIds[1], g2Mems[i], agentIds[2], 10000, i === 33 ? 'UPI' : 'CASH', today, 'Today monthly instalment');
      }

      // Group 3 (100 members, inst ₹25,000): Total = ₹8,50,000
      const g3Mems = groupMembersByGroup[2];
      for (let i = 0; i < 30; i++) {
        pushCol(groupIds[2], g3Mems[i], i % 2 === 0 ? agentIds[1] : adminId, 25000, i % 2 === 0 ? 'UPI' : 'CASH', d2, 'Wholesale big chit payment');
      }
      for (let i = 30; i < 34; i++) {
        pushCol(groupIds[2], g3Mems[i], agentIds[1], 25000, 'UPI', today, 'Today big chit payment');
      }

      // Group 4 (300 members, inst ₹5,000): Total = ₹2,30,000
      const g4Mems = groupMembersByGroup[3];
      for (let i = 0; i < 40; i++) {
        pushCol(groupIds[3], g4Mems[i], agentIds[i % 3], 5000, i % 4 === 0 ? 'UPI' : 'CASH', d1, 'Mega pool instalment');
      }
      for (let i = 40; i < 46; i++) {
        pushCol(groupIds[3], g4Mems[i], agentIds[0], 5000, i === 45 ? 'UPI' : 'CASH', today, 'Today mega pool instalment');
      }

      // Group 5 (3 members, inst ₹2,000): Total = ₹12,000
      const g5Mems = groupMembersByGroup[4];
      for (let i = 0; i < 3; i++) {
        pushCol(groupIds[4], g5Mems[i], agentIds[2], 2000, 'CASH', d3, 'Mini chit day 1');
        pushCol(groupIds[4], g5Mems[i], agentIds[2], 2000, 'UPI', d1, 'Mini chit day 2');
      }

      await conn.query(
        `INSERT INTO collections (receipt_number, group_id, member_id, agent_id, amount, normal_amount, advance_amount, advance_adjusted_amount, payment_method, payment_reference, collection_date, collection_time, verification_status, reconciled_by, notes)
         VALUES ?`,
        [colRows]
      );

      // 5. Auctions, Member Dividends & Payouts across all 5 Groups
      const auctionEntries = [
        // Group 1 (₹1,00,000): Pole 1 ₹60,000 (Paid), Pole 2 ₹15,000 (Pending), Carry = ₹25,000
        {
          groupId: groupIds[0],
          period: 1,
          draw: 1,
          type: 'DOUBLE_CHIT_DRAW',
          memberId: g1Mems[0],
          ticket: 1,
          bidDiscount: 40000,
          comm: 3000,
          totalDiv: 0,
          divPerMem: 0,
          netPayable: 57000,
          nextInst: 1000,
          date: d3,
          payoutStatus: 'DISBURSED',
          payoutRef: 'NEFT-G1-P1',
          reserve: 0,
        },
        {
          groupId: groupIds[0],
          period: 1,
          draw: 2,
          type: 'DOUBLE_CHIT_DRAW',
          memberId: g1Mems[1],
          ticket: 2,
          bidDiscount: 25000,
          comm: 750,
          totalDiv: 0,
          divPerMem: 0,
          netPayable: 14250,
          nextInst: 1000,
          date: d3,
          payoutStatus: 'PENDING',
          payoutRef: null,
          reserve: 25000,
        },
        // Group 2 (₹4,00,000): Pole 1 ₹3,20,000 (Paid), Dividend ₹80,000 / 40 = ₹2,000 each
        {
          groupId: groupIds[1],
          period: 1,
          draw: 1,
          type: 'AUCTION',
          memberId: g2Mems[0],
          ticket: 1,
          bidDiscount: 80000,
          comm: 16000,
          totalDiv: 80000,
          divPerMem: 2000,
          netPayable: 304000,
          nextInst: 10000,
          date: d2,
          payoutStatus: 'DISBURSED',
          payoutRef: 'RTGS-G2-P1',
          reserve: 0,
          divideMembers: g2Mems,
        },
        // Group 3 (₹25,00,000): Pole 1 ₹20,00,000 (Paid), Dividend ₹5,00,000 / 100 = ₹5,000 each
        {
          groupId: groupIds[2],
          period: 1,
          draw: 1,
          type: 'AUCTION',
          memberId: g3Mems[0],
          ticket: 1,
          bidDiscount: 500000,
          comm: 100000,
          totalDiv: 500000,
          divPerMem: 5000,
          netPayable: 1900000,
          nextInst: 25000,
          date: d1,
          payoutStatus: 'DISBURSED',
          payoutRef: 'RTGS-G3-P1',
          reserve: 0,
          divideMembers: g3Mems,
        },
        // Group 4 (₹50,00,000): Pole 1 ₹42,00,000 (Paid), Pole 2 ₹6,00,000 (Pending), Carry = ₹2,00,000
        {
          groupId: groupIds[3],
          period: 1,
          draw: 1,
          type: 'DOUBLE_CHIT_DRAW',
          memberId: g4Mems[0],
          ticket: 1,
          bidDiscount: 800000,
          comm: 210000,
          totalDiv: 0,
          divPerMem: 0,
          netPayable: 3990000,
          nextInst: 5000,
          date: d1,
          payoutStatus: 'DISBURSED',
          payoutRef: 'RTGS-G4-P1',
          reserve: 0,
        },
        {
          groupId: groupIds[3],
          period: 1,
          draw: 2,
          type: 'DOUBLE_CHIT_DRAW',
          memberId: g4Mems[1],
          ticket: 2,
          bidDiscount: 200000,
          comm: 30000,
          totalDiv: 0,
          divPerMem: 0,
          netPayable: 570000,
          nextInst: 5000,
          date: d1,
          payoutStatus: 'PENDING',
          payoutRef: null,
          reserve: 200000,
        },
        // Group 5 (₹30,000): Pole 1 ₹24,000 (Paid), Carry = ₹6,000
        {
          groupId: groupIds[4],
          period: 1,
          draw: 1,
          type: 'DOUBLE_CHIT_DRAW',
          memberId: g5Mems[0],
          ticket: 1,
          bidDiscount: 6000,
          comm: 1200,
          totalDiv: 0,
          divPerMem: 0,
          netPayable: 22800,
          nextInst: 2000,
          date: d2,
          payoutStatus: 'DISBURSED',
          payoutRef: 'IMPS-G5-P1',
          reserve: 6000,
        },
      ];

      for (let i = 0; i < auctionEntries.length; i++) {
        const ae = auctionEntries[i];
        const [aRes] = await conn.query(
          `INSERT INTO auctions (group_id, period_number, draw_number, auction_type, winning_member_id, winning_ticket_number, bid_discount, foreman_commission, total_dividend, double_chit_reserve, dividend_per_member, net_payable_amount, next_installment_payable, auction_date, payout_status, payout_reference, conducted_by, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          [
            ae.groupId,
            ae.period,
            ae.draw,
            ae.type,
            ae.memberId,
            ae.ticket,
            ae.bidDiscount,
            ae.comm,
            ae.totalDiv,
            ae.reserve,
            ae.divPerMem,
            ae.netPayable,
            ae.nextInst,
            ae.date,
            ae.payoutStatus,
            ae.payoutRef,
            adminId,
            `Verification auction round ${ae.period} pole ${ae.draw}`,
          ]
        );
        const auctionId = aRes.insertId;

        await conn.query(
          'UPDATE group_memberships SET is_prized = 1, prized_period = ?, prized_auction_id = ? WHERE group_id = ? AND member_id = ?',
          [ae.period, auctionId, ae.groupId, ae.memberId]
        );

        await conn.query(
          `INSERT INTO payouts (payout_number, group_id, member_id, period_number, gross_chit_amount, bid_discount, net_payable_amount, payout_date, payment_method, payment_reference, approved_by, status, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'NEFT_RTGS', ?, ?, ?, ?)`,
          [
            `PAY-VER-${100 + i}`,
            ae.groupId,
            ae.memberId,
            ae.period,
            ae.netPayable + ae.comm,
            ae.bidDiscount,
            ae.netPayable,
            ae.date,
            ae.payoutRef,
            adminId,
            ae.payoutStatus === 'DISBURSED' ? 'DISBURSED' : 'PENDING_APPROVAL',
            `Pole ${ae.draw} prize payout`,
          ]
        );

        if (ae.divideMembers && ae.divPerMem > 0) {
          const divRows = ae.divideMembers.map((mid, idx) => [
            auctionId,
            ae.groupId,
            mid,
            idx + 1,
            ae.period,
            ae.draw,
            ae.divPerMem,
            ae.nextInst,
            ae.date,
            mid === ae.memberId ? 1 : 0,
            'CREDITED',
            'Equal member dividend distribution',
          ]);
          await conn.query(
            `INSERT INTO member_dividends (auction_id, group_id, member_id, ticket_number, period_number, draw_number, dividend_amount, net_installment_due, credited_date, is_prized, status, notes)
             VALUES ?`,
            [divRows]
          );
        }
      }

      // 6. Agent Day Submissions (Computed directly from colRows so Agent Profile & Day Close match 100%)
      const sumAgentDate = (aid, dateStr) => {
        const list = colRows.filter((r) => r[3] === aid && r[10] === dateStr);
        const cash = list.filter((r) => r[8] === 'CASH').reduce((s, r) => s + Number(r[4]), 0);
        const upi = list.filter((r) => r[8] !== 'CASH').reduce((s, r) => s + Number(r[4]), 0);
        return { cash, upi, total: cash + upi, count: list.length };
      };
      const a0d2 = sumAgentDate(agentIds[0], d2);
      const a1d1 = sumAgentDate(agentIds[1], d1);
      const a2d1 = sumAgentDate(agentIds[2], d1);

      await conn.query(
        `INSERT INTO agent_day_submissions (agent_id, work_date, cash_collected, upi_collected, cheque_collected, total_collected, total_receipts, total_stops_visited, total_stops_pending, status, submitted_at, approved_by, approval_date, approved_at, admin_notes, verified_cash_amount, verified_upi_amount)
         VALUES
         (?, ?, ?, ?, 0.00, ?, ?, ?, 0, 'APPROVED', NOW(), ?, ?, NOW(), 'Cash verified and approved.', ?, ?),
         (?, ?, ?, ?, 0.00, ?, ?, ?, 0, 'PENDING_APPROVAL', NOW(), NULL, NULL, NULL, NULL, NULL, NULL),
         (?, ?, ?, ?, 0.00, ?, ?, ?, 0, 'PENDING_APPROVAL', NOW(), NULL, NULL, NULL, NULL, NULL, NULL)`,
        [
          agentIds[0], d2, a0d2.cash, a0d2.upi, a0d2.total, a0d2.count, a0d2.count, adminId, d2, a0d2.cash, a0d2.upi,
          agentIds[1], d1, a1d1.cash, a1d1.upi, a1d1.total, a1d1.count, a1d1.count,
          agentIds[2], d1, a2d1.cash, a2d1.upi, a2d1.total, a2d1.count, a2d1.count,
        ]
      );

      // 7. Agent Leaves (Approved & Pending) + Company Holidays
      await conn.query(
        `INSERT INTO agent_leaves (agent_id, leave_date, reason, status, reviewed_by, reviewed_at)
         VALUES
         (?, ?, 'Family function', 'APPROVED', ?, NOW()),
         (?, ?, 'Medical appointment', 'PENDING', NULL, NULL),
         (?, ?, 'Personal work', 'APPROVED', ?, NOW()),
         (?, ?, 'Out of station', 'PENDING', NULL, NULL),
         (?, ?, 'Festival travel', 'PENDING', NULL, NULL)`,
        [
          agentIds[0], d5, adminId,
          agentIds[0], plus1,
          agentIds[1], d4, adminId,
          agentIds[1], plus3,
          agentIds[2], plus5,
        ]
      );

      await conn.query(
        `INSERT INTO company_holidays (holiday_date, title, holiday_type, description, created_by)
         VALUES
         (?, 'Christmas', 'FESTIVAL', 'Company festival holiday', ?),
         ('2027-01-14', 'Sankranti', 'FESTIVAL', 'Harvest festival holiday', ?),
         ('2027-01-26', 'Republic Day', 'PUBLIC', 'National holiday', ?)
         ON DUPLICATE KEY UPDATE title = VALUES(title)`,
        [d5, adminId, adminId, adminId]
      );

      // 8. Collection Edit Request (1 Pending sample)
      const [[sampleCol]] = await conn.query(
        'SELECT id, group_id, member_id, amount FROM collections ORDER BY id ASC LIMIT 1'
      );
      if (sampleCol) {
        await conn.query(
          `INSERT INTO collection_edit_requests (collection_id, agent_id, group_id, member_id, current_amount, current_payment_method, requested_amount, requested_payment_method, reason, status, request_type)
           VALUES (?, ?, ?, ?, ?, 'CASH', 1500.00, 'CASH', 'Member paid extra ₹500 towards next day instalment', 'PENDING', 'AMOUNT_CORRECTION')`,
          [sampleCol.id, agentIds[0], sampleCol.group_id, sampleCol.member_id, sampleCol.amount]
        );
      }

      // 9. Clean Notifications (no emojis)
      await conn.query(
        `INSERT INTO notifications (user_id, target_role, title, message, type, link, business, is_read)
         VALUES
         (NULL, 'ADMIN', 'New Chit Groups Ready', '5 verification chit groups (20, 40, 100, 300, and 3 members) have been configured.', 'GENERAL', '/admin/chit-groups', 'chitfund', 0),
         (NULL, 'ADMIN', 'Day Close Submissions Pending', '2 agent shift day-close handovers are awaiting physical cash verification.', 'COLLECTION', '/admin/day-reviews', 'chitfund', 0),
         (NULL, 'ADMIN', 'Leave Requests Pending', '3 agent leave requests are waiting for review.', 'GENERAL', '/admin/leaves', 'chitfund', 1)`,
        []
      );
    }

    // 10. Seed FinLend Pro Verification Data
    const [[existingFL]] = await conn.query('SELECT COUNT(*) as cnt FROM interest_loans');
    if (existingFL.cnt > 0) {
      console.log('FinLend Pro data already exists. Skipping duplicate FinLend insert.');
    } else {
      const [[adminUser]] = await conn.query(
        "SELECT id, phone FROM users WHERE role IN ('SUPER_ADMIN','ADMIN') ORDER BY id ASC LIMIT 1"
      );
      const adminId = adminUser?.id || 1;
      const pwHash = await bcrypt.hash('agent123', 10);

      // FinLend Agent user + interest profiles
      let finAgentId;
      const [exFinAgent] = await conn.query("SELECT id FROM users WHERE username = 'finagent1' LIMIT 1");
      if (exFinAgent.length > 0) {
        finAgentId = exFinAgent[0].id;
      } else {
        const [faRes] = await conn.query(
          `INSERT INTO users (full_name, username, password_hash, role, assigned_business, phone, photo_url, gender, is_active, created_by)
           VALUES ('Ramesh Varma', 'finagent1', ?, 'COLLECTION_AGENT', 'INTEREST', '9848055555', 'https://randomuser.me/api/portraits/men/35.jpg', 'MALE', 1, ?)`,
          [pwHash, adminId]
        );
        finAgentId = faRes.insertId;
      }

      await conn.query(
        `INSERT IGNORE INTO interest_user_profiles (user_id, role, permissions, phone, assigned_area, daily_target, is_active, must_change_password, created_by)
         VALUES
         (?, 'OWNER', '{"manage_users":true,"create_loan":true,"collect":true,"reports":true}', ?, 'Head Office', 0, 1, 0, ?),
         (?, 'AGENT', '{"create_loan":false,"collect":true}', '9848055555', 'Main Market Route', 25000, 1, 0, ?)`,
        [adminId, adminUser?.phone || '9876543210', adminId, finAgentId, adminId]
      );

      // 5 FinLend Customers with real photos
      const flCustomers = [
        { code: 'CUST-2026-0001', name: 'K. Ramesh Textiles', phone: '9876100001', city: 'Vijayawada', addr: 'Shop 12, Cloth Market', gender: 'MALE', photo: 'https://randomuser.me/api/portraits/men/41.jpg' },
        { code: 'CUST-2026-0002', name: 'S. Lakshmi Provision', phone: '9876100002', city: 'Vijayawada', addr: '4-51, Gandhi Nagar', gender: 'FEMALE', photo: 'https://randomuser.me/api/portraits/women/42.jpg' },
        { code: 'CUST-2026-0003', name: 'V. Suresh Traders', phone: '9876100003', city: 'Guntur', addr: 'Stall 8, Market Yard', gender: 'MALE', photo: 'https://randomuser.me/api/portraits/men/43.jpg' },
        { code: 'CUST-2026-0004', name: 'P. Rajesh Electronics', phone: '9876100004', city: 'Vijayawada', addr: 'Plot 102, Bus Stand Road', gender: 'MALE', photo: 'https://randomuser.me/api/portraits/men/44.jpg' },
        { code: 'CUST-2026-0005', name: 'M. Padma Jewellers', phone: '9876100005', city: 'Vijayawada', addr: 'Main Bazar Road', gender: 'FEMALE', photo: 'https://randomuser.me/api/portraits/women/45.jpg' },
      ];

      const flCustIds = [];
      for (const c of flCustomers) {
        const [cr] = await conn.query(
          `INSERT INTO interest_customers (customer_code, full_name, phone, city, address, gender, photo_url, kyc_status, status, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, 'VERIFIED', 'ACTIVE', ?)`,
          [c.code, c.name, c.phone, c.city, c.addr, c.gender, c.photo, adminId]
        );
        flCustIds.push(cr.insertId);
      }

      const [[schemeDaily]] = await conn.query('SELECT * FROM interest_schemes WHERE id = 1');
      const [[schemeMonthly]] = await conn.query('SELECT * FROM interest_schemes WHERE id = 2');

      const flLoans = [
        { custIdx: 0, scheme: schemeDaily, acc: 'LN-2026-0001', principal: 250000, inst: 3000, tenure: 100, statusType: 'PAID_TODAY' },
        { custIdx: 1, scheme: schemeDaily, acc: 'LN-2026-0002', principal: 50000, inst: 600, tenure: 100, statusType: 'DUE_TODAY' },
        { custIdx: 2, scheme: schemeMonthly || schemeDaily, acc: 'LN-2026-0003', principal: 100000, inst: 9500, tenure: 12, statusType: 'OVERDUE' },
        { custIdx: 3, scheme: schemeDaily, acc: 'LN-2026-0004', principal: 25000, inst: 300, tenure: 100, statusType: 'PAID_TODAY' },
        { custIdx: 4, scheme: schemeDaily, acc: 'LN-2026-0005', principal: 15000, inst: 180, tenure: 100, statusType: 'DUE_TODAY' },
      ];

      let flRecNo = 5001;
      for (const l of flLoans) {
        const custId = flCustIds[l.custIdx];
        const totalPay = l.inst * l.tenure;
        const totalInt = Math.max(0, totalPay - l.principal);
        const paidPrincipal = l.statusType === 'PAID_TODAY' ? Math.round(l.inst * 2 * 0.8) : Math.round(l.inst * 0.8);
        const paidInterest = l.statusType === 'PAID_TODAY' ? Math.round(l.inst * 2 * 0.2) : Math.round(l.inst * 0.2);

        const [lr] = await conn.query(
          `INSERT INTO interest_loans (loan_account_number, customer_id, scheme_id, principal_amount, calculation_method, interest_rate, rate_period, repayment_frequency, tenure_periods, installment_amount, total_interest_expected, total_payable, disbursement_date, first_due_date, maturity_date, total_principal_paid, total_interest_paid, principal_outstanding, interest_outstanding, assigned_agent_id, loan_status, approved_by, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'ACTIVE', ?, ?)`,
          [
            l.acc, custId, l.scheme.id, l.principal, l.scheme.calculation_method, l.scheme.interest_rate,
            l.scheme.rate_period, l.scheme.repayment_frequency, l.tenure, l.inst, totalInt, totalPay,
            d5, d4, '2027-04-30',
            paidPrincipal, paidInterest,
            Math.max(0, l.principal - paidPrincipal), Math.max(0, totalInt - paidInterest),
            finAgentId, adminId, adminId,
          ]
        );
        const loanId = lr.insertId;

        const dueDate = l.statusType === 'OVERDUE' ? d2 : today;
        const schedStatus = l.statusType === 'PAID_TODAY' ? 'PAID' : 'PENDING';
        const schedPaid = l.statusType === 'PAID_TODAY' ? l.inst : 0;

        const [sr] = await conn.query(
          `INSERT INTO interest_loan_schedules (loan_id, installment_number, due_date, principal_due, interest_due, penalty_due, total_due, principal_paid, interest_paid, penalty_paid, total_paid, status, paid_date)
           VALUES (?, 1, ?, ?, ?, 0, ?, ?, ?, 0, ?, ?, ?)`,
          [
            loanId, dueDate,
            Math.round(l.inst * 0.8), Math.round(l.inst * 0.2), l.inst,
            Math.round(schedPaid * 0.8), Math.round(schedPaid * 0.2), schedPaid,
            schedStatus, l.statusType === 'PAID_TODAY' ? today : null,
          ]
        );

        await conn.query(
          `INSERT INTO interest_agent_assignments (agent_id, customer_id, loan_id, assigned_by, assignment_date, route_name, status)
           VALUES (?, ?, ?, ?, ?, 'Main Market Route', 'ACTIVE')`,
          [finAgentId, custId, loanId, adminId, d5]
        );

        // Past collection (yesterday / 2 days ago) + Today collection for PAID_TODAY loans
        await conn.query(
          `INSERT INTO interest_collections (receipt_number, loan_id, customer_id, schedule_id, collected_by_user_id, amount_collected, payment_method, collection_date, principal_component, interest_component, status, is_verified_by_admin)
           VALUES (?, ?, ?, ?, ?, ?, 'CASH', ?, ?, ?, 'CONFIRMED', 1)`,
          [`FL-${flRecNo++}`, loanId, custId, sr.insertId, finAgentId, l.inst, d1, Math.round(l.inst * 0.8), Math.round(l.inst * 0.2)]
        );

        if (l.statusType === 'PAID_TODAY') {
          await conn.query(
            `INSERT INTO interest_collections (receipt_number, loan_id, customer_id, schedule_id, collected_by_user_id, amount_collected, payment_method, collection_date, principal_component, interest_component, status, is_verified_by_admin)
             VALUES (?, ?, ?, ?, ?, ?, 'UPI', ?, ?, ?, 'CONFIRMED', 1)`,
            [`FL-${flRecNo++}`, loanId, custId, sr.insertId, finAgentId, l.inst, today, Math.round(l.inst * 0.8), Math.round(l.inst * 0.2)]
          );
        }
      }

      // 1 Pending Day Cash Submission for FinLend
      await conn.query(
        `INSERT INTO interest_cash_submissions (agent_id, submission_date, total_collected, cash_collected, upi_collected, total_receipts, status, agent_notes)
         VALUES (?, ?, 13580.00, 13580.00, 0.00, 5, 'PENDING_APPROVAL', 'Yesterday route cash handover ready for verification')`,
        [finAgentId, d1]
      );

      await conn.query(
        `INSERT INTO notifications (user_id, target_role, title, message, type, link, business, is_read)
         VALUES
         (NULL, 'ADMIN', 'FinLend Day Handover Pending', 'Ramesh Varma submitted ₹13,580 cash closing for review.', 'COLLECTION', '/interest/day-closings', 'interest', 0)`,
        []
      );
    }

    await conn.commit();

    // Print exact live DB totals for verification
    const [[gCount]] = await conn.query('SELECT COUNT(*) as c, COALESCE(SUM(total_pool_amount),0) as poolSum FROM chit_groups');
    const [[mCount]] = await conn.query('SELECT COUNT(*) as c FROM members WHERE is_active = 1');
    const [[cCount]] = await conn.query("SELECT COUNT(*) as c, COALESCE(SUM(amount),0) as colSum FROM collections WHERE verification_status != 'CANCELLED'");
    const [[aCount]] = await conn.query('SELECT COUNT(*) as c, COALESCE(SUM(foreman_commission),0) as commSum, COALESCE(SUM(total_dividend),0) as divSum, COALESCE(SUM(double_chit_reserve),0) as carrySum FROM auctions');
    const [[pPaid]] = await conn.query("SELECT COUNT(*) as c, COALESCE(SUM(net_payable_amount),0) as sumPaid FROM auctions WHERE payout_status IN ('DISBURSED','PAID')");
    const [[pPend]] = await conn.query("SELECT COUNT(*) as c, COALESCE(SUM(net_payable_amount),0) as sumPend FROM auctions WHERE payout_status NOT IN ('DISBURSED','PAID')");
    const [[flStats]] = await conn.query("SELECT COUNT(*) as loans, COALESCE(SUM(principal_amount),0) as given, COALESCE(SUM(principal_outstanding),0) as outst, COALESCE(SUM(total_interest_paid),0) as intEarned FROM interest_loans WHERE loan_status='ACTIVE'");

    console.log('SEED_VERIFIED_SUMMARY:', JSON.stringify({
      chitfund: {
        groups: gCount.c,
        totalChitBalance: Number(gCount.poolSum),
        activeMembers: mCount.c,
        collectionsCount: cCount.c,
        totalCollected: Number(cCount.colSum),
        auctionsCount: aCount.c,
        totalCommission: Number(aCount.commSum),
        totalDividends: Number(aCount.divSum),
        totalCarryBalance: Number(aCount.carrySum),
        paidPayoutsCount: pPaid.c,
        paidPayoutsSum: Number(pPaid.sumPaid),
        pendingPayoutsCount: pPend.c,
        pendingPayoutsSum: Number(pPend.sumPend),
      },
      finlend: flStats,
    }, null, 2));
  } catch (err) {
    await conn.rollback();
    console.error('Seed failed:', err);
    process.exitCode = 1;
  } finally {
    conn.release();
    process.exit(0);
  }
}

runSeed();
