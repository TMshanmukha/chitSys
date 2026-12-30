import { formatDate } from './dateUtils';

export function buildWhatsAppUrl(phone, text) {
  const cleanPhone = String(phone || '').replace(/[^0-9]/g, '');
  if (cleanPhone.length < 10) return '';
  const phoneWithCountry = cleanPhone.length === 10 ? `91${cleanPhone}` : cleanPhone;
  return `https://wa.me/${phoneWithCountry}?text=${encodeURIComponent(text || '')}`;
}

export function buildCollectionReceiptWhatsAppText({
  memberName,
  groupName,
  amount,
  date,
  agentName,
  paymentMethod,
}) {
  const amt = Number(amount || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  const dateLabel = date ? formatDate(date) : 'Today';
  return `Dear ${memberName || 'Member'},

PAYMENT RECEIPT
Chit Group: ${groupName || 'Your chit'}
Amount Received: ₹${amt}
Payment Mode: ${paymentMethod || 'Cash'}
Payment Date: ${dateLabel}
Collected By: ${agentName || 'Admin'}

Thank you.
Chit Manager`;
}

export function buildChitEnrolmentWhatsAppText({
  memberName,
  groupName,
  totalValue,
  installmentAmount,
  frequency,
}) {
  const val = Number(totalValue || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  const inst = Number(installmentAmount || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  return `Dear ${memberName || 'Member'},

CHIT ENROLMENT CONFIRMATION
Chit Group: ${groupName || 'Chit Group'}
Total Chit Value: ₹${val}
Instalment Amount: ₹${inst}
Payment Frequency: ${frequency || 'Regular'}

Thank you.
Chit Manager`;
}

export function buildAuctionResultWhatsAppText({
  memberName,
  groupName,
  periodNumber,
  auctionDate,
  winner1Name,
  bid1Amount,
  prize1Amount,
  winner2Name,
  bid2Amount,
  prize2Amount,
}) {
  const fmt = (v) => Number(v || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  const dateLabel = auctionDate ? formatDate(auctionDate) : '';
  const pole2Section = winner2Name
    ? `\n\nPOLE 2\nWinner: ${winner2Name}\nWinning Amount: ₹${fmt(bid2Amount)}\nPrize Amount: ₹${fmt(prize2Amount)}`
    : '';
  return `Dear ${memberName || 'Member'},

AUCTION RESULT NOTICE
Chit Group: ${groupName || 'Your chit'}
Auction: Period ${periodNumber || 1}
Date: ${dateLabel}

POLE 1
Winner: ${winner1Name || '-'}
Winning Amount: ₹${fmt(bid1Amount)}
Prize Amount: ₹${fmt(prize1Amount)}${pole2Section}

Thank you.
Chit Manager`;
}

/**
 * Clean phone number and open WhatsApp web/app link
 */
export function sendWhatsAppMessage(phone, text) {
  const cleanPhone = (phone || '').replace(/[^0-9]/g, '');
  if (!cleanPhone) {
    if (typeof window !== 'undefined') {
      window.dispatchEvent(
        new CustomEvent('chitsys:toast', {
          detail: {
            title: 'Missing Phone Number',
            message: 'No valid phone number available for this subscriber.',
            type: 'error',
          },
        })
      );
    }
    return false;
  }
  const phoneWithCountry = cleanPhone.length === 10 ? `91${cleanPhone}` : cleanPhone;
  const url = `https://wa.me/${phoneWithCountry}?text=${encodeURIComponent(text)}`;
  window.open(url, '_blank');
  return true;
}

/**
 * 1. Collection Receipt Message for WhatsApp (Admin & Agent)
 */
export function getReceiptWhatsAppText(receipt) {
  const memberName = receipt.memberName || receipt.member_name || 'Member';
  const groupName = receipt.groupName || receipt.group_name || 'Chit Group';
  const amount = Number(receipt.amount || 0).toLocaleString('en-IN', { maximumFractionDigits: 2 });
  const method = receipt.paymentMethod || receipt.payment_method || 'Cash';
  const agent = receipt.agentName || receipt.agent_name || 'Admin';
  const dateStr = receipt.date || receipt.collection_date ? formatDate(receipt.date || receipt.collection_date) : 'Today';

  return `Dear ${memberName},

PAYMENT RECEIPT
Chit Group: ${groupName}
Amount Received: ₹${amount}
Payment Mode: ${method}
Payment Date: ${dateStr}
Collected By: ${agent}

Thank you.
Chit Manager`;
}

/**
 * 2. Member Chart Installment Reminder Message for WhatsApp
 */
export function getChartReminderWhatsAppText(member, group, totalPeriods, periodLabel = 'Periods') {
  const groupName = group?.group_name || 'Chit Scheme';
  const groupCode = group?.group_code || '';
  const memberName = member.full_name || 'Subscriber';
  const ticket = member.ticket_number || 'N/A';
  const installment = Number(group?.installment_amount || 0).toLocaleString('en-IN');
  const totalPaid = Number(member.totalPaid || 0).toLocaleString('en-IN');
  const amountRemaining = Number(member.amountRemaining || 0).toLocaleString('en-IN');
  const periodsPaid = member.daysPaid ?? 0;
  const periodsPending = member.daysLeft ?? 0;

  return `*CHITFUND PRO - INSTALLMENT PAYMENT REMINDER*
Chit Scheme: ${groupName} ${groupCode ? `(${groupCode})` : ''}
Subscriber: ${memberName}
Ticket #: ${ticket}
Installment Due: ₹${installment}
Total Paid: ₹${totalPaid} (${periodsPaid} / ${totalPeriods} ${periodLabel})
Pending Amount: ₹${amountRemaining} (${periodsPending} ${periodLabel} pending)

Please clear your pending chit installment at the earliest.
Thank you for banking with us!`;
}

/**
 * 3. Member Passbook & Statement Message for WhatsApp
 */
export function getPassbookWhatsAppText(member, passbookData, specificGroup = null) {
  const memberName = member?.full_name || 'Subscriber';
  const memberCode = member?.member_code || '';
  const phone = member?.phone || '';
  const summary = passbookData?.summary || {};
  const totalPaid = Number(summary.totalPaid || 0).toLocaleString('en-IN');
  const dividends = Number(summary.totalDividendsEarned || 0).toLocaleString('en-IN');
  const prizeWon = Number(summary.totalPrizeMoneyWon || 0).toLocaleString('en-IN');
  const netPosition = Number(summary.netPosition || 0).toLocaleString('en-IN');
  const groupsCount = passbookData?.enrolledGroups?.length || (specificGroup ? 1 : 0);
  const receiptsCount = passbookData?.collections?.length || 0;

  const groupInfo = specificGroup
    ? `Chit Scheme: ${specificGroup.group_name} (${specificGroup.group_code || ''})\n`
    : `Active Enrolled Schemes: ${groupsCount}\n`;

  return `*CHITFUND PRO - SUBSCRIBER STATEMENT / PASSBOOK*
Subscriber: ${memberName} ${memberCode ? `(${memberCode})` : ''}
Phone: ${phone}
${groupInfo}Total Amount Contributed: ₹${totalPaid}
Dividends Earned: ₹${dividends}
Prize Money Lifted: ₹${prizeWon}
Net Account Balance: ₹${netPosition}
Verified Receipts Issued: ${receiptsCount}

Official account passbook record issued by ChitFund Pro. For statement inquiries, please contact management.`;
}

/**
 * 4. Payment Reminder / Bill Notification for WhatsApp while collecting
 */
export function getPaymentReminderWhatsAppText({ memberName, groupName, groupCode, ticketNumber, amount, date }) {
  const dateStr = date ? formatDate(date) : 'Today';
  return `*CHITFUND PRO - INSTALLMENT PAYMENT DUE*
Subscriber: ${memberName || 'Valued Member'}
Ticket #: ${ticketNumber || 'N/A'}
Chit Scheme: ${groupName || 'Chit Scheme'} ${groupCode ? `(${groupCode})` : ''}
Installment Due: ₹${Number(amount || 0).toLocaleString('en-IN')}
Date: ${dateStr}

Please pay your installment via Physical Cash or Digital UPI at the branch or to your designated field collector.
Thank you for your trust!`;
}


