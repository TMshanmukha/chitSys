import { pool } from '../config/db.js';
import { z } from 'zod';
import { recordAuditLog } from '../services/authService.js';
import { broadcastSync } from '../services/realtimeService.js';
import { ensureAdvanceTables, calculateMemberDaysSchedule } from '../services/advanceEngine.js';
import { normalizeGender, sanitizePhotoUrl } from '../utils/profileUtils.js';

const memberSchema = z.object({
  member_code: z.string().optional(),
  full_name: z.string().min(2, 'Member name is required'),
  phone: z.string().min(10, 'Valid 10-digit phone number is required'),
  alternate_phone: z.string().optional().nullable(),
  address: z.string().optional().nullable(),
  kyc_type: z.string().optional().nullable(),
  kyc_number: z.string().optional().nullable(),
  photo_url: z.string().optional().nullable(),
  gender: z.string().optional().nullable(),
});

export async function listMembers(req, res, next) {
  try {
    const { search } = req.query;
    let query = `
      SELECT 
        m.id, m.member_code, m.full_name, m.phone, m.alternate_phone,
        m.address, m.kyc_type, m.kyc_number, m.photo_url, m.gender, m.is_active, m.created_at,
        COUNT(DISTINCT gm.id) as total_groups,
        COALESCE(SUM(c.amount), 0) as total_paid,
        COUNT(DISTINCT a.id) as auctions_won_count
      FROM members m
      LEFT JOIN group_memberships gm ON m.id = gm.member_id
      LEFT JOIN collections c ON m.id = c.member_id AND c.verification_status != 'CANCELLED'
      LEFT JOIN auctions a ON m.id = a.winning_member_id
    `;
    const params = [];

    if (search) {
      query += ' WHERE m.full_name LIKE ? OR m.phone LIKE ? OR m.member_code LIKE ?';
      const term = `%${search}%`;
      params.push(term, term, term);
    }

    query += ' GROUP BY m.id ORDER BY m.created_at DESC';

    const [rows] = await pool.query(query, params);

    res.status(200).json({
      success: true,
      data: rows,
    });
  } catch (error) {
    next(error);
  }
}

export async function createMember(req, res, next) {
  try {
    const validated = memberSchema.parse(req.body);

    // Auto-generate member code if not provided
    let memberCode = validated.member_code?.trim()?.toUpperCase();
    if (!memberCode) {
      const [[{ count }]] = await pool.execute('SELECT COUNT(*) as count FROM members');
      memberCode = `MEM-${String(count + 1).padStart(4, '0')}`;
    }

    // Check unique phone
    const [existing] = await pool.execute(
      'SELECT id FROM members WHERE phone = ? LIMIT 1',
      [validated.phone]
    );

    if (existing.length > 0) {
      return res.status(400).json({
        success: false,
        message: `Member with phone number '${validated.phone}' already exists.`,
      });
    }

    const cleanPhotoUrl = sanitizePhotoUrl(validated.photo_url) ?? null;
    const cleanGender = normalizeGender(validated.gender) ?? null;

    const [insertResult] = await pool.execute(
      `INSERT INTO members (member_code, full_name, phone, alternate_phone, address, kyc_type, kyc_number, photo_url, gender, created_by)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        memberCode,
        validated.full_name,
        validated.phone,
        validated.alternate_phone || null,
        validated.address || null,
        validated.kyc_type || 'Aadhaar',
        validated.kyc_number || null,
        cleanPhotoUrl,
        cleanGender,
        req.user.id,
      ]
    );

    await recordAuditLog({
      userId: req.user.id,
      action: 'REGISTER_MEMBER',
      resource: 'MEMBERS',
      details: { memberId: insertResult.insertId, code: memberCode, name: validated.full_name },
    });

    broadcastSync({
      business: 'chitfund',
      entity: 'members',
      action: 'CREATE',
      data: { memberId: insertResult.insertId, memberCode, full_name: validated.full_name },
    });

    res.status(201).json({
      success: true,
      message: 'Member registered successfully.',
      memberId: insertResult.insertId,
      memberCode,
      photo_url: cleanPhotoUrl,
      gender: cleanGender,
    });
  } catch (error) {
    if (error instanceof z.ZodError) {
      return res.status(400).json({
        success: false,
        message: error.errors[0]?.message || 'Invalid member data',
      });
    }
    if (error?.statusCode) {
      return res.status(error.statusCode).json({
        success: false,
        message: error.message,
      });
    }
    next(error);
  }
}

export async function enrollMemberInGroup(req, res, next) {
  try {
    const groupId = req.body.groupId || req.body.group_id;
    const memberId = req.body.memberId || req.body.member_id;
    const ticketNumber = req.body.ticketNumber || req.body.ticket_number;

    if (!groupId || !memberId) {
      return res.status(400).json({ success: false, message: 'Group ID and Member ID are required.' });
    }

    // If ticket number not provided, auto-assign next available ticket number
    let ticket = ticketNumber;
    if (!ticket) {
      const [[{ maxTicket }]] = await pool.execute(
        'SELECT COALESCE(MAX(ticket_number), 0) as maxTicket FROM group_memberships WHERE group_id = ?',
        [groupId]
      );
      ticket = maxTicket + 1;
    }

    const [insertResult] = await pool.execute(
      `INSERT INTO group_memberships (group_id, member_id, ticket_number, joined_date, status)
       VALUES (?, ?, ?, CURDATE(), 'ACTIVE')`,
      [groupId, memberId, ticket]
    );

    // Also auto-add as a stop in route_stops if route stops exist
    const [[{ stopCount }]] = await pool.execute(
      'SELECT COUNT(*) as stopCount FROM route_stops WHERE group_id = ?',
      [groupId]
    );
    if (stopCount < 20) {
      const progress = stopCount / 20;
      const coordX = Math.round(80 + progress * 640);
      const coordY = Math.round(180 + Math.sin(progress * Math.PI * 2) * 80);

      // Get member name
      const [[mem]] = await pool.execute('SELECT full_name, address FROM members WHERE id = ?', [memberId]);
      const [[grp]] = await pool.execute('SELECT installment_amount FROM chit_groups WHERE id = ?', [groupId]);

      await pool.execute(
        `INSERT INTO route_stops (group_id, member_id, stop_order, stop_name, landmark, expected_amount, coord_x, coord_y)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON DUPLICATE KEY UPDATE stop_name = VALUES(stop_name)`,
        [
          groupId,
          memberId,
          ticket,
          `${mem.full_name} (${mem.address || 'Member Residence'})`,
          `Stop #${ticket}`,
          grp.installment_amount,
          coordX,
          coordY,
        ]
      );
    }

    await recordAuditLog({
      userId: req.user.id,
      action: 'ENROLL_MEMBER_IN_GROUP',
      resource: 'GROUP_MEMBERSHIPS',
      details: { groupId, memberId, ticketNumber: ticket },
    });

    broadcastSync({
      business: 'chitfund',
      entity: 'members',
      action: 'ENROLL',
      data: { groupId, memberId, ticketNumber: ticket },
    });
    broadcastSync({
      business: 'chitfund',
      entity: 'groups',
      action: 'UPDATE',
      data: { groupId },
    });

    res.status(201).json({
      success: true,
      message: `Member enrolled with Ticket #${ticket}`,
      membershipId: insertResult.insertId,
    });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(400).json({
        success: false,
        message: 'This ticket slot is already occupied or the member is already enrolled with this ticket.',
      });
    }
    next(error);
  }
}

export async function getMemberPassbook(req, res, next) {
  try {
    const { id } = req.params;
    const { groupId } = req.query;

    // 1. Member profile
    const [memberRows] = await pool.execute(
      'SELECT * FROM members WHERE id = ? LIMIT 1',
      [id]
    );

    if (memberRows.length === 0) {
      return res.status(404).json({ success: false, message: 'Member not found.' });
    }

    const member = memberRows[0];

    // 2. Enrolled groups (filtered by groupId if specified)
    let groupsQuery = `
      SELECT gm.id as membership_id, gm.ticket_number, gm.joined_date, gm.status as membership_status,
             gm.is_prized, gm.prized_period,
             g.id as group_id, g.group_code, g.group_name, g.chit_type, g.frequency, g.route_category,
             g.location_name, g.installment_amount, g.total_pool_amount, g.duration_periods
      FROM group_memberships gm
      JOIN chit_groups g ON gm.group_id = g.id
      WHERE gm.member_id = ?
    `;
    const groupsParams = [id];
    if (groupId && groupId !== 'ALL') {
      groupsQuery += ' AND gm.group_id = ?';
      groupsParams.push(groupId);
    }
    groupsQuery += ' ORDER BY gm.joined_date DESC';
    const [enrolledGroups] = await pool.execute(groupsQuery, groupsParams);

    // 3. Collections Ledger (Payments Made - strictly isolated to groupId if requested)
    let colQuery = `
      SELECT c.id, c.receipt_number, c.amount, c.normal_amount, c.advance_amount, c.payment_method, c.payment_reference,
             c.collection_date, c.collection_time, c.verification_status, c.notes,
             g.group_name, g.group_code, g.chit_type,
             u.full_name as agent_name
      FROM collections c
      JOIN chit_groups g ON c.group_id = g.id
      JOIN users u ON c.agent_id = u.id
      WHERE c.member_id = ? AND c.verification_status != 'CANCELLED'
    `;
    const colParams = [id];
    if (groupId && groupId !== 'ALL') {
      colQuery += ' AND c.group_id = ?';
      colParams.push(groupId);
    }
    colQuery += ' ORDER BY c.collection_date DESC, c.collection_time DESC';
    const [collections] = await pool.execute(colQuery, colParams);

    // 4. Auctions Won / Prize Money Lifted (strictly isolated to groupId if requested)
    let aucQuery = `
      SELECT a.*, g.group_name, g.group_code, g.total_pool_amount
      FROM auctions a
      JOIN chit_groups g ON a.group_id = g.id
      WHERE a.winning_member_id = ?
    `;
    const aucParams = [id];
    if (groupId && groupId !== 'ALL') {
      aucQuery += ' AND a.group_id = ?';
      aucParams.push(groupId);
    }
    aucQuery += ' ORDER BY a.auction_date DESC';
    const [auctionsWon] = await pool.execute(aucQuery, aucParams);

    // 5. Member Individual Dividends Ledger (Saved per-member records - strictly isolated to groupId if requested)
    let divQuery = `
      SELECT md.id, md.auction_id, md.group_id, md.period_number, md.draw_number,
             md.dividend_amount, md.net_installment_due, md.credited_date, md.is_prized,
             md.status, md.notes,
             g.group_name, g.group_code, g.chit_type, g.frequency, g.installment_amount,
             a.bid_discount, a.foreman_commission
      FROM member_dividends md
      JOIN chit_groups g ON md.group_id = g.id
      JOIN auctions a ON md.auction_id = a.id
      WHERE md.member_id = ? AND g.chit_type = 'AUCTION_CHIT' AND md.dividend_amount > 0
    `;
    const divParams = [id];
    if (groupId && groupId !== 'ALL') {
      divQuery += ' AND md.group_id = ?';
      divParams.push(groupId);
    }
    divQuery += ' ORDER BY md.credited_date DESC, md.period_number DESC';
    const [dividendsLedger] = await pool.execute(divQuery, divParams);

    const totalDividendsEarned = dividendsLedger.reduce(
      (acc, d) => acc + parseFloat(d.dividend_amount || 0),
      0
    );

    // 5b. Advance Credits & Adjustments
    await ensureAdvanceTables();
    const [advCredits] = await pool.query(
      `SELECT * FROM member_advance_credits WHERE member_id = ? ORDER BY created_date DESC, id DESC`,
      [id]
    );
    const [advAdjustments] = await pool.query(
      `SELECT maa.*, g.group_name, g.group_code
       FROM member_advance_adjustments maa
       JOIN chit_groups g ON maa.group_id = g.id
       WHERE maa.member_id = ?
       ORDER BY maa.adjustment_date DESC, maa.id DESC`,
      [id]
    );
    const totalAdvanceBalance = advCredits.reduce((sum, c) => sum + parseFloat(c.balance_remaining || 0), 0);
    const totalAdvancePaid = advCredits.reduce((sum, c) => sum + parseFloat(c.advance_amount || 0), 0);
    const totalAdvanceAdjusted = advAdjustments.reduce((sum, a) => sum + parseFloat(a.amount_adjusted || 0), 0);

    // Enrich enrolledGroups with scheme pending balance, total payable, and days left
    const enrichedEnrolledGroups = await Promise.all(enrolledGroups.map(async (eg) => {
      const groupCols = collections.filter((c) => String(c.group_code) === String(eg.group_code));
      const groupPaid = groupCols.reduce((sum, c) => sum + parseFloat(c.amount || 0), 0);
      const isPrized = eg.is_prized === 1;
      const durationPeriods = parseInt(eg.duration_periods || 0, 10);
      const installmentAmt = parseFloat(eg.installment_amount || 0);
      const schemeValue = parseFloat(eg.total_pool_amount || 0);
      const totalPayableInGroup = (durationPeriods > 0 && installmentAmt > 0)
        ? parseFloat((installmentAmt * durationPeriods).toFixed(2))
        : schemeValue;
      const pendingBalance = Math.max(0, parseFloat((totalPayableInGroup - groupPaid).toFixed(2)));
      const accumulatedSavings = !isPrized ? groupPaid : 0;

      let sched = { daysCovered: 0, daysRemaining: eg.duration_periods || 50, advanceBalance: 0 };
      try {
        sched = await calculateMemberDaysSchedule(id, eg.group_id, {
          durationPeriods: eg.duration_periods || 50,
          installmentAmount: installmentAmt,
        }, pool);
      } catch (_) {}

      return {
        ...eg,
        total_paid_in_group: groupPaid,
        total_chit_value: schemeValue > 0 ? schemeValue : totalPayableInGroup,
        total_payable_in_group: totalPayableInGroup,
        is_prized: isPrized,
        pending_scheme_balance: pendingBalance,
        accumulated_savings: accumulatedSavings,
        days_covered: sched.daysCovered,
        days_remaining: sched.daysRemaining,
        advance_balance: sched.advanceBalance,
        next_payable_amount: sched.nextPayableAmount,
      };
    }));

    const totalPendingSchemeLiability = enrichedEnrolledGroups.reduce(
      (sum, eg) => sum + (eg.pending_scheme_balance || 0),
      0
    );

    // Totals
    const totalPaid = collections.reduce((acc, c) => acc + parseFloat(c.amount), 0);
    const totalPrizeMoneyWon = auctionsWon.reduce((acc, a) => acc + parseFloat(a.net_payable_amount), 0);
    const totalReceived = totalPrizeMoneyWon + totalDividendsEarned;
    const netPosition = totalReceived - totalPaid;

    res.status(200).json({
      success: true,
      data: {
        member,
        enrolledGroups: enrichedEnrolledGroups,
        totalPendingSchemeLiability,
        collections,
        advanceCredits: advCredits,
        advanceAdjustments: advAdjustments,
        auctionsWon,
        dividendsLedger,
        scopedGroupId: (groupId && groupId !== 'ALL') ? groupId : null,
        summary: {
          totalPaid,
          totalAdvancePaid,
          totalAdvanceBalance,
          totalAdvanceAdjusted,
          totalDividendsEarned,
          totalPrizeMoneyWon,
          totalReceived,
          totalReceiptsCount: collections.length,
          netPosition,
        },
      },
    });
  } catch (error) {
    next(error);
  }
}

export async function updateMember(req, res, next) {
  try {
    const { id } = req.params;
    const { full_name, phone, alternate_phone, address, kyc_type, kyc_number, photo_url, gender, is_active } = req.body;

    const [existing] = await pool.execute('SELECT * FROM members WHERE id = ? LIMIT 1', [id]);
    if (existing.length === 0) {
      return res.status(404).json({ success: false, message: 'Member not found.' });
    }

    const current = existing[0];

    const newPhone = phone ? String(phone).trim() : current.phone;
    if (newPhone !== current.phone) {
      const [duplicate] = await pool.execute(
        'SELECT id FROM members WHERE phone = ? AND id != ? LIMIT 1',
        [newPhone, id]
      );
      if (duplicate.length > 0) {
        return res.status(400).json({
          success: false,
          message: `Another member with phone number '${newPhone}' already exists.`,
        });
      }
    }

    const updatedName = full_name ? String(full_name).trim() : current.full_name;
    const updatedAltPhone = alternate_phone !== undefined ? (alternate_phone ? String(alternate_phone).trim() : null) : current.alternate_phone;
    const updatedAddress = address !== undefined ? (address ? String(address).trim() : null) : current.address;
    const updatedKycType = kyc_type || current.kyc_type || 'Aadhaar';
    const updatedKycNumber = kyc_number !== undefined ? (kyc_number ? String(kyc_number).trim() : null) : current.kyc_number;
    const parsedPhotoUrl = sanitizePhotoUrl(photo_url);
    const updatedPhotoUrl = parsedPhotoUrl !== undefined ? parsedPhotoUrl : (current.photo_url ?? null);
    const parsedGender = normalizeGender(gender);
    const updatedGender = parsedGender !== undefined ? parsedGender : (current.gender ?? null);
    const updatedActive = is_active !== undefined ? (is_active ? 1 : 0) : current.is_active;

    await pool.execute(
      `UPDATE members
       SET full_name = ?,
           phone = ?,
           alternate_phone = ?,
           address = ?,
           kyc_type = ?,
           kyc_number = ?,
           photo_url = ?,
           gender = ?,
           is_active = ?,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = ?`,
      [
        updatedName,
        newPhone,
        updatedAltPhone,
        updatedAddress,
        updatedKycType,
        updatedKycNumber,
        updatedPhotoUrl,
        updatedGender,
        updatedActive,
        id,
      ]
    );

    // If member name or address changed, update corresponding route_stops name
    if (updatedName !== current.full_name || updatedAddress !== current.address) {
      await pool.execute(
        `UPDATE route_stops
         SET stop_name = ?
         WHERE member_id = ?`,
        [`${updatedName} (${updatedAddress || 'Member Residence'})`, id]
      ).catch(() => {});
    }

    await recordAuditLog({
      userId: req.user.id,
      action: 'UPDATE_MEMBER',
      resource: 'MEMBERS',
      details: {
        memberId: id,
        changes: {
          fullName: updatedName,
          phone: newPhone,
          alternatePhone: updatedAltPhone,
          address: updatedAddress,
          kycType: updatedKycType,
          kycNumber: updatedKycNumber,
          isActive: updatedActive,
        },
      },
    });

    broadcastSync({
      business: 'chitfund',
      entity: 'members',
      action: 'UPDATE',
      data: {
        id: Number(id),
        full_name: updatedName,
        phone: newPhone,
        is_active: updatedActive,
      },
    });

    res.status(200).json({
      success: true,
      message: 'Member details updated successfully.',
      data: {
        id: Number(id),
        member_code: current.member_code,
        full_name: updatedName,
        phone: newPhone,
        alternate_phone: updatedAltPhone,
        address: updatedAddress,
        kyc_type: updatedKycType,
        kyc_number: updatedKycNumber,
        photo_url: updatedPhotoUrl,
        gender: updatedGender,
        is_active: updatedActive,
      },
    });
  } catch (error) {
    if (error?.statusCode) {
      return res.status(error.statusCode).json({
        success: false,
        message: error.message,
      });
    }
    next(error);
  }
}
