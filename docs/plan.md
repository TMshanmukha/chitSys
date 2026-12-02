# Master Engineering Plan — Customer Messages, WhatsApp, Light Mode, Photos & Hardening

> **Audit Scope**: Cross-checked every file across `chitfund_mobile_app/`, `frontend/src/`, and `backend/` + database migrations (`database/migrations/` & `backend/migrations/`).
> **Strict Boundaries**: Backend & DB schema changes are **documented for approval first** and NOT executed unapproved. Existing website flows and API contracts remain intact.

---

## PART 1 — WhatsApp, Call, SMS, Share & Customer Messages

### 1.1 Root Causes Found
1. **Android 11+ `<queries>` Incomplete (`AndroidManifest.xml`)**:
   - Currently declares only `https` and `tel`. Missing explicit package queries (`com.whatsapp`, `com.whatsapp.w4b`) and schemes (`sms`, `mailto`). On Android 11+ devices, OEM/Play package visibility filtering can block or fail external app detection.
2. **Phone Normalization & Error Handling (`whatsapp_utils.dart`)**:
   - `formatPhoneWithCountry` strips non-digits cleanly, **but does not strip leading zeros** (e.g., `09876543210` stays 11 digits with leading `0` instead of becoming `919876543210` for WhatsApp).
   - `sendMessage` does not wrap `launchUrl` in `try/catch` and shows only a tiny SnackBar if WhatsApp fails instead of offering an **SMS fallback** (`sms:<phone>?body=...`) and checking empty phone cleanly.
   - `dialPhone` omits `LaunchMode.externalApplication` and `try/catch`, and lacks a clear message when phone is empty.
   - Zero `sms:` / `mailto:` / system share helpers for receipts when needed.
3. **Customer-Facing Text Leaks Website/Internal Terms (`whatsapp_utils.dart` + 7 screens)**:
   - Receipts, payment reminders, and passbooks expose internal/system wording: `"Subscriber"`, `"Ticket #"`, `($groupCode)`, `($memberCode)`, `"CHITFUND PRO"`, `"FINLEND PRO"`, `"Verified Receipts Issued"`, `"Net Account Balance"`, `"Verified by ChitFund Pro System"`, `"Loan Acc"`.
   - Several FinLend and ChitFund screens build inline hardcoded WhatsApp strings instead of using one centralized, configurable template file.
   - **Website check**: `frontend/src/` currently supports English only (`0` Telugu strings or toggles found).

### 1.2 Fixes to Implement
1. Update `android/app/src/main/AndroidManifest.xml` `<queries>` block with `com.whatsapp`, `com.whatsapp.w4b`, `https`, `tel`, `sms`, `mailto`, and `ACTION_VIEW`/`SEND`.
2. Add normalized `cleanPhoneDigits()` (strips spaces, `+`, `-`, punctuation, and leading `0`s; prepends `91` when 10 digits) and robust `WhatsAppUtils` helpers (`sendMessage` with SMS fallback sheet/snackbar on failure, missing-phone guard, `dialPhone` with `externalApplication`, `sendSms`, `sendEmail`).
3. Create centralized [`lib/core/constants/message_templates.dart`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/constants/message_templates.dart) with configurable business display name (read from Settings `companyName`, clean fallback) + language enum (`en` default matching website, `te` Telugu toggle ready in templates without unrequested UI clutter), replacing every scattered WhatsApp/SMS/receipt/passbook string after logging all `old -> new` pairs in `/docs/message_changes.md`.
4. Audit every screen button/tab/menu/icon, fix the real button defects found during audit (e.g. `CollectionsScreen` filter chips `PENDING`/`COLLECTED`/`COVERED`, `ChitGroupsScreen` "Collect" deep-link handling, `FinLendUsersScreen` Activate/Deactivate `try/catch`, `FinLendAdminDaySubmissionsScreen` Unlock `try/catch` + `ConfirmModal`, `FinLendAgentDayClosingScreen` Confirm + failure message, `NotificationBell` clear-all `ConfirmModal`, `ExportCsvModal` empty-name validation, `printKeyValueDocument` error handling) and output `/docs/button_audit.md`.

---

## PART 2 — Light Mode by Default

### 2.1 Root Causes Found
- `ThemeNotifier` (`theme_provider.dart:8`) initializes with `ThemeMode.dark`.
- `SecureStorageService.getThemeMode()` (`secure_storage_service.dart:29`) defaults to `'dark'` when no preference is stored (`Matches ThemeContext.jsx default`).
- Hardcoded dark colors in light mode (`admin_dashboard_screen.dart:396,398,970+`, `route_tracking_screen.dart:602,604,610,711`, `finlend_home_screen.dart:692-694`, `chitfund_admin_shell.dart:92-93`) break light-mode visuals.

### 2.2 Fixes to Implement
1. Change `ThemeNotifier` initial state and `SecureStorageService.getThemeMode()` default to `'light'` / `ThemeMode.light` so first launch always opens in Light mode regardless of Android OS dark mode, while preserving the user's saved toggle preference locally.
2. Replace unconditional dark canvas/gradient colors in `_MiniRouteMapPainter`, `_Full2DRouteCanvasPainter`, `FinLendHomeScreen` summary footer, and `ChitFundAdminShell` icons with light/dark theme-aware colors from `AppColors` and `context`.

---

## PART 3 — Photo Upload, Compression, Storage & Avatar Display (App + Website + Proposed Backend)

### 3.1 Root Causes Found (App + Website + Backend)
1. **Payload Size Overflow (`413 Payload Too Large` on phones)**:
   - `chitfund_mobile_app/lib/core/utils/device_actions.dart:123-137` picks camera/gallery images up to **5 MB raw bytes** and base64-encodes them (~**6.7 MB** JSON body).
   - `frontend/src/` (`NewLoanModal.jsx`, `FinLendCustomersPage.jsx`, `FinLendPassbookPage.jsx`) reads raw `FileReader.readAsDataURL()` up to 5 MB with **zero** client resize/compression.
   - `backend/src/server.js:160` sets `app.use(express.json({ limit: '1mb' }))`, rejecting phone photos > ~730 KB!
2. **Backend Missing Multipart Upload + Edit Clear Bug**:
   - `backend/package.json` has no `multer` or upload endpoint (`/api/upload/photo`) or `/uploads` static directory.
   - `backend/src/controllers/interestController.js:476` uses `photo_url = COALESCE(?, photo_url)`, preventing photo removal on customer update.
3. **Database Schema Gaps**:
   - `interest_customers` has `photo_url TEXT`, **no** `gender`.
   - `members` (ChitFund) and `users` / `interest_user_profiles` have **no** `photo_url` and **no** `gender` columns.
4. **Flutter & Website Display Gaps**:
   - Flutter `finlend_customers_screen.dart` & `finlend_passbook_screen.dart` only decode `data:image` base64 (cannot load `https://` URLs via `cached_network_image`), have no tap-to-zoom lightbox, show no preview inside the New Loan / Customer form modals, and show only plain initial letters instead of animated gender-aware avatars.
   - Website (`frontend/src/`) only shows `photo_url` on `NewLoanModal` selected pill, `FinLendHomePage`, and `InterestAgentPortalPage` — missing on customer cards, passbooks, zoom lightbox, and ChitFund members.

### 3.2 Safe Immediate Fixes (Zero Unapproved Backend/DB Changes)
1. **Flutter Image Picker + Real Compression + Multipart Client Service**:
   - Add `flutter_image_compress`, `cached_network_image`, and `open_filex`.
   - Use Android system photo picker via `image_picker` (no broad `READ_MEDIA_IMAGES` storage permission needed on Android 13+); handle camera denial cleanly with user guidance.
   - Resize (`maxWidth: 1024`, `maxHeight: 1024`) & compress JPEG (`quality: 78`, iterative step-down if needed so output is **guaranteed under 350 KB** -> fits cleanly inside existing backend `1 MB` JSON limit AND stays fast for multipart upload!).
   - Build `PhotoUploadService` supporting `Dio` `multipart/form-data` upload (with progress callback, MIME + size validation) ready for `/api/upload/photo`, cleanly persisting compressed image payloads right now via existing endpoints so phones work immediately without error.
2. **Website (`frontend/src/`) Image Fix**:
   - Add client canvas resize/compress helper (`frontend/src/utils/imageUtils.js`, max `1024px`, JPEG quality `0.8`, target `< 500 KB`, strict MIME `jpeg/png/webp` + file validation) in `NewLoanModal.jsx`, `FinLendCustomersPage.jsx`, and `FinLendPassbookPage.jsx`, with instant thumbnail previews, remove button, and clear errors.
3. **Reusable Avatar + Tap-to-Zoom Component (`UserAvatar` in Flutter & React)**:
   - Displays `CachedNetworkImage` for HTTP(S) URLs and `MemoryImage` for `data:image` base64 with smooth fade-in placeholder & fallback.
   - Supports tap-to-zoom full-screen lightbox (`InteractiveViewer` pinch-to-zoom in Flutter; modal zoom on Website).
   - Fallback when no photo or load error: softly animated Male / Female / Neutral vector avatar (`_AnimatedGenderAvatar`) matching theme tokens cleanly across lists, cards, headers, passbooks, and profiles.

### 3.3 Proposed Backend & DB Migrations (REQUIRES USER APPROVAL BEFORE RUNNING)
Exact `multer` upload endpoint, static `/uploads` configuration, `interestController.js` `photo_url` clear fix, and exact `ALTER TABLE` SQL for `members` (`photo_url`, `gender`), `users` (`photo_url`, `gender`), `interest_customers` (`gender`), plus optional `idempotency_key` unique constraints will be presented cleanly for user approval before touching `backend/` or MySQL.

---

## PART 4 — Android Reliability, Offline Cache, Session, PDFs & Hardening

### 4.1 Audit Gaps Found
1. **Android Build & Manifest**: Add `<queries>` entries (`com.whatsapp`, `com.whatsapp.w4b`, `sms`, `mailto`), adaptive launcher icon (`mipmap-anydpi-v26/ic_launcher.xml`), `FileProvider` manifest config (`open_filex` / sharing downloaded PDFs/CSVs), `FlutterFragmentActivity` in `MainActivity.kt` (needed if `local_auth` optional biometric lock is enabled), confirm zero unused permissions and release minification + obfuscation passes.
2. **Offline Detection & Local Cache (`connectivity_plus`)**:
   - Add offline connectivity listener + subtle non-intrusive offline indicator banner when disconnected, cache last read-only GET lists/dashboards locally in `SharedPreferences` (safe JSON snapshots), and **block financial writes (`POST/PUT/DELETE` collections, loans, payouts, day closings)** offline with a clear offline message + Retry button.
3. **Forms, Keyboard & Memory Leaks**:
   - Add `textInputAction` (`next` / `done` / `search`) + complete `keyboardType` (`phone`, `numberWithOptions(decimal: true)`) on form fields and search boxes.
   - Add `~400ms` debounced search helpers (`Debouncer`), `try/catch` + mounted guards on async callbacks to prevent `setState` after dispose.
4. **Navigation & Session Lifecycle**:
   - Fix `_history` stale `'/'` post-login bug in `app.dart`, add cross-business sync in `_goBack()`, dismiss `WelcomeCelebrationModal` cleanly on Back, show `auth.authError` banner on `LoginScreen` when auto-logged out on 401/inactivity (`30m` configurable idle timeout + token cleanup), and clear all local cached data/notification badges on logout.
   - Add optional **App Lock (Biometric/PIN via `local_auth`)** setting, **default OFF**, accessible in FinLend More / ChitFund Settings when resuming from background.
   - Leave Android **`FLAG_SECURE`** disabled by default and list it explicitly for user decision.
5. **PDF `₹` & Telugu Font + Safe File Open/Share**:
   - Update `DeviceActions.printKeyValueDocument` & add `saveAndOpenPdf` / `shareReceiptPdf` loading Noto/PlusJakartaSans TTF fonts (verifying `₹` glyph support!) so `₹` never prints as a missing box, wrapped in `try/catch` with `open_filex` FileProvider + clear viewer-missing fallback message.
6. **Math / Date Consistency**:
   - Ensure Flutter `NewLoanModal` / `AuctionsScreen` / `ChitHistoryModal` calculations match backend rounding (`roundMoney` 2-decimal precision for payouts/interest, `Math.round` vs integer percentages), replace remaining local `DateTime.now()` calls where `AppDateUtils.getServerDateIST()` should be used, and attach client-generated `X-Idempotency-Key` header + submit-lock across all payment/collection/disbursement forms (with backend enforcement detailed for approval).
7. **Automated Verification & Deliverables**:
   - Expand `test/widget_test.dart` covering WhatsApp URL formatting & fallback (`url_launcher` mock), message templates, compressed image / upload / validation errors (too large / wrong type / offline), avatar fallback, Light mode default, form idempotency/locks, 400ms search debounce, and PDF bytes generation (`₹`).
   - Run `flutter analyze`, `flutter test`, and full obfuscated/minified `flutter build apk --release`, verify with `apksigner` & `aapt`, and deliver `/docs/message_changes.md`, `/docs/button_audit.md`, `/docs/android_checklist.md`, `/docs/final_audit.md`.
