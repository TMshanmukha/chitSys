import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:chitfund_mobile_app/core/constants/message_templates.dart';
import 'package:chitfund_mobile_app/core/network/connectivity_service.dart';
import 'package:chitfund_mobile_app/core/network/dio_client.dart';
import 'package:chitfund_mobile_app/core/theme/app_theme.dart';
import 'package:chitfund_mobile_app/core/utils/date_utils.dart';
import 'package:chitfund_mobile_app/core/utils/debouncer.dart';
import 'package:chitfund_mobile_app/core/utils/device_actions.dart';
import 'package:chitfund_mobile_app/core/utils/friendly_error.dart';
import 'package:chitfund_mobile_app/core/utils/notification_formatter.dart';
import 'package:chitfund_mobile_app/core/utils/whatsapp_utils.dart';
import 'package:chitfund_mobile_app/features/auth/presentation/business_selector_screen.dart';
import 'package:chitfund_mobile_app/features/auth/presentation/login_screen.dart';
import 'package:chitfund_mobile_app/features/auth/presentation/theme_provider.dart';
import 'package:chitfund_mobile_app/features/chitfund/admin/schemes/chit_groups_screen.dart';
import 'package:chitfund_mobile_app/features/chitfund/admin/settings/settings_screen.dart';
import 'package:chitfund_mobile_app/features/chitfund/shared/chitfund_admin_shell.dart';
import 'package:chitfund_mobile_app/features/chitfund/shared/chitfund_agent_shell.dart';
import 'package:chitfund_mobile_app/features/finlend/admin/more/finlend_more_screen.dart';
import 'package:chitfund_mobile_app/features/finlend/shared/finlend_admin_shell.dart';
import 'package:chitfund_mobile_app/features/finlend/shared/finlend_widgets.dart';
import 'package:chitfund_mobile_app/features/finlend/shared/new_loan_modal.dart';
import 'package:chitfund_mobile_app/shared/widgets/customer_avatar.dart';
import 'package:chitfund_mobile_app/shared/widgets/photo_picker_field.dart';

typedef _MockHandler = ({int statusCode, Map<String, dynamic> body}) Function(
    RequestOptions options);

class _FakeDioAdapter implements HttpClientAdapter {
  final _MockHandler handler;

  _FakeDioAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final res = handler(options);
    return ResponseBody.fromString(
      jsonEncode(res.body),
      res.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _scaledMedia({
  required Widget child,
  double textScale = 1.3,
}) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secureChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final Map<String, String> secureStore = {};

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
      final key = args['key']?.toString();
      switch (call.method) {
        case 'read':
          return key != null ? secureStore[key] : null;
        case 'write':
          if (key != null) secureStore[key] = args['value']?.toString() ?? '';
          return null;
        case 'delete':
          if (key != null) secureStore.remove(key);
          return null;
        case 'deleteAll':
          secureStore.clear();
          return null;
        case 'readAll':
          return secureStore;
        default:
          return null;
      }
    });
  });

  group('Core utility parity checks', () {
    test('FriendlyError translates backend codes and duplicates', () {
      expect(
        FriendlyError.getMessage('Duplicate entry for key'),
        contains('already exists'),
      );
      expect(
        FriendlyError.getMessage('Network Error'),
        contains('internet connection'),
      );
    });

    test('AppDateUtils formats currency and DD-MM-YYYY dates accurately', () {
      expect(AppDateUtils.formatCurrency(150000), '₹1,50,000');
      expect(AppDateUtils.formatDate('2026-08-15'), '15-08-2026');
    });

    test('NotificationFormatter cleans enum codes into human labels', () {
      expect(
        NotificationFormatter.cleanText('COLLECTION_AGENT recorded DOUBLE_CHIT via CASH'),
        'Field Agent recorded Double Chit via Cash',
      );
      expect(
        NotificationFormatter.cleanTitle('Chit Scheme Initialized: SUPER_ADMIN'),
        'New Chit Scheme: Super Admin',
      );
    });
  });

  group('Entry UI & Zero Autofill parity', () {
    testWidgets('BusinessSelectorScreen renders both isolated businesses', (tester) async {
      String? picked;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme(),
            home: BusinessSelectorScreen(
              onSelectBusiness: (biz) => picked = biz,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('ChitFund Pro'), findsOneWidget);
      expect(find.text('FinLend Pro'), findsOneWidget);
      expect(picked, isNull);
    });

    testWidgets('LoginScreen has zero credential autofill and exact validation strings',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: LoginScreen(
              initialBusiness: 'chitfund',
              onBackToSelector: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Fill Admin'), findsNothing);
      expect(find.text('Fill Agent'), findsNothing);
      expect(find.text('admin'), findsNothing);

      final signInBtn = find.text('Sign In to ChitFund Pro');
      await tester.ensureVisible(signInBtn);
      await tester.pump();
      await tester.tap(signInBtn);
      await tester.pump();

      expect(find.text('Please enter your administrator username.'), findsOneWidget);
    });

    testWidgets('RoleChip displays expected role badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                RoleChip(role: 'OWNER'),
                RoleChip(role: 'AGENT'),
              ],
            ),
          ),
        ),
      );
      expect(find.text('OWNER'), findsOneWidget);
      expect(find.text('AGENT'), findsOneWidget);
    });
  });

  group('Narrow 360px + 1.3x Accessibility Font Scale Layout Verification', () {
    testWidgets('BusinessSelectorScreen 360px at 1.3x font scale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: _scaledMedia(
              child: BusinessSelectorScreen(onSelectBusiness: (_) {}),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('ChitFund Pro'), findsOneWidget);
      expect(find.text('FinLend Pro'), findsOneWidget);
    });

    testWidgets('FinLend LoginScreen 360px at 1.3x font scale without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme(),
            home: _scaledMedia(
              child: LoginScreen(
                initialBusiness: 'interest',
                onBackToSelector: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('FinLend Pro'), findsOneWidget);
      expect(find.text('Sign In to FinLend Pro'), findsOneWidget);
    });

    testWidgets('ChitFundAdminShell + SettingsScreen 360px at 1.3x scale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme(),
            home: _scaledMedia(
              child: ChitFundAdminShell(
                currentRoute: '/admin/settings',
                unreadCount: 3,
                onNavigate: (_) {},
                onSwitchToFinLend: () {},
                child: const SettingsScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('ChitFundAgentShell 360px at 1.3x scale without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: _scaledMedia(
              child: ChitFundAgentShell(
                currentRoute: '/agent/tasks',
                onNavigate: (_) {},
                child: const Center(child: Text('Agent Tasks')),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tasks'), findsWidgets);
    });

    testWidgets('FinLendAdminShell + FinLendMoreScreen 360px at 1.3x scale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: _scaledMedia(
              child: FinLendAdminShell(
                currentRoute: '/interest/more',
                onNavigate: (_) {},
                child: FinLendMoreScreen(onNavigate: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('More'), findsWidgets);
    });
  });

  group('Critical Form Workflows & Validation Parity', () {
    testWidgets(
      'SchemeWizardSheet validates Step 1, creates & auto-selects Quick Add member, handles 400 error without closing, and closes cleanly on 201',
      (tester) async {
        tester.view.physicalSize = const Size(400, 820);
        tester.view.devicePixelRatio = 1.0;
        final origAdapter = DioClient.instance.httpClientAdapter;
        addTearDown(() {
          DioClient.instance.httpClientAdapter = origAdapter;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int groupPostAttempts = 0;
        Map<String, dynamic>? lastGroupPayload;

        DioClient.instance.httpClientAdapter = _FakeDioAdapter((opts) {
          if (opts.path.contains('/admin/members') && opts.method == 'POST') {
            return (
              statusCode: 201,
              body: {
                'success': true,
                'memberId': 42,
                'memberCode': 'MEM042',
                'message': 'Member registered successfully',
              },
            );
          }
          if (opts.path.contains('/admin/groups') && opts.method == 'POST') {
            groupPostAttempts++;
            lastGroupPayload = Map<String, dynamic>.from(opts.data as Map);
            if (groupPostAttempts == 1) {
              return (
                statusCode: 400,
                body: {
                  'success': false,
                  'message': 'Group code already exists',
                },
              );
            }
            return (
              statusCode: 201,
              body: {
                'success': true,
                'groupId': 99,
                'message': 'Chit scheme created',
              },
            );
          }
          return (statusCode: 200, body: {'success': true, 'data': []});
        });

        String? savedMsg;
        Map<String, dynamic>? quickCreatedMember;
        bool sheetOpen = true;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme(),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      await showModalBottomSheet<void>(
                        context: ctx,
                        isScrollControlled: true,
                        isDismissible: false,
                        enableDrag: false,
                        backgroundColor: Colors.transparent,
                        builder: (_) => SchemeWizardSheet(
                          allMembers: const [],
                          allAgents: const [
                            {'id': 7, 'full_name': 'Suresh Agent', 'role': 'COLLECTION_AGENT'},
                          ],
                          generateCode: (f, _) => f == 'DAILY' ? 'DC1234' : 'MA1234',
                          onSaved: (m) => savedMsg = m,
                          onQuickMemberCreated: (m) => quickCreatedMember = m,
                          onQuickAgentCreated: (_) {},
                        ),
                      );
                      sheetOpen = false;
                    },
                    child: const Text('Open Wizard'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Wizard'));
        await tester.pumpAndSettle();

        // 1. Tap Next on empty Step 1 -> stays open with exact validation message
        await tester.tap(find.text('Next: Select Members →'));
        await tester.pump();
        expect(find.text('Please provide a Scheme Name (at least 3 characters) before proceeding.'), findsOneWidget);
        expect(sheetOpen, isTrue);

        // 2. Fill Step 1 valid values (1 subscriber so Quick Add completes requirement cleanly)
        await tester.enterText(
          find.widgetWithText(TextField, 'Scheme Name *'),
          'Market Daily Pool',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Route Location *'),
          'Main Market',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Installment (₹) *'),
          '500',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Subscribers Limit *'),
          '1',
        );
        await tester.pump();

        await tester.tap(find.text('Next: Select Members →'));
        await tester.pumpAndSettle();

        // 3. On Step 2: open Quick Add Member dialog and create one
        expect(find.text('Quick Add'), findsOneWidget);
        await tester.tap(find.text('Quick Add'));
        await tester.pumpAndSettle();

        expect(find.text('Quick Add Member'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Full Name *'),
          'Ramesh Kumar',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Phone Number (10 digits) *'),
          '9876543210',
        );
        await tester.tap(find.text('Create & Select'));
        await tester.pumpAndSettle();

        // Quick Add dialog auto-closed and member was added + selected!
        expect(find.text('Quick Add Member'), findsNothing);
        expect(quickCreatedMember?['id'], 42);
        expect(find.text('Ramesh Kumar'), findsOneWidget);

        // Advance to Step 3 (selected count 1 == limit 1 -> valid!)
        await tester.tap(find.text('Next: Review & Launch →'));
        await tester.pumpAndSettle();
        expect(find.text('Create Scheme'), findsOneWidget);

        // 4. First submit returns 400 -> must NOT close sheet and must show error
        await tester.tap(find.text('Create Scheme'));
        await tester.pumpAndSettle();
        expect(find.text('Group code already exists'), findsOneWidget);
        expect(sheetOpen, isTrue);

        // 5. Second submit succeeds (201) -> sends exact schema keys and closes modal
        await tester.tap(find.text('Create Scheme'));
        await tester.pumpAndSettle();

        expect(lastGroupPayload?['location_name'], 'Main Market');
        expect(lastGroupPayload?['total_pool_amount'], 500.0);
        expect(lastGroupPayload?['duration_periods'], 50);
        expect(lastGroupPayload?['member_ids'], [42]);
        expect(savedMsg, 'Chit scheme created');
        expect(sheetOpen, isFalse);
        // Drain ToastBanner auto-dismiss timer cleanly before binding check
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'NewLoanModal uses Monthly Interest label (zero Telugu words) and keeps modal open on empty validation',
      (tester) async {
        tester.view.physicalSize = const Size(400, 820);
        tester.view.devicePixelRatio = 1.0;
        final origAdapter = DioClient.instance.httpClientAdapter;
        addTearDown(() {
          DioClient.instance.httpClientAdapter = origAdapter;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        DioClient.instance.httpClientAdapter = _FakeDioAdapter((opts) {
          if (opts.path.contains('/interest/customers')) {
            return (
              statusCode: 200,
              body: {
                'success': true,
                'data': [
                  {'id': 5, 'full_name': 'Sita Devi', 'phone': '9988776655'},
                ],
              },
            );
          }
          return (statusCode: 200, body: {'success': true, 'data': []});
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme(),
            home: Scaffold(
              body: NewLoanModal(onCreated: (_) {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Monthly Interest'), findsOneWidget);
        expect(find.textContaining('Vaddi'), findsNothing);
        expect(find.textContaining('vaddi'), findsNothing);

        final disburseBtn = find.text('Disburse Loan Now');
        await tester.ensureVisible(disburseBtn);
        await tester.pump();
        await tester.tap(disburseBtn);
        await tester.pump();

        expect(find.text('Please select a borrower customer.'), findsOneWidget);
        expect(find.text('Give New Loan'), findsOneWidget);
      },
    );
  });

  group('Production reliability, WhatsApp, Light mode, Messages & Photo checks', () {
    test('ThemeNotifier defaults to Light mode on first launch and persists toggle', () async {
      SharedPreferences.setMockInitialValues({});
      final notifier = ThemeNotifier();
      expect(notifier.state, ThemeMode.light);

      // Give async _load() a microtask turn
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(notifier.state, ThemeMode.light);

      await notifier.toggleTheme();
      expect(notifier.state, ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('chitfund_theme'), 'dark');
    });

    test('WhatsAppUtils normalizes phone digits and strips leading zeros cleanly', () {
      expect(WhatsAppUtils.formatPhoneWithCountry('09876543210'), '919876543210');
      expect(WhatsAppUtils.formatPhoneWithCountry('+91-98765 43210'), '919876543210');
      expect(WhatsAppUtils.formatPhoneWithCountry('9876543210'), '919876543210');
      expect(WhatsAppUtils.formatPhoneWithCountry('   '), isNull);
      expect(WhatsAppUtils.formatPhoneWithCountry(null), isNull);
    });

    testWidgets('WhatsAppUtils launches wa.me URL and handles empty phone or fallback SMS',
        (tester) async {
      Uri? launchedUri;
      LaunchMode? launchedMode;
      addTearDown(() => WhatsAppUtils.launchUrlOverride = null);

      late BuildContext capturedCtx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                capturedCtx = ctx;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // 1. Valid number triggers wa.me externalApplication launch
      WhatsAppUtils.launchUrlOverride = (uri, {mode = LaunchMode.platformDefault}) async {
        launchedUri = uri;
        launchedMode = mode;
        return true;
      };
      await WhatsAppUtils.sendMessage(capturedCtx, '098765 43210', 'Hello customer');
      expect(launchedMode, LaunchMode.externalApplication);
      expect(launchedUri.toString(), startsWith('https://wa.me/919876543210?text='));
      expect(launchedUri?.queryParameters['text'], 'Hello customer');

      // 2. Empty phone -> shows message, never calls launcher
      launchedUri = null;
      await WhatsAppUtils.sendMessage(capturedCtx, '', 'Hello customer');
      await tester.pump();
      expect(launchedUri, isNull);
      expect(find.text('No valid phone number saved for this customer.'), findsOneWidget);

      // Dismiss previous snackbar before next check
      ScaffoldMessenger.of(capturedCtx).hideCurrentSnackBar();
      await tester.pump();

      // 3. Launch failure -> offers Send SMS action without crashing
      WhatsAppUtils.launchUrlOverride = (uri, {mode = LaunchMode.platformDefault}) async => false;
      await WhatsAppUtils.sendMessage(capturedCtx, '9876543210', 'Hello customer');
      await tester.pump();
      expect(find.text('WhatsApp is not available or could not be opened.'), findsOneWidget);
      expect(find.text('Send SMS'), findsOneWidget);
    });

    test('MessageTemplates avoids internal jargon in EN and supports Telugu toggle', () {
      const forbidden = [
        'Subscriber',
        'Ticket #',
        'group_code',
        'member_code',
        'CHITFUND PRO',
        'FINLEND PRO',
        'Loan Acc',
        'Net Account Balance',
      ];

      final chitEn = MessageTemplates.chitReceipt({
        'memberName': 'Ramesh Kumar',
        'groupName': 'Gold Savings',
        'amount': 2500,
        'paymentMethod': 'UPI',
        'agentName': 'Suresh',
        'receiptNumber': 'REC-101',
      }, lang: AppMessageLanguage.en);
      final dueEn = MessageTemplates.chitPaymentDueReminder(
        customerName: 'Ramesh Kumar',
        schemeName: 'Gold Savings',
        amount: 2500,
        cycleLabel: 'Daily',
        lang: AppMessageLanguage.en,
      );
      final loanEn = MessageTemplates.loanPaymentReceipt(
        customerName: 'Sita Devi',
        amountPaid: 1000,
        remainingBalance: 9000,
        paymentMode: 'CASH',
        receiptNo: 'FIN-55',
        lang: AppMessageLanguage.en,
      );

      for (final msg in [chitEn, dueEn, loanEn]) {
        for (final term in forbidden) {
          expect(msg, isNot(contains(term)));
        }
      }
      expect(chitEn, contains('Ramesh Kumar'));
      expect(chitEn, contains('₹2,500'));
      expect(loanEn, contains('Sita Devi'));
      expect(loanEn, contains('₹1,000'));

      final loanTe = MessageTemplates.loanPaymentReceipt(
        customerName: 'Sita Devi',
        amountPaid: 1000,
        remainingBalance: 9000,
        paymentMode: 'CASH',
        lang: AppMessageLanguage.te,
      );
      expect(loanTe, contains('₹1,000'));
      expect(loanTe, contains('చెల్లింపు రసీదు'));
    });

    test('AppDateUtils.roundMoney and addMonthsClamped handle float drift and month-ends', () {
      expect(AppDateUtils.roundMoney(0.1 + 0.2), 0.3);
      expect(AppDateUtils.roundMoney(100.005), 100.01);
      expect(AppDateUtils.addMonthsClamped(DateTime(2025, 1, 31), 1), DateTime(2025, 2, 28));
      expect(AppDateUtils.addMonthsClamped(DateTime(2024, 1, 31), 1), DateTime(2024, 2, 29));
    });

    testWidgets('DeviceActions.pickAndCompressImage validates type/size and produces data URI',
        (tester) async {
      String? lastErr;
      addTearDown(() => DeviceActions.testImagePickOverride = null);

      late BuildContext capturedCtx;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) {
                capturedCtx = ctx;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Valid JPEG
      DeviceActions.testImagePickOverride = (_) async => (
            name: 'customer_photo.jpg',
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]),
          );
      final ok = await DeviceActions.pickAndCompressImage(
        capturedCtx,
        ImageSource.gallery,
        onError: (e) => lastErr = e,
      );
      expect(ok, isNotNull);
      expect(ok!.mimeType, 'image/jpeg');
      expect(ok.dataUri, startsWith('data:image/jpeg;base64,'));
      expect(lastErr, isNull);

      // Unsupported GIF
      DeviceActions.testImagePickOverride = (_) async => (
            name: 'anim.gif',
            bytes: Uint8List.fromList([0x47, 0x49, 0x46, 0x38]),
          );
      final badType = await DeviceActions.pickAndCompressImage(
        capturedCtx,
        ImageSource.gallery,
        onError: (e) => lastErr = e,
      );
      expect(badType, isNull);
      expect(lastErr, contains('Unsupported file type'));

      // Oversized > 10MB
      lastErr = null;
      DeviceActions.testImagePickOverride = (_) async => (
            name: 'huge.jpg',
            bytes: Uint8List(11 * 1024 * 1024),
          );
      final tooLarge = await DeviceActions.pickAndCompressImage(
        capturedCtx,
        ImageSource.camera,
        onError: (e) => lastErr = e,
      );
      expect(tooLarge, isNull);
      expect(lastErr, contains('too large'));
    });

    test('DioClient blocks write requests while offline without calling adapter', () async {
      final origAdapter = DioClient.instance.httpClientAdapter;
      var adapterCalled = false;
      addTearDown(() {
        ConnectivityService.instance.setOnlineForTesting(true);
        DioClient.instance.httpClientAdapter = origAdapter;
      });

      DioClient.instance.httpClientAdapter = _FakeDioAdapter((_) {
        adapterCalled = true;
        return (statusCode: 200, body: {'success': true});
      });

      ConnectivityService.instance.setOnlineForTesting(false);
      await expectLater(
        DioClient.instance.post('/collections', data: {'amount': 500}),
        throwsA(isA<DioException>().having(
          (e) => e.message,
          'message',
          contains('You are offline'),
        )),
      );
      expect(adapterCalled, isFalse);
    });

    testWidgets('CustomerAvatar shows valid data photo lightbox and animated fallback for null URL',
        (tester) async {
      // Valid 1x1 transparent PNG
      const samplePngDataUri =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(
            body: Column(
              children: [
                CustomerAvatar(
                  photoUrl: samplePngDataUri,
                  name: 'Lakshmi',
                  gender: 'FEMALE',
                  size: 56,
                ),
                CustomerAvatar(
                  photoUrl: null,
                  name: 'Raju',
                  gender: 'MALE',
                  size: 56,
                  animateFallback: true,
                ),
              ],
            ),
          ),
        ),
      );

      // Use fixed pump durations because animated fallback ticker loops continuously
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.broken_image), findsNothing);

      // Tap photo avatar -> opens lightbox zoom dialog
      await tester.tap(find.byType(Image));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.text('Lakshmi'), findsOneWidget);
    });

    test('DeviceActions.buildPdfBytes generates valid PDF with Rupee and Telugu glyphs', () async {
      final bytes = await DeviceActions.buildPdfBytes(
        title: 'రసీదు — Receipt',
        subtitle: 'Sita Devi',
        summaryRows: const [
          MapEntry('Amount Paid', '₹1,250'),
          MapEntry('Status', 'Paid'),
        ],
      );
      expect(bytes.length, greaterThan(500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('Debouncer collapses rapid calls within 400ms to single trailing execution', () async {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 120));
      var count = 0;
      String lastVal = '';
      debouncer.run(() {
        count++;
        lastVal = 'a';
      });
      debouncer.run(() {
        count++;
        lastVal = 'b';
      });
      debouncer.run(() {
        count++;
        lastVal = 'c';
      });
      await Future<void>.delayed(const Duration(milliseconds: 180));
      expect(count, 1);
      expect(lastVal, 'c');
    });

    test('DeviceActions.uploadPhotoMultipart uploads multipart FormData to /upload/photo and returns CDN URL',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com/api'));
      String? capturedPath;
      String? capturedMethod;
      String? capturedContentType;
      bool hadPhotoField = false;

      dio.httpClientAdapter = _FakeDioAdapter((opts) {
        capturedPath = opts.path;
        capturedMethod = opts.method;
        capturedContentType = opts.contentType;
        if (opts.data is FormData) {
          final fd = opts.data as FormData;
          hadPhotoField = fd.files.any((e) => e.key == 'photo');
        }
        return (
          statusCode: 201,
          body: {
            'success': true,
            'url': 'https://res.cloudinary.com/demo/image/upload/v1/chitsys/avatars/sample.jpg',
          },
        );
      });

      final picked = PickedPhotoResult(
        dataUri: 'data:image/jpeg;base64,/9j/4AAQ',
        filePath: '',
        bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]),
        mimeType: 'image/jpeg',
      );
      ConnectivityService.instance.setOnlineForTesting(true);

      final uploadedUrl = await DeviceActions.uploadPhotoMultipart(
        dio: dio,
        endpoint: '/upload/photo',
        photo: picked,
      );

      expect(capturedPath, '/upload/photo');
      expect(capturedMethod, 'POST');
      expect(capturedContentType?.startsWith('multipart/form-data'), isTrue);
      expect(hadPhotoField, isTrue);
      expect(
        uploadedUrl,
        'https://res.cloudinary.com/demo/image/upload/v1/chitsys/avatars/sample.jpg',
      );
    });

    testWidgets('PhotoPickerField triggers gender selection and Remove photo callback cleanly',
        (tester) async {
      String? currentUrl =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      String? currentGender;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PhotoPickerField(
                label: 'Customer Photo',
                photoUrl: currentUrl,
                name: 'Lakshmi',
                gender: currentGender,
                onPhotoChanged: (v) => setState(() => currentUrl = v),
                onGenderChanged: (g) => setState(() => currentGender = g),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Customer Photo'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);

      await tester.tap(find.text('Female'));
      await tester.pump();
      expect(currentGender, 'FEMALE');

      await tester.tap(find.text('Remove'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(currentUrl, isNull);
      expect(find.text('Remove'), findsNothing);
    });
  });
}
