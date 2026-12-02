import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

/// ChitFund Pro System Configuration & Company Profile (`/admin/settings`).
/// Mirrors SettingsPage from frontend/src/pages/ModulePages.jsx (persists locally via SecureStorageService).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _companyNameCtrl = TextEditingController(text: 'ChitFund Pro Private Limited');
  final _branchCtrl = TextEditingController(text: 'Main Head Office, Station Road');
  final _phoneCtrl = TextEditingController(text: '+91 98765 43210');
  final _regNoCtrl = TextEditingController(text: 'AP/CHIT/2026/8842');
  final _emailCtrl = TextEditingController(text: 'support@chitfundpro.internal');
  final _commCtrl = TextEditingController(text: '5.0');
  final _maxDiscountCtrl = TextEditingController(text: '35.0');
  final _dailyDurCtrl = TextEditingController(text: '100');
  final _monthlyDurCtrl = TextEditingController(text: '20');

  bool _savedSuccess = false;
  bool _loaded = false;
  bool _appLockEnabled = false;
  String _msgLang = 'en';

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _companyNameCtrl.dispose();
    _branchCtrl.dispose();
    _phoneCtrl.dispose();
    _regNoCtrl.dispose();
    _emailCtrl.dispose();
    _commCtrl.dispose();
    _maxDiscountCtrl.dispose();
    _dailyDurCtrl.dispose();
    _monthlyDurCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final stored = await SecureStorageService.getCompanyConfig();
    final lock = await SecureStorageService.getAppLockEnabled();
    final lang = await SecureStorageService.getMessageLanguage();
    if (stored != null && mounted) {
      _companyNameCtrl.text = stored['companyName']?.toString() ?? _companyNameCtrl.text;
      _branchCtrl.text = stored['branchOffice']?.toString() ?? _branchCtrl.text;
      _phoneCtrl.text = stored['contactPhone']?.toString() ?? _phoneCtrl.text;
      _regNoCtrl.text = stored['registrationNumber']?.toString() ?? _regNoCtrl.text;
      _emailCtrl.text = stored['supportEmail']?.toString() ?? _emailCtrl.text;
      _commCtrl.text = stored['defaultForemanCommission']?.toString() ?? _commCtrl.text;
      _maxDiscountCtrl.text = stored['defaultMaxBidDiscount']?.toString() ?? _maxDiscountCtrl.text;
      _dailyDurCtrl.text = stored['defaultDailyDuration']?.toString() ?? _dailyDurCtrl.text;
      _monthlyDurCtrl.text = stored['defaultMonthlyDuration']?.toString() ?? _monthlyDurCtrl.text;
    }
    if (mounted) {
      setState(() {
        _appLockEnabled = lock;
        _msgLang = lang;
        _loaded = true;
      });
    }
  }

  Future<void> _handleSave() async {
    await SecureStorageService.saveCompanyConfig({
      'companyName': _companyNameCtrl.text.trim(),
      'branchOffice': _branchCtrl.text.trim(),
      'contactPhone': _phoneCtrl.text.trim(),
      'supportEmail': _emailCtrl.text.trim(),
      'registrationNumber': _regNoCtrl.text.trim(),
      'defaultForemanCommission': _commCtrl.text.trim(),
      'defaultMaxBidDiscount': _maxDiscountCtrl.text.trim(),
      'defaultDailyDuration': _dailyDurCtrl.text.trim(),
      'defaultMonthlyDuration': _monthlyDurCtrl.text.trim(),
      'enableWhatsAppAlerts': true,
      'autoReceiptNumbering': true,
    });
    MessageTemplates.setBusinessNames(
      chitName: _companyNameCtrl.text.trim(),
      lendingName: _companyNameCtrl.text.trim(),
    );
    await SecureStorageService.saveAppLockEnabled(_appLockEnabled);
    await SecureStorageService.saveMessageLanguage(_msgLang);
    MessageTemplates.setLanguage(_msgLang == 'te' ? AppMessageLanguage.te : AppMessageLanguage.en);
    if (!mounted) return;
    setState(() => _savedSuccess = true);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _savedSuccess = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        // Top Header Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'CONTROL PANEL & SYSTEM PARAMETERS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.blue600,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text('·', style: TextStyle(color: context.textMuted)),
                  const Text(
                    '● All Systems Operational',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Settings',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 18, color: context.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Configure company registration details, official contact info, and default chit scheme operating rules',
                style: TextStyle(fontSize: 12, color: context.textSecondary),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.save, size: 15),
                label: const Text('Save System Settings'),
              ),
            ],
          ),
        ),

        if (_savedSuccess) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.emerald600.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.emerald600.withOpacity(0.35)),
            ),
            child: const Row(
              children: [
                Icon(LucideIcons.circleCheck, size: 16, color: AppColors.emerald600),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Company settings and default rules updated successfully.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.emerald600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
        // Card 1: Business & Organization Profile
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.building2, size: 17, color: AppColors.blue600),
                  const SizedBox(width: 8),
                  Text(
                    'Company',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15, color: context.textPrimary),
                  ),
                ],
              ),
              const Divider(height: 20),
              TextField(
                controller: _companyNameCtrl,
                decoration: const InputDecoration(labelText: 'Legal Entity Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _branchCtrl,
                decoration: const InputDecoration(labelText: 'Branch Office / Head Office Location'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Helpline / Phone'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _regNoCtrl,
                      decoration: const InputDecoration(labelText: 'Chit Registration #'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Official Support Email'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        // Card 2: Default Chit Scheme Operating Rules
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.layers, size: 17, color: AppColors.purple600),
                  const SizedBox(width: 8),
                  Text(
                    'Default Rules',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15, color: context.textPrimary),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Foreman Commission (%)',
                        helperText: 'Default standard is 5.0%',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _maxDiscountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Max Bid Discount (%)',
                        helperText: 'Auction ceiling cap (e.g. 35.0%)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _dailyDurCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Daily Chit Duration (Days)',
                        helperText: 'Typical daily route cycle (100 days)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _monthlyDurCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Monthly Chit Duration (Months)',
                        helperText: 'Typical monthly tenure (20 months)',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        // Card 3: Receipt & Numbering Standard
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.receipt, size: 17, color: AppColors.amber600),
                  const SizedBox(width: 8),
                  Text(
                    'Receipt Rules',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15, color: context.textPrimary),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _standardBox('Receipt Format', 'REC-YYYYMMDD-XXXX', context.textPrimary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _standardBox('Member Identifier Format', 'MEM-XXXX', context.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _standardBox('Display Date Standard', 'DD/MM/YYYY', AppColors.blue600),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _standardBox('Daily Reconciliation', 'Live Sync Active', AppColors.emerald600),
                  ),
                ],
              ),
              if (!kIsWeb) ...[
                const Divider(height: 22),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _appLockEnabled,
                  onChanged: (v) async {
                    setState(() => _appLockEnabled = v);
                    await SecureStorageService.saveAppLockEnabled(v);
                  },
                  title: Text(
                    'Phone PIN / Biometric App Lock',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'Require device unlock when returning from background (default OFF)',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ),
                const SizedBox(height: 6),
              ] else
                const Divider(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'WhatsApp Message Language',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary),
                        ),
                        Text(
                          'Language for customer receipts & reminders',
                          style: TextStyle(fontSize: 11, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('English', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: 'te', label: Text('తెలుగు', style: TextStyle(fontSize: 11))),
                    ],
                    selected: {_msgLang},
                    onSelectionChanged: (s) async {
                      final next = s.first;
                      setState(() => _msgLang = next);
                      await SecureStorageService.saveMessageLanguage(next);
                      MessageTemplates.setLanguage(
                        next == 'te' ? AppMessageLanguage.te : AppMessageLanguage.en,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _standardBox(String label, String val, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          const SizedBox(height: 3),
          Text(
            val,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: valueColor),
          ),
        ],
      ),
    );
  }
}
