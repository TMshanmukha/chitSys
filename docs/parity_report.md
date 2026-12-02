# Parity, Bug-Fix & Release Verification Report

> Scope: Native Android Flutter application (`chitfund_mobile_app/`) synced to the React web frontend (`frontend/src/`) against the existing Node/Express + MySQL/TiDB backend (`backend/`). Backend and database schema were **not modified**.

---

## 1. Root-Cause Fixes Verified

| Bug / Area | Root Cause Identified | Resolution Applied | Status |
| :--- | :--- | :--- | :--- |
| **Quick Add Member (inside Create Scheme)** | `POST /admin/members` returns `{ success: true, memberId, memberCode }` at root JSON level, not `res.data['data']`; silent validation return and `catch (_) {}` prevented errors or dialog closing. | Fixed response parser (`memberMap` fallback from root keys), inline validation banner, `_saving` lock (`PopScope`), automatic close on success returning member map, and immediate selection in `SchemeWizardSheet`. | Verified (`widget_test.dart`) |
| **Create / Edit Chit Scheme** | Sent mismatched backend keys (`location`, `total_chit_value`, `duration_months`, `commission_percent`, `max_bid_discount_percent`, `collection_frequency`) and read mismatched summary keys. | Aligned 100% with `groupController.js` (`location_name`, `total_pool_amount`, `duration_periods`, `frequency`, `route_category`, `foreman_commission_percent`, `max_bid_percent`, `assigned_agent_id`, `member_ids`), fixed Daily/Monthly pool formula (`inst * limit`), added Quick Add Agent & Edit hydration, and fixed card/table response keys. | Verified (`widget_test.dart` & `flutter analyze`) |
| **Conduct Auction & Disburse** | Mismatched `/admin/auctions` keys (`auction_month`/`bid_amount`) and missing `payout_status: 'DISBURSED'` on `/admin/auctions/:id/payout`. | Aligned with `auctionController.js` (`period_number`, `winning_ticket_number`, `bid_discount`, `pool_source`, `custom_commission_percent`, nested `draw2`, and `payout_status: 'DISBURSED'`), added `PopScope` + inline errors + `isExpanded: true` dropdowns. | Fixed & statically analyzed |
| **Members & Users Modals** | `members_screen.dart` sent `kyc_doc_type`/`kyc_doc_number` instead of `kyc_type`/`kyc_number` and returned silently on invalid fields; `users_screen.dart` lacked loading lock & inline errors. | Fixed payload keys (`kyc_type`, `kyc_number`), added inline error banners, loading button lock, `PopScope(canPop: !submitting)`, `isDismissible: false`, and controller disposal. | Fixed & statically analyzed |
| **FinLend Loan Types** | `POST /interest/schemes` omitted required `scheme_code` (`interestController.js:130`). | Added optional/auto-generated uppercase `scheme_code` sent in payload, `PopScope`, `isDismissible: false`, inline error banner, and success toast (`ToastBanner`). | Fixed & statically analyzed |
| **FinLend Users / Day Closing / Agent Modals** | `StatefulBuilder` `.get()` fetches lacked a `fetchStarted` guard (re-firing on keyboard rebuilds), mixed dynamic/int IDs in sets, and swallowed errors in `catch (_) {}`. | Added explicit `bool fetchStarted` one-shot guards in `agent_dashboard_screen.dart` and `finlend_users_screen.dart`, normalized loan IDs to `int`, added `PopScope(canPop: !saving/!busy)`, and displayed visible error banners/toasts across `finlend_admin_day_submissions_screen.dart`, `finlend_users_screen.dart`, `holidays_screen.dart`, and `route_tracking_screen.dart`. | Fixed & statically analyzed |
| **Toast Visibility Inside Modals** | `ToastBanner.show` called `Overlay.of(context)`, rendering validation toasts behind active modal barrier sheets/dialogs. | Switched `ToastBanner.show` in `toast_overlay.dart` to `Overlay.maybeOf(context, rootOverlay: true)`. | Fixed & tested |
| **Dropdown Overflow Across Narrow Phones** | `DropdownButtonFormField` without `isExpanded: true` overflowed by `142px` on narrow 360px/400px modal layouts (`RenderFlex overflowed on the right`). | Added `isExpanded: true` across all `DropdownButtonFormField` widgets across 14 screen files (`chit_groups_screen.dart` + 13 additional screen files). | Fixed & verified zero RenderFlex errors |
| **Bundled Typography, Spacing, Corners & Text Scaling** | Relied on runtime `google_fonts` network download; lacked central spacing/radius tokens and button/chip/bottomSheet themes; `app.dart` capped font scale at `1.2`. | Bundled `assets/fonts/PlusJakartaSans-{Regular,Medium,SemiBold,Bold,ExtraBold}.ttf` in `pubspec.yaml`; defined `AppSpacing` (`4,8,12,16,20,24`), `AppRadius` (`8,12,16,20,24,999`), and `AppShadows` + full component themes in `app_theme.dart`; raised `app.dart` max `TextScaler` clamp to `1.3`. | Verified at 360px + 1.3x font scale |

---

## 2. Plain English & Short Heading Changes (`old -> new`)

### Language Simplification (Zero Telugu Terms)
- `Monthly Vaddi` -> **`Monthly Interest`** (`new_loan_modal.dart`, zero user-facing occurrences of `"vaddi"` / `"Vaddi"` remain).
- `Synchronous Collection State *` -> **`Collection Status *`** (`route_tracking_screen.dart`).
- `Agent Identity Dossier` -> **`Agent Profile`** (`agent_dashboard_screen.dart`).

### Short Single-Word & Clipped Heading Fixes
- **ChitFund Admin AppBar (`ChitFundAdminShell.titleMap`)**:
  - `Operations Overview` -> **`Overview`**
  - `Route & Agent Tracking` -> **`Tracking`**
  - `Chit Schemes & Routes` -> **`Schemes`**
  - `User Management (Agents)` / `Collection Agents` -> **`Agents`**
  - `Agent Leave & Coverage` -> **`Leaves`**
  - `Company Holidays` -> **`Holidays`**
  - `Agent Day Reviews & Cash Handover` -> **`Reviews`**
  - `Edit Requests` -> **`Edits`**
  - `Daily & Monthly Collections` -> **`Collections`**
  - `ChitBase Reports & Analytics` -> **`Reports`**
  - `Notification Center` -> **`Alerts`**
  - `Logs & Audit History` -> **`Logs`**
  - `System Settings` -> **`Settings`**
  - `Admin Profile` (on `/admin/commissions`, `/admin/earnings`) -> **`Commissions`**
  - `Admin Profile` (on `/admin/profile`) -> **`Profile`**
- **ChitFund Agent AppBar (`kAgentPageTitles`)**:
  - `Today's Tasks` -> **`Tasks`**
  - `Chit Routes` -> **`Routes`**
  - `Pending Dues` -> **`Pending`**
  - `Day Closing` -> **`Closing`**
  - `Leave Calendar` -> **`Leaves`**
  - `Collection History` -> **`History`**
  - `Notifications` -> **`Alerts`**
  - `My Profile` -> **`Profile`**
  - `Agent Portal` -> **`Portal`**
- **Screen / Section Headings**:
  - `Route & Agent Tracking` -> **`Tracking`** (`Day Closings & Approvals` -> **`Day Closings`**, `2D Visual Route Map` -> **`Route Map`**) in `route_tracking_screen.dart`
  - `Security & Activity Audit Logs` -> **`Logs`** in `audit_logs_screen.dart`
  - `Notification Center` -> **`Alerts`** in `notifications_screen.dart`
  - `Create New Chit Scheme` / `Edit Chit Scheme` -> **`New Scheme`** / **`Edit Scheme`** in `chit_groups_screen.dart`
  - `Create Loan Type` -> **`New Loan Type`** in `finlend_loan_types_screen.dart`
  - `Approve & Close Shift` / `Report Discrepancy / Return to Agent` -> **`Approve Shift`** / **`Report Issue / Return`** in `finlend_admin_day_submissions_screen.dart`

---

## 3. Website Page -> Flutter Screen Parity Overview

| Domain | Website Route / Component | Flutter Screen / Widget | Status |
| :--- | :--- | :--- | :--- |
| **Auth** | `/` (`BusinessSelectorPage.jsx`), `/login` (`LoginPage.jsx`) | `BusinessSelectorScreen`, `LoginScreen` | Strict isolated businesses, light/dark modes, zero credential autofill verified |
| **ChitFund Admin** | `/admin/dashboard`, `/admin/tracking`, `/admin/chit-groups`, `ChitHistoryModal`, `ChitCompletionModal`, `/admin/auctions`, `/admin/users`, `/admin/leaves`, `/admin/holidays`, `/admin/day-reviews`, `/admin/collection-edits`, `/admin/members`, `/admin/collections`, `/admin/commissions`, `/admin/reports`, `/admin/notifications`, `/admin/audit`, `/admin/settings` | `ChitFundAdminShell` + dedicated screens (`admin_dashboard_screen.dart`, `route_tracking_screen.dart`, `chit_groups_screen.dart`, `chit_history_modal.dart`, `chit_completion_modal.dart`, `auctions_screen.dart`, `users_screen.dart`, `leave_management_screen.dart`, `holidays_screen.dart`, `admin_day_submissions_screen.dart`, `collection_edit_requests_screen.dart`, `members_screen.dart`, `collections_screen.dart`, `admin_commissions_screen.dart`, `reports_screen.dart`, `notifications_screen.dart`, `audit_logs_screen.dart`, `settings_screen.dart`) | Full feature & endpoint parity |
| **ChitFund Agent** | `/agent/tasks`, `/agent/routes`, `/agent/pending-dues`, `/agent/day-closing`, `/agent/leaves`, `/agent/history`, `/agent/notifications`, `/agent/profile` | `ChitFundAgentShell` + `agent_dashboard_screen.dart` / `agent_day_closing_screen.dart` | Full feature & endpoint parity |
| **FinLend Pro** | `/interest/home`, `/interest/collect`, `/interest/customers`, `/interest/reports`, `/interest/more`, `/interest/more/loan-types`, `/interest/more/users`, `/interest/day-closing`, `/interest/day-closings`, `NewLoanModal`, `QuickCollectSheet`, `FinLendChangePasswordModal`, `/interest/agent/*` | `FinLendAdminShell` + `finlend_home_screen.dart`, `finlend_collect_screen.dart`, `finlend_customers_screen.dart`, `finlend_reports_screen.dart`, `finlend_more_screen.dart`, `finlend_loan_types_screen.dart`, `finlend_users_screen.dart`, `finlend_agent_day_closing_screen.dart`, `finlend_admin_day_submissions_screen.dart`, `new_loan_modal.dart`, `quick_collect_sheet.dart`, `change_password_modal.dart`, `interest_agent_portal_screen.dart` | Full feature & endpoint parity, strict workspace separation |
| **Charts & Interactive Maps** | Route mini-preview (`AdminDashboard`), 2D route node map (`RouteTrackingPage`), Member Charts (`ChitHistoryModal`), 7-day collection bar chart (`FinLendHomePage`) | `_MiniRouteMapPainter` (`Stop 1..5` labels), `_Full2DRouteCanvasPainter` (tappable `GestureDetector` nodes, grid background, `#stop` badges, halo selection), `ChitHistoryModal` (`Charts` tab stacked Paid/Pending bar + per-member `LinearProgressIndicator`), `FinLendHomeScreen` 7-day chart | Parity updated & statically verified |

---

## 4. Security & Release Build Verification

- **Network & Transport**: `android/app/src/main/AndroidManifest.xml` enforces `android:usesCleartextTraffic="false"` (HTTPS-only traffic).
- **Token Storage**: `SecureStorageService` stores `chit_token` using `FlutterSecureStorage` with `AndroidOptions(encryptedSharedPreferences: true)`.
- **Code Shrinking & Obfuscation**:
  - `android/app/build.gradle` configures release builds with `minifyEnabled true`, `shrinkResources true`, and `proguard-rules.pro` (keeping Flutter engine, `flutter_secure_storage`, Google Tink crypto, and notification plugins cleanly).
  - Built with `--release --obfuscate --split-debug-info=build/app/outputs/symbols --no-tree-shake-icons`.

### Exact Observed Check & Build Results

1. **Static Analysis (`flutter analyze`)**:
   - Observed: **`No issues found!`** (`0` errors, `0` warnings, `0` infos).
2. **Automated Widget & Unit Tests (`flutter test -r expanded`)**:
   - Observed: **`00:08 +13: All tests passed!`** (`13` passed, `0` failed, `0` skipped).
   - Scope verified in `chitfund_mobile_app/test/widget_test.dart`:
     - Core formatters (`FriendlyError`, `AppDateUtils`, `NotificationFormatter`)
     - `BusinessSelectorScreen` & `LoginScreen` (isolated modules, zero credential autofill, validation text)
     - `360px` narrow portrait width + `1.3x` `TextScaler.linear(1.3)` zero-overflow checks across `BusinessSelectorScreen`, `LoginScreen`, `ChitFundAdminShell` + `SettingsScreen`, `ChitFundAgentShell`, and `FinLendAdminShell` + `FinLendMoreScreen`
     - Mocked `DioClient.instance.httpClientAdapter` end-to-end tests on `SchemeWizardSheet` (Step 1 validation -> `Quick Add Member` POST `/admin/members` auto-close & auto-select -> 400 error keeps modal open with error shown -> 201 POST `/admin/groups` with exact schema keys & auto-close) and `NewLoanModal` (`Monthly Interest` present, zero `Vaddi` text, validation keeps modal open).
3. **Signed & Obfuscated Release APK (`ChitFundPro-Mobile.apk`)**:
   - Path: `c:\Users\TM SHANMUKHACHANDRRA\OneDrive\Documents\Desktop\chitSys\ChitFundPro-Mobile.apk`
   - Byte size: **`27,195,953` bytes (`25.9MB`)**
   - SHA-256: **`C6DFCDE5A1F5F393F361ED7496FAAEFB18AB4696A073AA933D93A95EA83F2E49`**
   - `aapt dump badging`: `package: name='com.chitsys.app' versionCode='1' versionName='1.0.0'`, `sdkVersion:'21'`, `targetSdkVersion:'35'`, `application-label:'ChitFund Pro'`.
   - `apksigner verify`: **`Verifies`** (`v1 scheme: true`, `v2 scheme: true`, Signer #1 DN `CN=ChitFund Pro, OU=Financial Systems, O=ChitFund, L=Hyderabad, ST=Telangana, C=IN`).

### Notes & Non-Mocked Device Scope
- Automated Flutter widget tests exercised mocked HTTP adapters (`DioClient.instance.httpClientAdapter`) and mocked platform channels for `flutter_secure_storage` / `shared_preferences`. Live on-device Android APK smoke installation against the hosted API (`https://chitfund-backend-vb2t.onrender.com/api`) should be checked by installing `ChitFundPro-Mobile.apk` on your Android phone.
