import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../auth/presentation/auth_provider.dart';
import 'finlend_widgets.dart';

/// Change Password Modal for FinLend Pro (supports forced temporary-password reset).
/// Mirrors FinLendChangePasswordModal.jsx.
class FinLendChangePasswordModal extends ConsumerStatefulWidget {
  final bool forced;
  final VoidCallback onDone;

  const FinLendChangePasswordModal({
    super.key,
    this.forced = false,
    required this.onDone,
  });

  static Future<void> show(
    BuildContext context, {
    bool forced = false,
    VoidCallback? onDone,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (ctx) => PopScope(
        canPop: !forced,
        child: Dialog(
          backgroundColor: ctx.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: FinLendChangePasswordModal(
            forced: forced,
            onDone: () {
              if (Navigator.of(ctx).canPop()) {
                Navigator.of(ctx).pop();
              }
              onDone?.call();
            },
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<FinLendChangePasswordModal> createState() =>
      _FinLendChangePasswordModalState();
}

class _FinLendChangePasswordModalState
    extends ConsumerState<FinLendChangePasswordModal> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _showCurrent = false;
  bool _showNew = false;
  bool _loading = false;
  bool _success = false;
  String _error = '';

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = '');
    final newPass = _newCtrl.text;
    final confPass = _confirmCtrl.text;

    if (newPass.length < 4) {
      setState(() => _error = 'New password must be at least 4 characters long.');
      return;
    }
    if (newPass != confPass) {
      setState(() => _error = 'Passwords do not match. Please check and retry.');
      return;
    }

    setState(() => _loading = true);
    try {
      final res = await DioClient.instance.post(
        '/interest/users/change-password',
        data: {
          if (!widget.forced && _currentCtrl.text.isNotEmpty)
            'current_password': _currentCtrl.text,
          'new_password': newPass,
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        ref.read(authProvider.notifier).markPasswordChanged();
        setState(() => _success = true);
        await Future.delayed(const Duration(milliseconds: 1100));
        if (mounted) widget.onDone();
      } else {
        setState(() => _error =
            res.data?['message']?.toString() ?? 'Failed to update password.');
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(
            err,
            'Failed to update password. Please check your current password.',
          ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.indigo600.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(LucideIcons.lock, color: AppColors.indigo500, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.forced ? 'Set Your New Password' : 'Change Password',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      widget.forced
                          ? 'Your account was assigned a temporary password. Choose a private password before continuing.'
                          : 'Enter your current password and choose a secure new one.',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              if (!widget.forced)
                IconButton(
                  onPressed: _loading ? null : widget.onDone,
                  icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                ),
            ],
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.rose600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
              ),
              child: Text(_error, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
            ),
          ],
          if (_success) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.emerald600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.emerald500.withOpacity(0.35)),
              ),
              child: const Text(
                'Password updated successfully! Continuing...',
                style: TextStyle(
                  color: AppColors.emerald600,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!widget.forced) ...[
            TextField(
              controller: _currentCtrl,
              obscureText: !_showCurrent,
              decoration: InputDecoration(
                labelText: 'Current Password',
                suffixIcon: IconButton(
                  icon: Icon(_showCurrent ? LucideIcons.eyeOff : LucideIcons.eye, size: 17),
                  onPressed: () => setState(() => _showCurrent = !_showCurrent),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _newCtrl,
            obscureText: !_showNew,
            decoration: InputDecoration(
              labelText: 'New Password *',
              suffixIcon: IconButton(
                icon: Icon(_showNew ? LucideIcons.eyeOff : LucideIcons.eye, size: 17),
                onPressed: () => setState(() => _showNew = !_showNew),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _confirmCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Confirm Password *'),
          ),
          const SizedBox(height: 16),
          BigButton(
            label: widget.forced ? 'Save New Password' : 'Update Password',
            icon: LucideIcons.shieldCheck,
            loading: _loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
