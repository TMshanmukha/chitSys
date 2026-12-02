# Interactive Button, Tab, Icon & Navigation Audit (`/docs/button_audit.md`)

> Exhaustive audit of every clickable button, link, icon action, tab chip, drawer entry, card tap, and modal control across all screens in `chitfund_mobile_app/lib/`, including defects identified and resolved.

---

## Summary of Defective Controls Fixed

| Screen / Widget | Defective Control | Root Issue Found | Fix Implemented |
|---|---|---|---|
| `CollectionsScreen` | `PENDING`, `COLLECTED`, `COVERED` filter chips | Selected chip updated state, but `_filterGroups()` only filtered `DAILY` / `MONTHLY` and ignored payment/cover status | Implemented full status filtering across group member lists (`PENDING`, `COLLECTED`, `COVERED`) |
| `CollectionsScreen` (via `ChitGroupsScreen`) | `"Collect"` button on Scheme card | Navigated to `/admin/collections?group_id=<id>`, but `CollectionsScreen` only handled prefill when BOTH `group_id` and `member_id` were present | Added group-only `prefillGroupId` handling so clicking "Collect" from a scheme preselects/focuses that group directly |
| `FinLendCollectScreen` | `"Collect"` action button | Missing role guard — visible to `VIEWER` accounts (unlike `FinLendHomeScreen`) | Hid `"Collect"` action button when current user role is `VIEWER` |
| `QuickCollectSheet` | Borrower loan search (`_searchLoans`) | Caught errors silently (`catch (_) {}`) leaving empty state indistinguishable from error | Added visible inline error banner and safe state cleanup |
| `ChitCompletionModal` | Error state UI | Only displayed message without retry recovery | Added `"Retry"` button calling `_loadPreview()` |
| `FinLendPassbookScreen` | Fetch error fallback screen | Only showed `"Go Back"` with no retry option | Added `"Retry"` button alongside `"Go Back"` |
| `NotificationBell` | Trash `"Clear all"` icon button | Wiped all notifications immediately with zero confirmation | Added `ConfirmModal` before executing `clearAll()` |
| `ExportCsvModal` | `"Export CSV"` / `onSubmitted` | Returned silently without feedback when filename was blank | Added validation error message when filename is empty |
| `FinLendUsersScreen` | `"Activate"` / `"Deactivate"` button | `DioClient.instance.patch` had no `try/catch` and could crash on error | Wrapped in `try/catch` with `FriendlyError` Toast feedback |
| `FinLendAdminDaySubmissionsScreen` | `"Unlock"` day closing button | Direct `POST` with no `ConfirmModal` and no `try/catch` | Added `ConfirmModal` prompt + `try/catch` + loading lock + Toast error |
| `FinLendAgentDayClosingScreen` | `"Submit Day Work"` button | No confirmation modal before submitting shift totals; silent failure when `success != true` | Added `ConfirmModal` confirmation + error banner/toast when backend rejects |
| Multiple Modals / Sheets (`ChitHistoryModal`, `MembersScreen`, `ReportsScreen`, `AuctionsScreen`, `AgentDashboardScreen`, `NewLoanModal`, `QuickCollectSheet`) | Print / PDF buttons (`DeviceActions.printKeyValueDocument`) | Called print utility without `context` or error guard | Passed `context` into `printKeyValueDocument` with `try/catch` + friendly Snackbar error + embedded `₹` / Telugu PDF fonts + `open_filex` save/share fallback |
| `App` (`app.dart`) | Android Hardware / System Back | Post-login backstack retained `'/'`; cross-business switch did not sync active business on back; welcome celebration didn't close on Back | Cleaned `'/'` on login, synced active business when popping across modules, dismissed `WelcomeCelebrationModal` cleanly on Back, retained double-back exit confirmation |

---

## Screen-by-Screen Control Matrix

### 1. Auth & Shared Navigation Shells

- **Business Selector (`business_selector_screen.dart`)**: Theme toggle (`toggleTheme()`), ChitFund Pro card (`onSelectBusiness('chitfund')`), FinLend Pro card (`onSelectBusiness('interest')`).
- **Login (`login_screen.dart`)**: Back `"All Businesses"`, Theme toggle, Business switcher (`chitfund` / `interest`), Portal toggle (`Admin Portal` / `Agent Portal`), Password visibility eye toggle, Keyboard `done` + `"Sign In"` button (`_handleSubmit`), automatic session-expiry/401 notice banner.
- **Not Found (`not_found_screen.dart`)**: `"Go Back"`, `"Return to Dashboard"` / `"Back to Login"`.
- **ChitFund Admin Shell (`chitfund_admin_shell.dart`)**: Drawer close + 16 nav items + `"FinLend Pro"` switcher + Logout (`_confirmLogout`); Top bar menu, FinLend pill, `NotificationBell`, theme toggle, avatar logout; Bottom nav (`Overview`, `Collections`, `Chits`, `Menu`).
- **ChitFund Agent Shell (`chitfund_agent_shell.dart`)**: Drawer close + 8 nav items + `"Switch to FinLend Pro"` + Theme + Logout; Top bar menu, `NotificationBell`, Theme, Logout; Bottom nav (`Tasks`, `History`, `Routes`, `Menu`).
- **FinLend Admin Shell (`finlend_admin_shell.dart`)**: Drawer close + nav items + `"Switch to ChitFund"` + Theme + Logout; Top bar menu, `NotificationBell`, Theme, Logout; Bottom nav (`Home`, `Collect`, `Customers`, `Reports`, `More`).
- **Shared Widgets (`shared/widgets/`)**:
  - `NotificationBell`: Open sheet -> `"Mark read"`, Trash `"Clear all"` (now confirmation-guarded), `All`/`Unread` filter chips, item deep-link tap, `"Open Notification Center"`, `"Done"`.
  - `ConfirmModal`: Close, Cancel, Confirm.
  - `ExportCsvModal`: Close, Filename input `onSubmitted` / `"Export CSV"` (validated), Cancel.
  - `CustomerAvatar`: Tap-to-zoom lightbox (`InteractiveViewer` + Close).
  - `PaginationBar`: Per-page dropdown, `"Prev"`, `"Next"`.
  - `ShowMoreText`: Expand/collapse toggle.
  - `ToastOverlay`: Close dismiss icon.
  - `WelcomeCelebrationModal`: Close, `"Enter System Dashboard"`, Android Back dismiss.

---

### 2. ChitFund Pro — Admin Screens

- **Admin Dashboard (`admin_dashboard_screen.dart`)**: Offline retry banner, `"Refresh"`, `"Live Tracking"`, `"Auctions"`, `"New Scheme"`, KPI link cards (`ROUTE AGENTS`, `REGISTERED MEMBERS`), `"Open 2D Visual Map"`, 6 portal shortcut chips, 2 `PaginationBar`s.
- **Chit Groups (`chit_groups_screen.dart`)**: View toggle (grid/table), `"New"` wizard, status/scheme `ChoiceChip`s, group card tap -> `ChitHistoryModal`, `"Collect"` (now focuses selected group cleanly), `"Edit"`, `"Complete"` -> `ChitCompletionModal`, `"Deactivate"`/`"Activate"`, `"Ledger →"`, `PaginationBar`; Wizard modal: Frequency chips, Code regen, Agent dropdown, `"+ Agent"` quick dialog, Date picker, `"Quick Add"` member dialog, `"Auto-Select"`, `"Clear All"`, member checkboxes, `"Back"`/`"Next"`/`"Create Scheme"`.
- **Chit History Modal (`chit_history_modal.dart`)**: `"Complete Chit"`, Print ledger (`context`-guarded), Close, 6 tab chips, Retry, Export CSV, Member Charts `"WhatsApp"`/`"Call"`/`"Passbook"`, Filter/Sort dropdowns, `"Chit Passbook"`; Inner Passbook modal: `"WhatsApp"`, Print, Close.
- **Chit Completion Modal (`chit_completion_modal.dart`)**: Close, Error `"Retry"` (added), `"Cancel / Return"`, `"Confirm & Mark Chit as Completed"`.
- **Collections (`collections_screen.dart`)**: Last-receipt `"Share Receipt on WhatsApp"`, `"Collect"` modal, sub-tab chips, status/route filter chips (`ALL`, `PENDING`, `COLLECTED`, `DAILY`, `MONTHLY`, `COVERED` — all operational), group expand tile, member WhatsApp icon, `+/Paid` collect button, ledger WhatsApp icon, `PaginationBar`s; Collect modal: Group/Member dropdowns, `"Send WhatsApp Reminder"`, Date picker, Method dropdown, `"Record Payment"`.
- **Members (`members_screen.dart`)**: `"Register"`, Card/Tile -> `"Edit"`, `"Enroll"`, `"Passbook"`, `PaginationBar`; Register/Edit modal: Camera/Gallery photo + gender selection + `CustomerAvatar` preview, KYC dropdown, Status dropdown, Save; Passbook sheet: `"WhatsApp"`, `"Print"`, Close.
- **Auctions (`auctions_screen.dart`)**: `"Conduct"`, Scheme dropdown, Subscriber filter chips, `"Voucher"` print, `"Disburse"` modal, `PaginationBar`s; Conduct modal: Scheme, Date picker, Winner, Reserve checkbox, Draw #2 switch & winner, `"Conduct Auction"`; Disburse modal: Payment method, Cancel, `"Confirm Payout"`.
- **Commissions (`admin_commissions_screen.dart`)**: Refresh, Frequency filter chips, From/To date pickers, Scheme/Agent/Method dropdowns, `"Clear"`, Pending chit expand, 3 tab buttons, `"CSV"` exports, 3 `PaginationBar`s.
- **Reports (`reports_screen.dart`)**: Refresh, `"WhatsApp Summary"`, `"Export CSV"`, `"Print Report"`, Scheme/Period dropdowns, 4 tab chips, Member Freq/Status/Sort dropdowns, `PaginationBar`, Defaulter `"Mark Repaid"` / `"Add Admin Cover"` / `"WhatsApp"`, Auction `"Voucher"`, `"Chit Statement"`, Passbook sheet (`"WhatsApp Passbook"`, `"Close"`).
- **Route Tracking (`route_tracking_screen.dart`)**: 3 main tab chips, Mode chips, Agent select + Call button, 4 sub-tabs, `"2D Map →"`, Day Closing status chips, `"Verify"` modal, Route category/route filters, Interactive 2D route node tap, `"Update"`, Stop tile, `"Form"`, `PaginationBar`.
- **Day Reviews (`admin_day_submissions_screen.dart`)**: Refresh, `"Reset Filters"`, Status chips, Agent/Group dropdowns, Date picker + Clear date, `"Send Reminder"`, Submission card expand, `"Unlock Day Shift"`, `"Flag Discrepancy"`, `"Approve & Close"`.
- **Collection Edits (`collection_edit_requests_screen.dart`)**: Refresh, 4 KPI filter tiles, 5 status chips, `PaginationBar`, `"Reject"`, `"Approve"`, Review modal `"Confirm"`.
- **Users (`users_screen.dart`)**: `"Add Staff"`, Role chips, Status toggle pill, `"Edit"`, `PaginationBar`; Add/Edit modal: Role dropdown, Save.
- **Leaves (`leave_management_screen.dart`)**: Filter agent dropdown, Prev/Next month, From/To date pickers, `"Submit Leave Request"`, Covering staff dropdown, `"Reject"`, `"Approve & Assign"`, `"Record Collection →"`, `PaginationBar`.
- **Holidays (`holidays_screen.dart`)**: `"Declare Holiday"`, Prev/Next month, Calendar day tap, Delete trash / `"Confirm"` / Cancel; Modal: Start/End pickers, Type dropdown, `"Declare Holiday"`.
- **Notifications (`notifications_screen.dart`)**: `"Refresh"`, `"Mark All as Read"`, `"Clear Feed"` (`ConfirmModal`), Search clear, 6 filter chips, Row toggle read/delete, Deep-link action.
- **Audit Logs (`audit_logs_screen.dart`)**: Refresh, 3 category tab chips, Log card -> Details modal (`ShowMoreText` + Close), `PaginationBar`.
- **Settings (`settings_screen.dart`)**: Customer message language selector (`English` / `Telugu`), Optional App Lock switch (default OFF), Company config form, `"Save System Settings"`.

---

### 3. ChitFund Pro — Agent Screens

- **Agent Dashboard (`agent_dashboard_screen.dart`)**:
  - Banner: Refresh, `"Record Collection"`, `"Day Closing"`.
  - 5 navigation tab chips (`Tasks`, `Routes`, `Pending Dues`, `History`, `Profile`).
  - Tasks tab: Status chips, Freq/Schedule dropdowns, Group expand, `"Submit Shift"`, `PaginationBar`, Member `"Collect"`, `"Add Note"`, `"Receipt"`, `"Apply Edit"`, `"Request Edit"`.
  - Routes tab: Category chips, Route expand, `PaginationBar`.
  - Pending Dues tab: Freq/Sort dropdowns, Group expand, `PaginationBar`.
  - History tab: Receipt tap, `PaginationBar`.
  - Profile tab: `"Help Desk"` call, `"Print Day Sheet"`, Status chips, Chit tap, `"Submit End-of-Day Handover"`.
  - Embedded Modals: Collect, Receipt (`WhatsApp`, `Print`, `Close`), Note, Member Info (`Call`, `WhatsApp`), Request Edit, Apply Edit, Pending Group, Pending Member, Day Submit.
- **Agent Day Closing (`agent_day_closing_screen.dart`)**: Date picker, Refresh, `"Submit All"`, Chit card expand, `"Submit Day Work & Handover Cash"`.

---

### 4. FinLend Pro — Modals & Screens

- **FinLend Home (`finlend_home_screen.dart`)**: Refresh, Offline retry banner, `"New Loan"`, `"Collect Money"`, `"Day Closings Queue"`, `"Staff & Permissions"`, 3 tab pills (`Pending`, `Paid`, `Overdue`), Customer `CustomerAvatar` / name -> Passbook, `"Collect"` (hidden for `VIEWER`).
- **FinLend Collect (`finlend_collect_screen.dart`)**: Refresh, `Collect Money` / `Today's Receipts` tabs, Status chips, Borrower tap -> Passbook, `"Collect"` (now hidden for `VIEWER`), Receipt `"WhatsApp"`.
- **FinLend Customers (`finlend_customers_screen.dart`)**: Refresh, `"Add Customer"`, Status chips, Card tap -> Passbook, `"Edit"`, `"Passbook"`; Add/Edit modal: Status dropdown, Gender selector, Camera / Gallery compressed photo upload, Clear Photo, `CustomerAvatar` preview, KYC toggle, Save.
- **FinLend Passbook (`finlend_passbook_screen.dart`)**: Error fallback `"Retry"` + `"Go Back"`, `"Customers"` back, Call icon, `"WhatsApp"`, `"Edit"`, `"Collect Money"`, `"New Loan"`, 3 tabs (`Charts`, `Statement`, `Loans`), Loan expand, `"Show All/Less"`, `CustomerAvatar` zoom lightbox; Edit modal with Camera/Gallery/Clear Photo & Save.
- **FinLend Reports (`finlend_reports_screen.dart`)**: Refresh, `"Export CSV"`, Date range chips.
- **FinLend More (`finlend_more_screen.dart`)**: Loan Types, Users & Permissions, Day Closings & Handovers, Submit Daily Work, Customer Message Language toggle (`EN`/`TE`), Optional App Lock toggle, Change Password, Switch to ChitFund Pro, Appearance (Light/Dark toggle), Logout.
- **FinLend Loan Types (`finlend_loan_types_screen.dart`)**: Back, Refresh, `"New Type"`; Create modal: Frequency/Method dropdowns, `"Create"`.
- **FinLend Users (`finlend_users_screen.dart`)**: Back, Refresh, `"Add Staff"`, Role chips, `"Edit"`, `"Manage"`; Detail modal: `"Manage Assignments"`, Permissions switches, `"Reset Password"`, `"Activate"`/`"Deactivate"` (now `try/catch` guarded).
- **FinLend Admin Day Submissions (`finlend_admin_day_submissions_screen.dart`)**: Back, Refresh, Status chips, Agent dropdown, `"Receipts"`, `"Flag"`, `"Approve"`, `"Unlock"` (now `ConfirmModal` + `try/catch` guarded).
- **FinLend Agent Day Closing (`finlend_agent_day_closing_screen.dart`)**: Back, Date picker, `"Submit Day Work"` (now `ConfirmModal` + error feedback guarded).
- **New Loan Modal (`new_loan_modal.dart`)**: Close, Borrower dropdown, Quick-Add Customer (with Camera/Gallery/Clear Photo + Gender + `CustomerAvatar` preview + Save Customer), Daily/Monthly toggle, Start/End date pickers, Agent dropdown, `"More Options"`, `"Disburse Loan Now"`; Success view: `"Send WhatsApp Notification"`, `"Print Voucher"`, `"Done"`.
- **Quick Collect Sheet (`quick_collect_sheet.dart`)**: Close, Loan search (400ms debounced + error banner), Loan tile select, `"Change"`, Quick-amount chips, Payment mode cards, `"Confirm & Record Collection"`; Receipt view: `"WhatsApp"`, `"Print"`, `"Done"`.
- **FinLend Agent Portal (`interest_agent_portal_screen.dart`)**: Header (`NotificationBell`, Switch to ChitFund, Theme, Refresh, Logout), Route filter chips, Call icon, `"Collect"`/`"Advance"`, Receipts `"WhatsApp"`, Handover `"Submit Day Work"` & `"Share WhatsApp Statement"`, 3-tab bottom bar, 3-Tap Collect & Receipt modals.
