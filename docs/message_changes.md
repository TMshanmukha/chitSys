# Customer-Facing Message Changes (`/docs/message_changes.md`)

> Review list of all customer-facing WhatsApp messages, payment receipts, passbook statements, payment reminders, and loan notifications.
>
> **Goals**:
> - Remove internal / system / website-specific wording (`"Subscriber"`, `"Ticket #"`, `group_code`, `member_code`, `"Loan Acc"`, `"CHITFUND PRO"`, `"FINLEND PRO"`, `"System"`, `"Net Account Balance"`, `"Verified Receipts Issued"`, `"Physical Cash"`).
> - Use simple, warm, natural customer language with clear Customer Name, Amount (`₹`), Due/Payment Date, Scheme/Loan Name, and configurable Business Name (from Company Settings).
> - Centralize all templates in [`lib/core/constants/message_templates.dart`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/constants/message_templates.dart) with language config support (`en` default matching website; `te` Telugu translations included and ready to switch if enabled).

---

## 1. ChitFund Payment Receipt
- **Source**: `WhatsAppUtils.getReceiptText` (`lib/core/utils/whatsapp_utils.dart` + `AgentDashboard` + `CollectionsScreen`)

**Old Text**:
```text
*CHITFUND PRO - PAYMENT RECEIPT*
Receipt #: <receiptNo>
Date: <dateStr>
Subscriber: <memberName>
Chit Scheme: <groupName> (<groupCode>)
Amount Paid: ₹<amount>
Payment Mode: <method>
Collected By: <agent>

Thank you for your payment!
```

**New Text (English Default)**:
```text
*Payment Receipt — <businessName>*
Dear <customerName>,

We have received your chit payment. Here are your details:
• Amount Paid: ₹<amount>
• Chit Plan: <schemeName>
• Payment Date: <dateStr>
• Paid By: <paymentMode>
• Collected By: <staffName>
• Receipt Reference: <receiptNo>

Thank you for your timely payment!
```

**New Text (Telugu Option `te` if enabled)**:
```text
*చెల్లింపు రసీదు — <businessName>*
ప్రియమైన <customerName> గారికి,

మీ చిట్ చెల్లింపు అందింది:
• చెల్లించిన మొత్తం: ₹<amount>
• చిట్ పథకం: <schemeName>
• తేదీ: <dateStr>
• చెల్లింపు విధానం: <paymentMode>
• సేకరించిన వారు: <staffName>
• రసీదు నం: <receiptNo>

మీ సకాల చెల్లింపుకు ధన్యవాదాలు!
```

---

## 2. ChitFund Member Chart / Schedule Reminder
- **Source**: `WhatsAppUtils.getChartReminderText` (`lib/core/utils/whatsapp_utils.dart` + `ChitHistoryModal`)

**Old Text**:
```text
*CHITFUND PRO - INSTALLMENT PAYMENT REMINDER*
Chit Scheme: <groupName> (<groupCode>)
Subscriber: <memberName>
Ticket #: <ticket>
Installment Due: ₹<installment>
Total Paid: ₹<totalPaid> (<periodsPaid> / <totalPeriods> <periodLabel>)
Pending Amount: ₹<amountRemaining> (<periodsPending> <periodLabel> pending)

Please clear your pending chit installment at the earliest.
Thank you for banking with us!
```

**New Text**:
```text
*Payment Reminder — <businessName>*
Dear <customerName>,

This is a friendly reminder regarding your chit plan (<schemeName>):
• Installment Amount: ₹<installment>
• Total Paid So Far: ₹<totalPaid> (<periodsPaid> of <totalPeriods> <periodUnit>)
• Balance Remaining: ₹<amountRemaining> (<periodsPending> <periodUnit> left)

Kindly pay your upcoming installment at your convenience.
Thank you for choosing <businessName>!
```

---

## 3. ChitFund Member Passbook Summary
- **Source**: `WhatsAppUtils.getPassbookText` (`lib/core/utils/whatsapp_utils.dart` + `MembersScreen` + `ReportsScreen` + `ChitHistoryModal`)

**Old Text**:
```text
*CHITFUND PRO - SUBSCRIBER STATEMENT / PASSBOOK*
Subscriber: <memberName> (<memberCode>)
Phone: <phone>
Active Enrolled Schemes: <groupsCount>   (or Chit Scheme: <groupName> (<groupCode>))
Total Amount Contributed: ₹<totalPaid>
Dividends Earned: ₹<dividends>
Prize Money Lifted: ₹<prizeWon>
Net Account Balance: ₹<netPosition>
Verified Receipts Issued: <receiptsCount>

Official account passbook record issued by ChitFund Pro. For statement inquiries, please contact management.
```

**New Text**:
```text
*Account Summary — <businessName>*
Dear <customerName>,

Here is a summary of your chit account:
• Chit Plan: <schemeOrCountLine>
• Total Paid: ₹<totalPaid>
• Dividend Benefit: ₹<dividends>
• Prize Amount Received: ₹<prizeWon>
• Current Balance Summary: ₹<netPosition>
• Total Payments Recorded: <receiptsCount>

If you have any questions, please feel free to contact us.
Warm regards, <businessName>
```

---

## 4. ChitFund Installment Payment Due Reminder
- **Source**: `WhatsAppUtils.getPaymentReminderText` (`lib/core/utils/whatsapp_utils.dart` + `CollectionsScreen`)

**Old Text**:
```text
*CHITFUND PRO - INSTALLMENT PAYMENT DUE*
Subscriber: <memberName>
Ticket #: <ticketNumber>
Chit Scheme: <groupName> (<groupCode>)
Installment Due: ₹<amount>
Date: <dateStr>

Please pay your installment via Physical Cash or Digital UPI at the branch or to your designated field collector.
Thank you for your trust!
```

**New Text**:
```text
*Payment Reminder — <businessName>*
Dear <customerName>,

A gentle reminder that your installment for <schemeName> is due:
• Due Amount: ₹<amount>
• Due Date: <dateStr>

You can pay by Cash or UPI to our collection staff or at our office.
Thank you!
```

---

## 5. ChitFund Pending Due Reminder (Reports Screen)
- **Source**: `ReportsScreen._sendDefaulterReminder` (`reports_screen.dart:191-194`)

**Old Text**:
```text
Hello <memberName>, this is a gentle payment reminder from ChitFund Pro. Your <Daily/Monthly> Installment of ₹<dueAmount> for scheme <groupName> (<groupCode>, Ticket #<ticketNumber>) is currently pending. Please make the payment via Cash or UPI to keep your chit account active. Thank you!
```

**New Text**:
```text
Hello <customerName>, a friendly reminder from <businessName>: your <cycleText> of ₹<dueAmount> for <schemeName> is currently due. Kindly complete the payment by Cash or UPI at your earliest convenience. Thank you!
```

---

## 6. ChitFund Overdue Reminder (Agent Member Info Modal)
- **Source**: Web `AgentDashboard.jsx:5039` / ChitFund payment reminders

**Old Text**:
```text
*CHITFUND PRO - PAYMENT REMINDER*
Subscriber: <full_name>
Chit Scheme: <group_name> (<group_code>)
Installment Due: ₹<amount>

Please clear your pending chit installment today. Thank you!
```

**New Text**:
```text
*Payment Reminder — <businessName>*
Dear <customerName>,

Your installment of ₹<amount> for <schemeName> is due today. Please pay by Cash or UPI when convenient.
Thank you!
```

---

## 7. FinLend New Loan Approved Message
- **Source**: `NewLoanModal` (`lib/features/finlend/shared/new_loan_modal.dart:448-457`)

**Old Text**:
```text
*FINLEND PRO - NEW LOAN APPROVED*
--------------------------------
Dear <customerName>,
Your loan has been successfully disbursed.
Loan Account #: <acctNo>
Principal Amount: ₹<amount>
Installment: ₹<installment> (<payEvery>)
Start Date: <startDate>
--------------------------------
FinLend Pro Lending Services
```

**New Text**:
```text
*Loan Confirmation — <businessName>*
Dear <customerName>,

Your loan of ₹<amount> has been approved and given to you on <startDate>.
• Installment Amount: ₹<installment> (<repaymentFrequency>)
• Loan Reference: <acctNo>

Thank you for choosing <businessName>!
```

---

## 8. FinLend Loan Payment Receipt (Admin QuickCollect, FinLendCollect & Agent Portal)
- **Source**: `QuickCollectSheet` (`quick_collect_sheet.dart:193-202`), `FinLendCollectScreen` (`finlend_collect_screen.dart:412-417`), `InterestAgentPortalScreen` (`interest_agent_portal_screen.dart:358-366, 845-849`)

**Old Texts**:
```text
*FINLEND PRO PAYMENT RECEIPT*
--------------------------------
Receipt No: <receipt_number>
Customer: <custName>
Amount Received: ₹<amt>
Payment Mode: <paymentMode>
Date: <dateStr>
Remaining Balance: ₹<new_principal_outstanding>
--------------------------------
Thank you for your payment!
```
and
```text
*FinLend Pro Payment Receipt*
Receipt No: <receipt_number>
Customer: <customer_name>
Loan Acc: <loan_account_number>
Amount Received: ₹<amount_collected>
Mode: <payment_method>
Date: <collection_date>
Remaining Principal: ₹<remaining_principal>

Thank you for your payment!
```

**New Unified Customer-Friendly Text**:
```text
*Payment Receipt — <businessName>*
Dear <customerName>,

Thank you for your loan payment! Here are your details:
• Amount Paid: ₹<amount>
• Paid On: <dateStr>
• Payment Mode: <paymentMode>
• Remaining Loan Balance: ₹<remainingBalance>
• Receipt Reference: <receiptNo>

Thank you for paying on time!
```

---

## 9. FinLend Customer Account Summary (Passbook)
- **Source**: `FinLendPassbookScreen` (`finlend_passbook_screen.dart:266-273`)

**Old Text**:
```text
*FINLEND PRO - BORROWER PASSBOOK*
Customer: <full_name> (<customer_code>)
Phone: <phone>
Total Amount Taken: ₹<totalTaken>
Total Amount Paid: ₹<totalPaid>
Balance Left to Close: ₹<balanceToClose>
Active Loans: <activeLoansCount>

For repayments or balance settlement, contact your loan manager.
```

**New Text**:
```text
*Loan Account Summary — <businessName>*
Dear <customerName>,

Here is your current loan summary:
• Total Loan Taken: ₹<totalTaken>
• Total Paid So Far: ₹<totalPaid>
• Balance Remaining: ₹<balanceToClose>
• Active Loans: <activeLoansCount>

For any help with repayments, please reach out to us anytime.
Warm regards, <businessName>
```

---

## 10. Internal / Staff-Only Messages & Printed PDFs (Cleaned Terminology Too)
- **Reports WhatsApp Summary** (`reports_screen.dart:175-185`): Replaced `"*Verified by ChitFund Pro System*"` and `"Pending Defaulters"` with clear plain summary wording using `<businessName>`.
- **Shift Handover WhatsApp** (`interest_agent_portal_screen.dart:389-396`): Uses clean staff label with `<businessName>`.
- **Printed PDF Titles & Rows** (`DeviceActions.printKeyValueDocument` callers in `members_screen.dart`, `auctions_screen.dart`, `chit_history_modal.dart`, `reports_screen.dart`, `agent_dashboard_screen.dart`, `quick_collect_sheet.dart`, `new_loan_modal.dart`): Replaced `"Winning Subscriber"` -> `"Prize Winner"`, `"Net Position"` -> `"Current Balance"`, embedded `PlusJakartaSans` TTF font so **`₹`** renders crisply without missing glyphs, and added Save/Open PDF + Share PDF support.
