# Fix & Parity Plan — ChitFund Pro & FinLend Pro Flutter App

> Generated after auditing every screen, modal, API call, chart, theme token, and heading across `chitfund_mobile_app/lib/` against `frontend/src/` and `backend/src/controllers/`.
> Backend and database remain untouched.

---

## PART 1 — Root Causes & Concrete Fixes

### Bug 1: Forms That Do Nothing on Submit & Never Auto-Close
| Location | Root Cause Found | Fix |
| :--- | :--- | :--- |
| **Create Scheme -> Quick Add Member** (`chit_groups_screen.dart`) | 1) `POST /admin/members` returns `{ success: true, memberId, memberCode }` at root JSON level, **not** `res.data['data']`; checking `res.data['data'] is Map` was always false so `Navigator.pop()` never executed.<br>2) `if (nameC.text.isEmpty || phoneC.text.length < 10) return;` failed silently with zero message.<br>3) `catch (_) {}` swallowed all server/network errors.<br>4) No loading spinner / double-tap lock (`_submitting`). | Add explicit inline error banner, disable submit with `"Creating..."` spinner (`_submitting`), parse `{ memberId, memberCode }` cleanly matching `ChitGroupsPage.jsx`, close dialog with created member object, refresh `/admin/members`, and auto-select the newly added member. |
| **Create / Edit Chit Scheme** (`chit_groups_screen.dart`) | 1) Payload sent mismatched keys: `'location'`, `'total_chit_value'`, `'duration_months'`, `'commission_percent'`, `'max_bid_discount_percent'`, `'collection_frequency'` instead of `groupController.js` keys: `location_name`, `total_pool_amount`, `duration_periods`, `frequency`, `route_category`, `foreman_commission_percent`, `max_bid_percent`, `assigned_agent_id`, `member_ids`.<br>2) Pool calculation multiplied by duration (`inst * limit * dur` on Monthly) instead of website formula `inst * limit` (`Daily=50`, `Monthly=20`).<br>3) Card fields read non-existent keys (`total_chit_value`, `location`, `enrolled_count`, `total_pending_due`, `chit_pool_reserve`).<br>4) Missing Step 1 `Assigned Agent` picker & `Quick Add Agent` modal (`POST /admin/agents`). | Align 100% of request keys, response keys, formulas, Step 1 validation, Quick Add Agent modal, and Edit mode hydration (`GET /admin/groups/:id`) with `ChitGroupsPage.jsx` + `groupController.js`. |
| **FinLend Create Loan Type** (`finlend_loan_types_screen.dart`) | Backend `POST /interest/schemes` (`interestController.js:130`) requires `scheme_code`, which the Flutter sheet omitted, causing 400 rejection without clear code input. | Add `Scheme Code *` field (auto-generated uppercase prefix from `scheme_name`, editable) and pass `'scheme_code'` in payload. |
| **Conduct Auction & Disburse Prize** (`auctions_screen.dart`) | 1) `POST /admin/auctions` sent `'auction_month'`, `'bid_amount'`, `'commission_percent'`, `'include_reserve'`, missing `'winning_ticket_number'`, `'period_number'`, `'bid_discount'`, `'pool_source'`, `'custom_commission_percent'`, and `'draw2'` nested object (`auctionSchema`).<br>2) `PUT /admin/auctions/:id/payout` omitted required `'payout_status': 'DISBURSED'` and silently returned on empty reference.<br>3) Missing inline validation error + loading spinner on Disburse modal. | Align both auction submission and disbursement payloads 100% with `auctionController.js`, add inline error state, disable buttons during submit, and read `total_pool_amount`. |
| **Register/Edit Member** (`members_screen.dart`) & **Users/Staff** (`users_screen.dart`) | 1) Empty validation did silent `return;` without showing inline errors.<br>2) `members_screen.dart` sent `'kyc_doc_type'` / `'kyc_doc_number'` instead of backend's `'kyc_type'` / `'kyc_number'`.<br>3) No loading/submitting state locking submit button.<br>4) Toasts used outer `context` behind modal overlay (`Overlay.of(context)` without `rootOverlay: true`). | Add inline modal error banners, `saving` lock + loading label, correct `kyc_type`/`kyc_number` keys, and update `ToastBanner.show` to use `Overlay.of(context, rootOverlay: true)`. |
| **Silent `catch (_) {}` Handlers** (`holidays_screen.dart`, `finlend_admin_day_submissions_screen.dart`, `finlend_users_screen.dart`) | Delete holiday, reject day closing, toggle staff permissions, and assign loans swallowed errors silently without keeping UI feedback visible. | Display inline modal errors / error toasts on all catches, reset loading flags cleanly, and keep dialogs open with user input intact. |

---

### Bug 2: False "Required" Validation Errors (Especially Member Selection)
| Location | Root Cause Found | Fix |
| :--- | :--- | :--- |
| **Create Scheme Member Selection** (`chit_groups_screen.dart`) | 1) Server returned 400 (`Location/Route name is required` / schema errors) due to wrong payload keys even after selecting members.<br>2) List checkbox state mixed `int` and dynamic IDs.<br>3) No explicit Step 1 validation before Step 2, and Step 3 allowed submit or showed confusing fallback even when member count matched `limit`. | Enforce explicit Step 1 field validation before Step 2 (`handleStep1Next`), normalize all member IDs to `int`, track exact `_selectedMemberIds.length == limit`, lock Step 3 launch button with clear count mismatch help matching website (`ChitGroupsPage.jsx`), and send exact `member_ids` array. |
| **All Dropdowns, Pickers & Multi-Selects** (`auctions_screen.dart`, `collections_screen.dart`, `finlend_users_screen.dart`, `route_tracking_screen.dart`) | Mixed `dynamic` / `String` / `int` comparison inside `DropdownButtonFormField<int>` and `selectedIds.contains(...)`, plus `DropdownButtonFormField.value` mismatches when items reload. | Normalize all selectable IDs to consistent `int`/`String` types and verify value exists in items before passing to `DropdownButtonFormField`. |

---

### Bug 3: Forms / Bottom Sheets Closing or Losing State on Rebuild
| Location | Root Cause Found | Fix |
| :--- | :--- | :--- |
| **Async calls inside `StatefulBuilder.builder`** (`auctions_screen.dart:164`, `finlend_users_screen.dart:312,644`, `agent_dashboard_screen.dart:1296`) | Side-effect API `.get()` calls triggered directly inside `StatefulBuilder`'s `builder` callback without a `fetchStarted` boolean guard; opening the soft keyboard triggers rebuild and re-fires fetches / resets UI state. | Introduce explicit one-shot `fetchStarted` guard before launching Future calls or convert modal to dedicated `StatefulWidget` with `initState`. |
| **Controllers Disposing Early / Barrier Dismiss During Submit** | Some sheets allowed backdrop tap dismissal mid-submit, or omitted `PopScope(canPop: !saving)` while processing money actions. | Guard active submissions against accidental backdrop/back-button close via `PopScope` / disabled close button during `_submitting`, and dispose local controllers only after `await showModalBottomSheet/showDialog` resolves cleanly. |
| **Parent Rebuild Leakage via Socket Sync** | Parent screens receiving Socket.IO sync events while child dialogs are open. | Ensure modal forms hold their own local form state cleanly decoupled from parent rebuilds. |

---

### Bug 4: Tight Texts, Missing Font Asset & Spacing Scale (Up to 1.3x Font Scale)
| Root Cause Found | Fix |
| :--- | :--- |
| `pubspec.yaml` relied on runtime `google_fonts` network download rather than bundled `.ttf` assets, causing offline Android builds to fall back to default system fonts.<br>No central spacing scale (`AppSpacing`) or full typography scale (`height: 1.35–1.55`) enforced across screens.<br>`app.dart` clamped text scale to `1.2` instead of `1.3`. | 1) Bundle `PlusJakartaSans` (`Regular`, `Medium`, `SemiBold`, `Bold`, `ExtraBold`) `.ttf` files locally in `assets/fonts/` and register in `pubspec.yaml`.<br>2) Define `AppSpacing` (`xs=4, sm=8, md=12, lg=16, xl=20, xxl=24`) and complete `TextTheme` line-heights & weights matching website `index.css`.<br>3) Increase `app.dart` text scaler clamp to `maxScaleFactor: 1.3`.<br>4) Audit & add clean spacing (`SizedBox(height/width: AppSpacing.*)`, separated label/value gaps) across cards, tiles, chips, forms, tables, and headers so nothing touches or clips at 360px + 1.3x scale. |

---

### Bug 5: Sharp Rectangular Boxes, Badges, Inputs & Dialogs
| Root Cause Found | Fix |
| :--- | :--- |
| `app_theme.dart` lacked `AppRadius` / `AppShadows` tokens and did not style `elevatedButtonTheme`, `outlinedButtonTheme`, `textButtonTheme`, `chipTheme`, and `bottomSheetTheme` — leaving Material defaults/sharp shapes on buttons, chips, and certain boxes. | Define `AppRadius` (`sm=8, md=12, lg=16, xl=20, modal=24, pill=999`) & `AppShadows` (soft light & obsidian shadows) in `app_theme.dart`, wire `bottomSheetTheme`, `elevatedButtonTheme`, `outlinedButtonTheme`, `textButtonTheme`, `chipTheme`, `cardTheme`, `dialogTheme`, and `inputDecorationTheme` globally, and replace any sharp containers (`BorderRadius.circular(2–4)` except handle pills / motif badges) cleanly. |

---

### Bug 6: Long Clipped Headings (`...` Ellipsis Removal) — Changed Heading Names List
All main app-bar headings and modal/card section titles shortened cleanly to crisp single-line English words (**zero `...` ellipsis or clipping on headings**):

#### A. ChitFund Admin AppBar (`ChitFundAdminShell.titleMap`)
| Old Heading | New Short Heading |
| :--- | :--- |
| `Operations Overview` | `Overview` |
| `Route & Agent Tracking` | `Tracking` |
| `Chit Schemes & Routes` | `Schemes` |
| `Auctions & Dividends` | `Auctions` |
| `User Management (Agents)` | `Agents` |
| `Collection Agents` | `Agents` |
| `Agent Leave & Coverage` | `Leaves` |
| `Company Holidays` | `Holidays` |
| `Agent Day Reviews & Cash Handover` | `Reviews` |
| `Edit Requests` | `Edits` |
| `Members & Passbook` | `Members` |
| `Daily & Monthly Collections` | `Collections` |
| `Admin Profile` (on `/admin/commissions`, `/admin/earnings`) | `Commissions` |
| `Admin Profile` (on `/admin/profile`) | `Profile` |
| `ChitBase Reports & Analytics` | `Reports` |
| `Notification Center` | `Alerts` |
| `Logs & Audit History` | `Logs` |
| `System Settings` | `Settings` |

#### B. ChitFund Agent AppBar (`kAgentPageTitles`)
| Old Heading | New Short Heading |
| :--- | :--- |
| `Today's Tasks` | `Tasks` |
| `Chit Routes` | `Routes` |
| `Pending Dues` | `Pending` |
| `Day Closing` | `Closing` |
| `Leave Calendar` | `Leaves` |
| `Collection History` | `History` |
| `Notification Center` | `Alerts` |
| `My Profile` | `Profile` |
| `Agent Portal` | `Portal` |

#### C. Screen Card & Modal Section Headings + Plain English Wording Fixes
| Old Heading / Label | New Short / Plain English Label |
| :--- | :--- |
| `System Configuration & Company Profile` | `Settings` |
| `Default Chit Scheme Operating Rules` | `Default Rules` |
| `Receipt & Numbering Standard` | `Receipt Rules` |
| `Business & Organization Profile` | `Company` |
| `Create New Chit Scheme` | `New Scheme` |
| `Edit Chit Scheme` | `Edit Scheme` |
| `Quick Add Collection Agent` | `New Agent` |
| `Record Payment Collection` | `Collect` |
| `Conduct Auction / Draw` | `Conduct Auction` |
| `Monthly Vaddi` (Telugu word in FinLend Loan Modal) | `Monthly Interest` |
| `Disburse new EMI or vaddi loan in 1 page` | `Create EMI or interest loan` |
| `Chit Scheme History & Audit Dossier` | `Scheme Ledger` |
| `Agent Identity Dossier` | `Agent Profile` |
| `Synchronous Collection State` | `Collection Status` |
| `Audit & Security Logs` | `Logs` |
| `Notification Center` (screen heading) | `Alerts` |
| `ChitFund Pro & FinLend Pro · Strict Data Segregation` | `ChitFund Pro & FinLend Pro · Separate Workspaces` |

---

## PART 2 — Graphs, Charts & Security Audit Plan
1. **Charts & Diagrams**:
   - `AdminDashboardScreen`: Add Stop 1..5 labels and dashed remaining route segment to `_MiniRouteMapPainter` to match `AdminDashboard.jsx`.
   - `RouteTrackingScreen`: Make circular nodes directly tappable on the 2D route canvas (`GestureDetector` hit-test) + draw ticket `#` text inside circles + grid overlay + gradient route spline + animated halo on selected node matching `RouteTrackingPage.jsx`.
   - `ChitHistoryModal`: Upgrade `'charts'` tab to include an interactive Paid vs Pending Donut/Bar visual chart + clickable subscriber progress chart bars matching `ChitHistoryModal.jsx` + read `foreman_commission_percent` accurately.
   - `FinLendHomeScreen`: Verify 7-Day Bar Chart tooltip/spacing and color tokens match `FinLendHomePage.jsx`.
2. **Security & Release Hardening**:
   - Enforce `android:usesCleartextTraffic="false"` in `AndroidManifest.xml` (HTTPS-only production traffic).
   - Handle HTTP `403` cleanly in `FriendlyError` + UI banners.
   - Zero `print()` / `debugPrint()` logs of tokens or personal data.
   - Add ProGuard rules (`android/app/proguard-rules.pro`) + enable `minifyEnabled true`, `shrinkResources true`, and Dart `--obfuscate --split-debug-info` for the release APK build.

---

## PART 3 — Page-by-Page Status Checklist (Audit & Fix Pass)
- [x] Global Theme (`assets/fonts/PlusJakartaSans`, `AppSpacing`, `AppRadius`, `AppShadows`, Shapes, Root Toast)
- [x] Auth (`/`, `/login`, `*`)
- [x] ChitFund Admin Shell + 14 Admin Screens & Modals (`/admin/dashboard`, `/admin/tracking`, `/admin/chit-groups`, `ChitHistoryModal`, `ChitCompletionModal`, `/admin/auctions`, `/admin/users`, `/admin/leaves`, `/admin/holidays`, `/admin/day-reviews`, `/admin/collection-edits`, `/admin/members`, `/admin/collections`, `/admin/commissions`, `/admin/reports`, `/admin/notifications`, `/admin/audit`, `/admin/settings`)
- [x] ChitFund Agent Shell + 4 Agent Screens (`/agent/tasks`..`/agent/profile`, `/agent/day-closing`, `/agent/leaves`, `/agent/notifications`)
- [x] FinLend Admin Shell + 10 Admin Screens + Global Modals (`QuickCollectSheet`, `NewLoanModal`, `ChangePasswordModal`, `/interest/home`, `/interest/collect`, `/interest/customers`, `/interest/customers/:id`, `/interest/reports`, `/interest/more`, `/interest/more/loan-types`, `/interest/more/users`, `/interest/day-closing`, `/interest/day-closings`, `/interest/notifications`)
- [x] FinLend Agent Portal (`/interest/agent/*`)
- [x] Automated Form, Validation & 1.3x Scale Overflow Tests (`flutter test`)
- [x] Obfuscated & Minified Release APK + `/docs/parity_report.md`
