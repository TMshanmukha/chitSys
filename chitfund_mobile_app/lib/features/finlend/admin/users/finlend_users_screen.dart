import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../shared/finlend_widgets.dart';

/// FinLend Pro Users, Staff & RBAC Permission Management (`/interest/more/users` & `/interest/more/agents`).
class FinLendUsersScreen extends StatefulWidget {
  final VoidCallback onBack;

  const FinLendUsersScreen({super.key, required this.onBack});

  @override
  State<FinLendUsersScreen> createState() => _FinLendUsersScreenState();
}

class _FinLendUsersScreenState extends State<FinLendUsersScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _users = [];
  String _roleFilter = 'ALL'; // ALL | OWNER | AGENT | MANAGER | VIEWER
  String _searchQuery = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:users', 'users'],
      (_) {
        if (mounted) _loadUsers(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  Future<void> _loadUsers({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    try {
      final res = await DioClient.instance.get('/interest/users');
      if (res.data is Map && res.data['success'] == true) {
        _users = ((res.data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Error',
          message: FriendlyError.getMessage(err, 'Failed to load staff users.'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  String _genTempPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> _openAddEditModal({Map<String, dynamic>? editing}) async {
    final isEdit = editing != null;
    final nameCtrl = TextEditingController(text: editing?['full_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: editing?['phone']?.toString() ?? '');
    final userCtrl = TextEditingController(text: editing?['username']?.toString() ?? '');
    final areaCtrl = TextEditingController(text: editing?['assigned_area']?.toString() ?? '');
    final targetCtrl = TextEditingController(text: '${editing?['daily_target'] ?? 0}');
    final pwdCtrl = TextEditingController(text: isEdit ? '' : _genTempPassword());
    String role = (editing?['role']?.toString() ?? 'AGENT').toUpperCase();
    bool saving = false;
    String formErr = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottomInset),
            decoration: BoxDecoration(
              color: ctx.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: ctx.cardBorder),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.userPlus, size: 18, color: AppColors.indigo500),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(isEdit ? 'Edit Staff Account' : 'Add Staff / Agent',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: ctx.textPrimary)),
                      ),
                      IconButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  if (formErr.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(formErr,
                        style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name *'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: userCtrl,
                          readOnly: isEdit,
                          decoration: const InputDecoration(labelText: 'Username *'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'Phone *'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: ['OWNER', 'MANAGER', 'AGENT', 'VIEWER'].contains(role)
                        ? role
                        : 'AGENT',
                    decoration: const InputDecoration(labelText: 'FinLend Role'),
                    items: const [
                      DropdownMenuItem(value: 'AGENT', child: Text('AGENT (Field Collector)')),
                      DropdownMenuItem(value: 'MANAGER', child: Text('MANAGER (Operations)')),
                      DropdownMenuItem(value: 'OWNER', child: Text('OWNER (Full Access)')),
                      DropdownMenuItem(value: 'VIEWER', child: Text('VIEWER (Read-Only)')),
                    ],
                    onChanged: (v) => setModalState(() => role = v ?? 'AGENT'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: areaCtrl,
                          decoration: const InputDecoration(labelText: 'Assigned Area'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: targetCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Daily Target (₹)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: pwdCtrl,
                          decoration: InputDecoration(
                            labelText: isEdit
                                ? 'Reset Password (Optional)'
                                : 'Temporary Password *',
                          ),
                        ),
                      ),
                      if (!isEdit) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () =>
                              setModalState(() => pwdCtrl.text = _genTempPassword()),
                          child: const Text('Regen'),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty ||
                                userCtrl.text.trim().isEmpty) {
                              setModalState(() => formErr = 'Name and username are required.');
                              return;
                            }
                            if (!isEdit && pwdCtrl.text.trim().length < 4) {
                              setModalState(
                                  () => formErr = 'Temporary password must be 4+ characters.');
                              return;
                            }
                            setModalState(() {
                              saving = true;
                              formErr = '';
                            });
                            try {
                              final res = isEdit
                                  ? await DioClient.instance.put(
                                      '/interest/users/${editing['user_id']}',
                                      data: {
                                        'full_name': nameCtrl.text.trim(),
                                        'phone': phoneCtrl.text.trim(),
                                        'role': role,
                                        'assigned_area': areaCtrl.text.trim(),
                                        'daily_target': targetCtrl.text.trim(),
                                        if (pwdCtrl.text.trim().isNotEmpty)
                                          'password': pwdCtrl.text.trim(),
                                      },
                                    )
                                  : await DioClient.instance.post(
                                      '/interest/users',
                                      data: {
                                        'full_name': nameCtrl.text.trim(),
                                        'username': userCtrl.text.trim(),
                                        'phone': phoneCtrl.text.trim(),
                                        'role': role,
                                        'temp_password': pwdCtrl.text.trim(),
                                        'assigned_area': areaCtrl.text.trim(),
                                        'daily_target': targetCtrl.text.trim(),
                                      },
                                    );
                              if (res.data is Map && res.data['success'] == true) {
                                if (ctx.mounted) Navigator.pop(ctx);
                                _loadUsers(isManual: true);
                              }
                            } catch (err) {
                              setModalState(() {
                                saving = false;
                                formErr = FriendlyError.getMessage(
                                    err, 'Failed to save staff account.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.indigo600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: Text(saving ? 'Saving...' : (isEdit ? 'Save Changes' : 'Create User')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    userCtrl.dispose();
    areaCtrl.dispose();
    targetCtrl.dispose();
    pwdCtrl.dispose();
  }

  Future<void> _openUserDetailModal(Map<String, dynamic> user) async {
    Map<String, dynamic>? detail;
    bool loading = true;
    bool fetchStarted = false;
    bool showPerms = true;
    String? permErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!fetchStarted && loading && detail == null) {
            fetchStarted = true;
            DioClient.instance.get('/interest/users/${user['user_id']}').then((res) {
              if (!ctx.mounted) return;
              if (res.data is Map && res.data['success'] == true) {
                setModalState(() {
                  detail = Map<String, dynamic>.from((res.data['data'] as Map?) ?? {});
                  loading = false;
                });
              }
            }).catchError((_) {
              if (ctx.mounted) {
                setModalState(() {
                  detail = Map<String, dynamic>.from(user);
                  loading = false;
                });
              }
            });
          }

          final d = detail ?? user;
          final perms = Map<String, dynamic>.from((d['permissions'] as Map?) ?? {});
          final assignedLoans = (d['assignedLoans'] as List<dynamic>?) ?? [];
          final isOwner = (d['role']?.toString().toUpperCase() ?? '') == 'OWNER';
          final isActive = d['is_active'] != false && d['is_active'] != 0;

          Future<void> togglePerm(String key, bool val) async {
            final updated = {...perms, key: val};
            final prev = Map<String, dynamic>.from(perms);
            setModalState(() {
              detail = {...d, 'permissions': updated};
              permErr = null;
            });
            try {
              await DioClient.instance.put(
                '/interest/users/${d['user_id']}',
                data: {'permissions': updated},
              );
            } catch (e) {
              setModalState(() {
                detail = {...d, 'permissions': prev};
                permErr = FriendlyError.getMessage(e, 'Could not update permission.');
              });
            }
          }

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.88,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: ctx.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: ctx.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d['full_name'] ?? ''}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: ctx.textPrimary)),
                          Row(
                            children: [
                              RoleChip(role: d['role']?.toString() ?? 'AGENT'),
                              const SizedBox(width: 8),
                              Text('@${d['username']}',
                                  style: TextStyle(fontSize: 11, color: ctx.textMuted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(LucideIcons.x, color: ctx.textMuted),
                    ),
                  ],
                ),
                const Divider(),
                if (loading)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else
                  Expanded(
                    child: ListView(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _statMini('Today Collected',
                                  AppDateUtils.formatCurrency(d['today_collected_amount'])),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statMini(
                                  'Assigned Loans', '${assignedLoans.length} Active'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Loan Assignments Button
                        ElevatedButton.icon(
                          onPressed: () => _openAssignLoansModal(
                            ctx,
                            d['user_id'],
                            d['full_name']?.toString() ?? 'Staff',
                            assignedLoans,
                            onSaved: () {
                              setModalState(() {
                                detail = null;
                                loading = true;
                              });
                              _loadUsers(isManual: true);
                            },
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.indigo600,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.users, size: 15),
                          label: const Text('Manage Assignments'),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => setModalState(() => showPerms = !showPerms),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.shield,
                                  size: 16, color: AppColors.indigo500),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text('Granular Access Permissions',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: ctx.textPrimary)),
                              ),
                              Icon(
                                  showPerms
                                      ? LucideIcons.chevronUp
                                      : LucideIcons.chevronDown,
                                  size: 16),
                            ],
                          ),
                        ),
                        if (showPerms) ...[
                          const SizedBox(height: 6),
                          if (permErr != null) ...[
                            Container(
                              padding: const EdgeInsets.all(8),
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: AppColors.rose500.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(permErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 11.5, fontWeight: FontWeight.w600)),
                            ),
                          ],
                          PermissionSwitch(
                            label: 'Can Disburse Loans',
                            description: 'Create new loan accounts and schedules',
                            checked: perms['can_disburse_loans'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_disburse_loans', v),
                          ),
                          PermissionSwitch(
                            label: 'Can Collect Payments',
                            description: 'Record receipts and accept loan installments',
                            checked: perms['can_collect'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_collect', v),
                          ),
                          PermissionSwitch(
                            label: 'Can Edit Customers',
                            description: 'Register borrowers and modify customer KYC',
                            checked: perms['can_edit_customers'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_edit_customers', v),
                          ),
                          PermissionSwitch(
                            label: 'Can View Reports',
                            description: 'Access day books and business analytics',
                            checked: perms['can_view_reports'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_view_reports', v),
                          ),
                          PermissionSwitch(
                            label: 'Can Export Data',
                            description: 'Download CSV and PDF reports',
                            checked: perms['can_export'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_export', v),
                          ),
                          PermissionSwitch(
                            label: 'Can Approve Cash Handovers',
                            description: 'Acknowledge end-of-day cash from agents',
                            checked: perms['can_approve_cash'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('can_approve_cash', v),
                          ),
                          PermissionSwitch(
                            label: 'Manage Users & Staff',
                            description: 'Access staff directory and permissions',
                            checked: perms['manage_users'] == true,
                            disabled: isOwner,
                            onChanged: (v) => togglePerm('manage_users', v),
                          ),
                        ],
                        const Divider(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _openResetPwdDialog(d['user_id'], '${d['username']}'),
                                icon: const Icon(LucideIcons.keyRound, size: 14),
                                label: const Text('Reset Password',
                                    style: TextStyle(fontSize: 11)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final nextState = isActive ? 0 : 1;
                                  final ok = await ConfirmModal.show(
                                    ctx,
                                    title: isActive
                                        ? 'Deactivate Account?'
                                        : 'Activate Account?',
                                    message:
                                        'Change active login access for ${d['full_name']}?',
                                    confirmLabel:
                                        isActive ? 'Deactivate' : 'Activate',
                                    variant: isActive
                                        ? ConfirmVariant.danger
                                        : ConfirmVariant.success,
                                  );
                                  if (ok == true) {
                                    try {
                                      await DioClient.instance.patch(
                                        '/interest/users/${d['user_id']}/active',
                                        data: {'is_active': nextState},
                                      );
                                      if (!ctx.mounted) return;
                                      setModalState(() => detail = {...d, 'is_active': nextState});
                                      _loadUsers(isManual: true);
                                    } catch (e) {
                                      if (mounted) {
                                        ToastBanner.show(
                                          context,
                                          title: 'Update Failed',
                                          message: FriendlyError.getMessage(e, 'Could not change account status.'),
                                          type: ToastType.error,
                                        );
                                      }
                                    }
                                  }
                                },
                                icon: Icon(
                                    isActive ? LucideIcons.circleAlert : LucideIcons.circleCheck,
                                    size: 14,
                                    color: isActive ? AppColors.rose600 : AppColors.emerald600),
                                label: Text(
                                  isActive ? 'Deactivate' : 'Activate',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color:
                                          isActive ? AppColors.rose600 : AppColors.emerald600),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openResetPwdDialog(dynamic userId, String username) async {
    final pwdCtrl = TextEditingController();
    bool saving = false;
    String? formErr;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => PopScope(
          canPop: !saving,
          child: AlertDialog(
            backgroundColor: ctx.cardBg,
            title: Text('Reset Password · @$username',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (formErr != null) ...[
                  Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: pwdCtrl,
                  decoration: const InputDecoration(labelText: 'New Temporary Password *'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (pwdCtrl.text.trim().length < 4) {
                          setDialogState(() => formErr = 'Password must be at least 4 characters.');
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          formErr = null;
                        });
                        try {
                          await DioClient.instance.post(
                            '/interest/users/$userId/reset-password',
                            data: {'new_password': pwdCtrl.text.trim()},
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ToastBanner.show(
                              context,
                              title: 'Password Reset',
                              message: 'Temporary password updated for @$username.',
                              type: ToastType.success,
                            );
                          }
                        } catch (e) {
                          final msg = FriendlyError.getMessage(e, 'Could not reset password.');
                          setDialogState(() {
                            saving = false;
                            formErr = msg;
                          });
                        }
                      },
                child: Text(saving ? 'Resetting...' : 'Reset'),
              ),
            ],
          ),
        ),
      ),
    );
    pwdCtrl.dispose();
  }

  Future<void> _openAssignLoansModal(
    BuildContext parentCtx,
    dynamic userId,
    String fullName,
    List<dynamic> currentAssigned, {
    required VoidCallback onSaved,
  }) async {
    List<Map<String, dynamic>> activeLoans = [];
    bool loading = true;
    bool fetchStarted = false;
    final selectedIds = <int>{
      for (final l in currentAssigned)
        if (int.tryParse('${l['loan_id'] ?? l['id']}') != null)
          int.parse('${l['loan_id'] ?? l['id']}'),
    };
    bool saving = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!fetchStarted && loading && activeLoans.isEmpty) {
            fetchStarted = true;
            DioClient.instance.get('/interest/loans?status=ACTIVE').then((res) {
              if (!ctx.mounted) return;
              final raw = res.data?['data'];
              final list = raw is Map
                  ? (raw['loans'] as List<dynamic>? ?? [])
                  : (raw as List<dynamic>? ?? []);
              setModalState(() {
                activeLoans = list.whereType<Map<String, dynamic>>().toList();
                loading = false;
              });
            }).catchError((e) {
              if (ctx.mounted) {
                setModalState(() {
                  loading = false;
                  formErr = FriendlyError.getMessage(e, 'Could not load active loans.');
                });
              }
            });
          }

          return PopScope(
            canPop: !saving,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.78,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: ctx.cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: ctx.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Assign Borrowers · $fullName',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15, color: ctx.textPrimary)),
                      ),
                      IconButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, size: 18, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  Text('Select active loan accounts for field collection',
                      style: TextStyle(fontSize: 11, color: ctx.textSecondary)),
                  if (formErr != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                      ),
                      child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                  const Divider(),
                  Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            itemCount: activeLoans.length,
                            itemBuilder: (_, idx) {
                              final l = activeLoans[idx];
                              final id = int.tryParse('${l['id']}');
                              if (id == null) return const SizedBox.shrink();
                              final checked = selectedIds.contains(id);
                              return CheckboxListTile(
                                value: checked,
                                dense: true,
                                title: Text('${l['customer_name']}',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: ctx.textPrimary)),
                                subtitle: Text(
                                  '#${l['loan_account_number']} • ${l['customer_phone']} • ${AppDateUtils.formatCurrency(l['installment_amount'])}',
                                  style: TextStyle(fontSize: 11, color: ctx.textMuted),
                                ),
                                onChanged: (v) => setModalState(() {
                                  if (v == true) {
                                    selectedIds.add(id);
                                  } else {
                                    selectedIds.remove(id);
                                  }
                                }),
                              );
                            },
                          ),
                  ),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setModalState(() {
                              saving = true;
                              formErr = null;
                            });
                            try {
                              await DioClient.instance.put(
                                '/interest/users/$userId/assign-customers',
                                data: {'loan_ids': selectedIds.toList()},
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              onSaved();
                            } catch (e) {
                              final msg = FriendlyError.getMessage(e, 'Could not save assignments.');
                              setModalState(() {
                                saving = false;
                                formErr = msg;
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.indigo600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: Text(saving ? 'Saving...' : 'Save ${selectedIds.length} Assignments'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statMini(String label, String val) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          Text(val,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _users.where((u) {
      if (_roleFilter != 'ALL' && u['role']?.toString().toUpperCase() != _roleFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return '${u['full_name']} ${u['username']} ${u['phone']} ${u['assigned_area']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _loadUsers(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 15),
                label: const Text('More', style: TextStyle(fontSize: 12)),
              ),
              const Spacer(),
              IconButton(
                onPressed: _refreshing ? null : () => _loadUsers(isManual: true),
                icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
              ElevatedButton.icon(
                onPressed: () => _openAddEditModal(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.indigo600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.userPlus, size: 15),
                label: const Text('Add Staff', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ALL', 'OWNER', 'MANAGER', 'AGENT', 'VIEWER'].map((r) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(r, style: const TextStyle(fontSize: 11)),
                    selected: _roleFilter == r,
                    onSelected: (_) => setState(() => _roleFilter = r),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search staff by name, username, phone, or area...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ...filtered.map((u) {
              final active = u['is_active'] != false && u['is_active'] != 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text('${u['full_name'] ?? ''}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                          color: context.textPrimary)),
                                  RoleChip(role: u['role']?.toString() ?? 'AGENT'),
                                  if (!active)
                                    const Text('INACTIVE',
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.rose600)),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '@${u['username']} · 📱 ${u['phone'] ?? 'No phone'}'
                                '${(u['assigned_area']?.toString().isNotEmpty ?? false) ? ' · 📍 ${u['assigned_area']}' : ''}',
                                style: TextStyle(fontSize: 11, color: context.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Today: ${AppDateUtils.formatCurrency(u['today_collected_amount'])} · ${u['assigned_customers_count'] ?? 0} assigned',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emerald600),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _openAddEditModal(editing: u),
                          child: const Text('Edit', style: TextStyle(fontSize: 11)),
                        ),
                        ElevatedButton(
                          onPressed: () => _openUserDetailModal(u),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.indigo600,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Manage', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
