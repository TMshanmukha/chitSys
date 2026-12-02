# Android Production & Reliability Checklist (`/docs/android_checklist.md`)

> Verified configuration, device integrations, automated check outputs, release APK artifact signature, and final real-phone test guide for `chitfund_mobile_app`.

---

## 1. Android Manifest, Identity & Permissions ([AndroidManifest.xml](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/AndroidManifest.xml))

- **Package / Application ID**: `com.chitsys.app` (`versionName`: `1.0.0`, `versionCode`: `1`)
- **SDK Targets**: `minSdkVersion` `21` · `compileSdkVersion` `35` · `targetSdkVersion` `35`
- **Transport Security**: `android:usesCleartextTraffic="false"` (HTTPS/WSS enforced)
- **Activity Class**: `MainActivity` extends `FlutterFragmentActivity` ([MainActivity.kt](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/kotlin/com/chitsys/app/MainActivity.kt)) for optional biometric/PIN prompt support
- **Merged Permissions (`aapt dump badging`)**:
  - `INTERNET`, `ACCESS_NETWORK_STATE`
  - `POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`
  - `CAMERA`
  - `USE_BIOMETRIC`, `USE_FINGERPRINT`
  - `READ_EXTERNAL_STORAGE` (`maxSdkVersion='32'` only for legacy pre-Android 13 picker compat)
  - Explicitly stripped via `tools:node="remove"`: `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`
- **Android 11+ Package Visibility `<queries>`**:
  - `com.whatsapp`, `com.whatsapp.w4b`
  - Schemes: `https`, `tel`, `sms` (`SENDTO` + `VIEW`), `mailto` (`SENDTO`), `application/pdf` (`VIEW`), `text/plain` (`PROCESS_TEXT`)
- **`FileProvider`**: `${applicationId}.fileprovider` mapped to [`file_paths.xml`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/res/xml/file_paths.xml) (`cache-path`, `files-path`, `external-cache-path`, `external-files-path`).
- **Adaptive Icon & Splash**:
  - Adaptive XML: [`mipmap-anydpi-v26/ic_launcher.xml`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml) + `ic_launcher_background.xml` + `ic_launcher_foreground.xml` + Android 13 monochrome icon
  - Launch themes: [`values/styles.xml`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/res/values/styles.xml) (Light splash default) & [`values-night/styles.xml`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/android/app/src/main/res/values-night/styles.xml)

---

## 2. Device Integrations & Media Pipeline

- **WhatsApp / SMS / Call / Email ([whatsapp_utils.dart](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/utils/whatsapp_utils.dart))**:
  - Phone scrubber removes spaces, symbols, and leading zeros, defaulting India country code `91` for 10-digit numbers.
  - Launches `https://wa.me/<digits>?text=<encoded>` via `LaunchMode.externalApplication`.
  - Wraps launch in `try/catch`; missing phone shows warning toast without opening app; failed/missing WhatsApp offers direct **`Send SMS`** fallback action button.
- **Camera, Gallery & Photo Compression ([device_actions.dart](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/utils/device_actions.dart))**:
  - Uses Android System Photo Picker via `image_picker` (no broad gallery permission required on Android 13+).
  - Validates MIME extensions (`jpg/jpeg/png/webp/heic/heif`) and raw size (`<= 10 MB`).
  - Automatically resizes to `<= 1024px` and iteratively compresses JPEG (`q=78 -> 60 -> 45`) to stay `<= 350 KB`, preventing backend `413 Payload Too Large` errors on phone camera uploads.
  - Ready `uploadPhotoMultipart` helper via `Dio` `FormData` for when the optional backend `/api/upload/photo` endpoint is approved.
- **PDF & CSV Generation ([device_actions.dart](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/utils/device_actions.dart))**:
  - Bundles TTF fonts `PlusJakartaSans` (verified `₹` `U+20B9` glyph) and `NotoSansTelugu-Regular.ttf` so rupee symbols and Telugu receipts render cleanly in PDFs without missing glyph boxes.
  - CSV exports write UTF-8 BOM (`\uFEFF`) for clean Excel/Sheets opening.
  - `saveAndOpenPdf` opens PDFs via `open_filex` with clear `Share PDF` fallback if no PDF reader app is installed.

---

## 3. UI Theme, Offline Mode & Session Lifecycle

- **Default Light Mode**: [`ThemeNotifier`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/features/auth/presentation/theme_provider.dart) & [`SecureStorageService`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/storage/secure_storage_service.dart) default to `'light'` (`ThemeMode.light`) on first launch regardless of Android OS dark mode, while persisting user theme toggles locally.
- **Connectivity & Offline Cache**: [`ConnectivityService`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/network/connectivity_service.dart) monitors network state, displays a clean top banner in offline mode, caches read-only dashboard snapshots locally, and [`DioClient`](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/chitfund_mobile_app/lib/core/network/dio_client.dart) blocks write requests (`POST/PUT/PATCH/DELETE`) while offline so money entries cannot silently fail or duplicate.
- **Session Security & Navigation**:
  - `30-minute` inactivity auto-logout & `401` token + local cache wipe (`clearSessionCaches()`) with visible login notice (`authError`).
  - Optional Biometric/PIN **App Lock** toggle (`local_auth`, default **OFF**).
  - Clean Android Back handling (dismisses modals, syncs cross-business stack cleanly, double-back exit confirmation).

---

## 4. Automated Verification Results

| Check | Command / Tool | Result |
|---|---|---|
| Flutter Static Analysis | `flutter analyze` | **0 issues** (`No issues found!`) |
| Flutter Unit & Widget Suite | `flutter test -r expanded` | **23 / 23 passed** (`All tests passed!`) |
| Signed Release APK Build | `flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols --no-tree-shake-icons` | **Passed** (`213.9s`, R8 minified + obfuscated) |
| APK Signature Verification | `apksigner verify --verbose --print-certs` | **Verifies** (v1 + v2 schemes, RSA-2048, Cert SHA-256 `a6310a01...77e12`) |
| APK Size & SHA-256 | [ChitFundPro-Mobile.apk](file:///c:/Users/TM%20SHANMUKHACHANDRRA/OneDrive/Documents/Desktop/chitSys/ChitFundPro-Mobile.apk) | **`29,545,511` bytes** (~28.18 MB) · SHA-256 `C4BF7580642AB9BAC1D99F4DBC0AE242C14E7626D66E0E42941B931E1FA3A473` |
| Flutter Web / iPhone PWA Build | `flutter build web --release --no-tree-shake-icons` | **Passed** (`53.5s`, output in `chitfund_mobile_app/build/web/`) |
| React Website Production Build | `npm --prefix frontend run build` | Verified cleanly |

---

## 5. Short Manual Real-Phone Verification Checklist (2 Minutes)

1. **Install & Cold Start**: Install `ChitFundPro-Mobile.apk` on an Android device (even with OS Dark Mode ON) — confirm app opens in **Light Mode**, Login screen shows empty fields with zero prefilled passwords.
2. **Camera & Gallery Photo Upload**: Open `FinLend -> Customers -> Add Customer` (or `New Loan -> Quick Add Customer`) -> capture a phone camera photo & pick a high-res gallery photo -> verify compressed preview renders cleanly, saves without `413` error, and opens pinch-to-zoom lightbox when tapped.
3. **WhatsApp & SMS Fallback**: Tap WhatsApp icon on a member/customer with a 10-digit or `0`-prefixed phone -> confirm WhatsApp opens prefilled cleanly with customer-friendly English text (no `"Subscriber"` or `"Ticket #"`). Test `"Send SMS"` fallback on a number if WhatsApp is unavailable.
4. **PDF Receipt & Telugu Check**: Switch customer message language (or export a receipt/statement PDF) -> confirm `₹` symbol renders cleanly and opens via your Android PDF viewer (or offers `"Share PDF"` if none installed).
5. **Offline Guard & Back Button**: Enable Airplane mode -> verify top offline banner appears and attempting a payment/loan shows the offline notice rather than submitting; verify Android Back returns step-by-step and double-back exits cleanly.
