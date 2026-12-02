import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with frontend/src/pages/UsersPage.jsx (routes: /admin/users, /admin/agents)
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String _roleFilter = 'ALL'; // ALL | COLLECTION_AGENT | ADMIN
  String _search = '';
  int _page = 1;
  int _pageSize = 10;
  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(['agents', 'users', 'groups'], (_) => _loadData(silent: true));
  }

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/users');
      if (mounted) {
        setState(() {
          _users = ((res.data is Map ? res.data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> u) async {
    final active = u['is_active'] == 1 || u['is_active'] == true;
    final ok = await ConfirmModal.show(
      context,
      title: active ? 'Deactivate Account?' : 'Activate Account?',
      message: 'Confirm ${active ? "deactivating" : "activating"} ${u['full_name']} (@${u['username']})?',
      confirmLabel: active ? 'Deactivate Account' : 'Activate Account',
      variant: active ? ConfirmVariant.warning : ConfirmVariant.primary,
    );
    if (ok != true) return;
    try {
      await DioClient.instance.put<dynamic>('/admin/users/${u['id']}/status', data: {'is_active': !active});
      if (mounted) {
        ToastBanner.show(context, title: 'Updated', message: 'Account status updated.');
        _loadData();
      }
    } catch (e) {
      if (mounted) ToastBanner.show(context, title: 'Error', message: FriendlyError.getMessage(e), type: ToastType.error);
    }
  }

  Future<void> _openUserModal([Map<String, dynamic>? editing]) async {
    final nameC = TextEditingController(text: editing?['full_name']?.toString() ?? '');
    final userC = TextEditingController(text: editing?['username']?.toString() ?? '');
    final phoneC = TextEditingController(text: editing?['phone']?.toString() ?? '');
    final passC = TextEditingController();
    String role = (editing?['role']?.toString() ?? 'COLLECTION_AGENT');
    if (role != 'ADMIN' && role != 'COLLECTION_AGENT') role = 'COLLECTION_AGENT';
    bool saving = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.modal))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !saving,
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.lg + 2, AppSpacing.lg, AppSpacing.lg + 2, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(editing == null ? 'New Account' : 'Edit Account',
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      ),
                      IconButton(
                        onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                        icon: Icon(LucideIcons.x, color: context.textMuted),
                      ),
                    ],
                  ),
                  if (formErr != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                      ),
                      child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Full Name *', hintText: 'e.g. S. Venkatesh')),
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: userC, decoration: const InputDecoration(labelText: 'Username *', hintText: 'e.g. agent_venkat')),
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (10 digits) *', hintText: 'e.g. 9848012345')),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: passC,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: editing == null ? 'Password / PIN *' : 'New Password / PIN (Optional)',
                      hintText: 'Minimum 4 characters',
                    ),
                  ),
                  if (editing == null) ...[
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: role,
                      decoration: const InputDecoration(labelText: 'Account Role'),
                      items: const [
                        DropdownMenuItem(value: 'COLLECTION_AGENT', child: Text('Collection Agent (Route Staff)')),
                        DropdownMenuItem(value: 'ADMIN', child: Text('Administrator (Full Access)')),
                      ],
                      onChanged: (v) => setS(() => role = v ?? 'COLLECTION_AGENT'),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameC.text.trim().length < 2) {
                              setS(() => formErr = 'Full name is required.');
                              return;
                            }
                            if (userC.text.trim().length < 3) {
                              setS(() => formErr = 'Username must be at least 3 characters.');
                              return;
                            }
                            if (phoneC.text.trim().length < 10) {
                              setS(() => formErr = 'Valid 10-digit phone number is required.');
                              return;
                            }
                            if (editing == null && passC.text.length < 4) {
                              setS(() => formErr = 'Password must be at least 4 characters.');
                              return;
                            }
                            setS(() {
                              saving = true;
                              formErr = null;
                            });
                            try {
                              if (editing == null) {
                                await DioClient.instance.post<dynamic>(
                                  '/admin/users',
                                  data: {
                                    'full_name': nameC.text.trim(),
                                    'username': userC.text.trim(),
                                    'phone': phoneC.text.trim(),
                                    'password': passC.text,
                                    'role': role,
                                  },
                                );
                              } else {
                                await DioClient.instance.put<dynamic>(
                                  '/admin/users/${editing['id']}',
                                  data: {
                                    'full_name': nameC.text.trim(),
                                    'username': userC.text.trim(),
                                    'phone': phoneC.text.trim(),
                                    'is_active': editing['is_active'] ?? 1,
                                    if (passC.text.trim().length >= 4) 'password': passC.text.trim(),
                                  },
                                );
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) {
                                ToastBanner.show(context, title: 'Saved', message: editing == null ? 'Account created.' : 'Account updated.');
                                _loadData();
                              }
                            } catch (e) {
                              setS(() {
                                saving = false;
                                formErr = FriendlyError.getMessage(e, 'Failed to save user account.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.purple600, foregroundColor: Colors.white),
                    child: Text(saving ? 'Saving...' : (editing == null ? 'Create Account' : 'Save Changes'),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameC.dispose();
    userC.dispose();
    phoneC.dispose();
    passC.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final agentsCount = _users.where((u) => u['role'] == 'COLLECTION_AGENT').length;
    final activeCount = _users.where((u) => u['is_active'] == 1 || u['is_active'] == true).length;
    final adminsCount = _users.where((u) => u['role'] == 'ADMIN' || u['role'] == 'SUPER_ADMIN').length;

    final filtered = _users.where((u) {
      final r = u['role']?.toString() ?? '';
      if (_roleFilter == 'COLLECTION_AGENT' && r != 'COLLECTION_AGENT') return false;
      if (_roleFilter == 'ADMIN' && r != 'ADMIN' && r != 'SUPER_ADMIN') return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        return (u['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
            (u['username']?.toString().toLowerCase().contains(q) ?? false) ||
            (u['phone']?.toString().contains(q) ?? false);
      }
      return true;
    }).toList();
    final paged = filtered.skip((_page - 1) * _pageSize).take(_pageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Collection Agents & Staff', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                ElevatedButton.icon(
                  onPressed: () => _openUserModal(),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.purple600, foregroundColor: Colors.white, elevation: 0),
                  icon: const Icon(LucideIcons.userPlus, size: 15),
                  label: const Text('Add Staff', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _UserKpi('Collection Agents', '$agentsCount', AppColors.blue500)),
              const SizedBox(width: 8),
              Expanded(child: _UserKpi('Active Accounts', '$activeCount', AppColors.emerald500)),
              const SizedBox(width: 8),
              Expanded(child: _UserKpi('Administrators', '$adminsCount', AppColors.purple500)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _search = v;
              _page = 1;
            }),
            decoration: const InputDecoration(hintText: 'Search by name, username, phone...', prefixIcon: Icon(LucideIcons.search, size: 15)),
          ),
          const SizedBox(height: 8),
          Row(
            children: ['ALL', 'COLLECTION_AGENT', 'ADMIN'].map((r) {
              final sel = _roleFilter == r;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(r == 'COLLECTION_AGENT' ? 'Agents' : (r == 'ADMIN' ? 'Admins' : 'All'), style: const TextStyle(fontSize: 11)),
                  selected: sel,
                  onSelected: (_) => setState(() {
                    _roleFilter = r;
                    _page = 1;
                  }),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            ...paged.map((u) {
              final active = u['is_active'] == 1 || u['is_active'] == true;
              final isAgent = u['role'] == 'COLLECTION_AGENT';
              final todayTotal = double.tryParse('${u['today_total'] ?? 0}') ?? 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${u['full_name'] ?? 'User'} · @${u['username']}',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                              Text('📞 ${u['phone'] ?? 'N/A'} · Added: ${AppDateUtils.formatDate(u['created_at'])}',
                                  style: TextStyle(fontSize: 11, color: context.textSecondary)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: (isAgent ? AppColors.blue500 : AppColors.purple500).withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(isAgent ? 'Route Agent' : (u['role'] ?? 'ADMIN').toString(),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: isAgent ? AppColors.blue500 : AppColors.purple500)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          isAgent ? 'All Schemes (Open Pool)' : 'All Schemes Access',
                          style: TextStyle(fontSize: 11, color: context.textMuted),
                        ),
                        if (todayTotal > 0) ...[
                          const SizedBox(width: 8),
                          Text('Cash: ${AppDateUtils.formatCurrency(u['today_cash'] ?? 0)}',
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.emerald500)),
                          const SizedBox(width: 6),
                          Text('UPI: ${AppDateUtils.formatCurrency(u['today_upi'] ?? 0)}',
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.blue500)),
                        ],
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: () => _toggleStatus(u),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: (active ? AppColors.emerald500 : AppColors.rose500).withOpacity(0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              active ? 'Active' : 'Disabled',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? AppColors.emerald500 : AppColors.rose500),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openUserModal(u),
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          icon: const Icon(LucideIcons.squarePen, size: 13),
                          label: const Text('Edit', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          if (filtered.isNotEmpty)
            PaginationBar(
              currentPage: _page,
              totalItems: filtered.length,
              pageSize: _pageSize,
              onPageChange: (p) => setState(() => _page = p),
              onPageSizeChange: (sz) => setState(() {
                _pageSize = sz;
                _page = 1;
              }),
            ),
        ],
      ),
    );
  }
}

class _UserKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _UserKpi(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: context.textMuted)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
