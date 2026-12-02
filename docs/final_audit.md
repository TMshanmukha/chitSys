# Final Engineering Audit & Approval Proposals (`/docs/final_audit.md`)

> Summary of reliability, security, data-integrity, React website parity, and build hardening completed, plus exact backend/SQL changes staged **only for user approval**.

---

## 1. Completed App & Website Hardening Summary

### A. Reliability & UI Fixes (`chitfund_mobile_app/`)
- Fixed all audited button/handler defects (see [button_audit.md](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/docs/button_audit.md)): `CollectionsScreen` `PENDING`/`COLLECTED`/`COVERED` filters & scheme `"Collect"` prefill, `FinLendCollectScreen` `VIEWER` permission check, `QuickCollectSheet` search error banner, `NotificationBell` & `FinLendAdminDaySubmissionsScreen` & `FinLendAgentDayClosingScreen` missing confirmations & `try/catch` guards, `ChitCompletionModal` & `FinLendPassbookScreen` retry recovery, and `ExportCsvModal` blank filename validation.
- Standardized search inputs with `400ms` [`Debouncer`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/utils/debouncer.dart) + `TextInputAction.search`, phone fields with `TextInputType.phone`, and currency/percentage fields with `TextInputType.numberWithOptions(decimal: true)`.
- Resolved Light Mode contrast issues in `RouteTrackingScreen` 2D route canvas, `AdminDashboardScreen` mini route map, `FinLendHomeScreen` summary footer card, and `ChitFundAdminShell` navigation icons.

### B. Security, Session & Privacy
- Forced HTTPS/WSS (`usesCleartextTraffic="false"`), zero hardcoded JWT/passwords, tokens kept solely in `FlutterSecureStorage` (Android Keystore encrypted SharedPreferences).
- `30-minute` inactivity auto-logout & `401` forced sign-out wipe both JWT token and offline dashboard caches (`clearSessionCaches()`), displaying a clear `"Your session has expired. Please sign in again."` banner on `LoginScreen`.
- Optional Biometric / Device PIN **App Lock** (`local_auth`) added in Settings / FinLend More (default **OFF**).
- Release APK compiled with `--obfuscate --split-debug-info` + Android R8 shrinking (`minifyEnabled true`, `shrinkResources true`).

### C. Financial Math, Dates & Duplicate-Submission Protection
- Added [`AppDateUtils.roundMoney`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/utils/date_utils.dart) (`paise` epsilon-safe rounding) and `addMonthsClamped` (safe Feb 28/29 month-end clamping) aligned with backend formulas.
- Prevented unsafe duplicate writes: [`DioClient`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/network/dio_client.dart) blocks mutations when offline, attaches `X-Idempotency-Key` headers on money endpoints (`/collections`, `/loans`, `/payout`, `/day-submit`, `/advances`, `/withdraw`), and only retries idempotent or safe `GET` requests.

### D. React Website (`frontend/`) Photo & Avatar Parity
- Added client canvas compression ([`imageUtils.js`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/frontend/src/utils/imageUtils.js): `maxSide: 1024`, JPEG quality step-down targeting `<= 350 KB`, strict MIME/size validation).
- Built reusable [`UserAvatar.jsx`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/frontend/src/components/UserAvatar.jsx) component (clean photo display, tap-to-zoom lightbox modal, and animated Male / Female / Neutral SVG fallback avatar).
- Wired into `NewLoanModal.jsx`, `FinLendCustomersPage.jsx`, `FinLendPassbookPage.jsx`, `FinLendHomePage.jsx`, and `InterestAgentPortalPage.jsx` alongside instant photo preview + clear-photo controls.

---

## 2. User Decision Needed: Android `FLAG_SECURE`

- **`FLAG_SECURE` (Screenshot / Screen-Record Block)**: Currently **left disabled** by default because field staff and admins often take quick screenshots of receipts or account summaries to send to customers on WhatsApp.
- Let me know if you want `FLAG_SECURE` enabled (`WindowManager.LayoutParams.FLAG_SECURE`) in `MainActivity.kt` so screenshots/recent-app thumbnails of financial figures are blocked system-wide.

---

## 3. Proposed Backend & Database Changes (NOT Applied — Awaiting Approval)

> Zero files in `backend/` or MySQL schemas were altered without your approval. Approve whichever items below you would like applied next:

### Proposal A — Photo Multipart Upload Route & Clear-Photo Fix (`backend/`)
1. **Why**: Today only `interest_customers.photo_url` (`TEXT`) stores compressed base64 data URIs inside the 1 MB JSON body limit. Storing large gallery photos cleanly on disk/CDN and supporting ChitFund member & staff profile photos requires multipart upload + schema columns.
2. **Backend Code Changes**:
   - Install `multer` (`backend/package.json`).
   - Add authenticated `POST /api/upload/photo` endpoint (`5 MB` limit, JPEG/PNG/WebP magic-byte inspection, `crypto.randomUUID()` safe filenames saved under `backend/uploads/photos/`, serving `/uploads` statically via Express, and deleting old replaced photo files).
   - Fix `backend/src/controllers/interestController.js:476` (`updateCustomer`) from `photo_url = COALESCE(?, photo_url)` to explicit update (`photo_url = ?`) when `photo_url === null` or `""` is sent so clearing a customer photo works on both website and app.
   - Expose `photo_url` & `gender` in `memberController.js` (`createMember`, `updateMember`, `getMembers`) and `userController` profile responses.

### Proposal B — Exact MySQL Schema Migrations (`ALTER TABLE`)
```sql
-- 1. Add gender to FinLend customers (photo_url TEXT already exists)
ALTER TABLE interest_customers
  ADD COLUMN gender ENUM('MALE', 'FEMALE', 'OTHER') NULL AFTER full_name;

-- 2. Add photo_url and gender to ChitFund members
ALTER TABLE members
  ADD COLUMN photo_url TEXT NULL AFTER kyc_number,
  ADD COLUMN gender ENUM('MALE', 'FEMALE', 'OTHER') NULL AFTER full_name;

-- 3. Add photo_url and gender to system staff/users
ALTER TABLE users
  ADD COLUMN photo_url TEXT NULL AFTER phone,
  ADD COLUMN gender ENUM('MALE', 'FEMALE', 'OTHER') NULL AFTER full_name;

-- 4. Optional: Server-side idempotency key columns for double-submit protection
ALTER TABLE collections
  ADD COLUMN idempotency_key VARCHAR(80) NULL UNIQUE;
ALTER TABLE interest_collections
  ADD COLUMN idempotency_key VARCHAR(80) NULL UNIQUE;
```

### Proposal C — Backend Security & Integrity Hardening Observed During Audit
1. **Business Isolation (`agentRoutes.js` / `roleMiddleware.js`)**: Enforce `req.user.assigned_business` (`CHITFUND` vs `INTEREST` vs `ALL`) on `/api/agent/*` routes so FinLend-only accounts cannot invoke ChitFund agent routes.
2. **Notification Ownership (`notificationController.js:51,65`)**: Add `user_id` / `target_role` check in `UPDATE` / `DELETE` queries to close IDOR across notifications, and fix caller parameter mismatches (`targetUserId` -> `userId` in `collectionEditController.js` & `daySubmissionController.js`; `business: 'interest'` in `interestDaySubmissionController.js`).
3. **FinLend Agent Scope & Password Guard**: Scope `interestController.js` (`recordCollection`, customer/loan reads) to `assigned_agent_id = req.user.id` for `AGENT` role, and require valid `current_password` in `interestUserController.js:713` (`changePassword`).
4. **Transaction Locking on Collections**: Wrap `collectionController.js` (`createCollection`) and `interestController.js` (`recordCollection`) duplicate & receipt checks in `connection.beginTransaction()` + `FOR UPDATE` locking + check `X-Idempotency-Key` header before insert.
