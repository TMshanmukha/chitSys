import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/show_more_text.dart';

/// Immutable Security Audit Trail (`/admin/audit` & `/admin/logs`).
class AuditLogsScreen extends StatefulWidget {
  const AuditLogsScreen({super.key});

  @override
  State<AuditLogsScreen> createState() => _AuditLogsScreenState();
}

class _AuditLogsScreenState extends State<AuditLogsScreen> {
  List<dynamic> _logs = [];
  bool _loading = true;
  bool _refreshing = false;
  String _error = '';
  String _activeTab = 'LOGINS'; // LOGINS | ALL | OPERATIONS
  String _searchQuery = '';

  int _currentPage = 1;
  int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _fetchLogs();
  }

  Future<void> _fetchLogs({bool refresh = false}) async {
    if (refresh) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    setState(() => _error = '');

    try {
      final res = await DioClient.instance.get(
        '/admin/audit-logs',
        queryParameters: _activeTab == 'ALL' ? null : {'category': _activeTab},
      );
      if (res.data is Map && res.data['success'] == true) {
        _logs = (res.data['data'] as List<dynamic>?) ?? [];
      }
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Failed to load audit logs.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _filteredLogs {
    final q = _searchQuery.trim().toLowerCase();
    return _logs.whereType<Map<String, dynamic>>().where((l) {
      if (q.isEmpty) return true;
      return '${l['full_name']} ${l['username']} ${l['action']} ${l['ip_address']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  ({Color color, IconData icon, String label}) _badgeFor(String action) {
    if (action.contains('LOGIN_SUCCESS')) {
      return (color: AppColors.emerald600, icon: LucideIcons.keyRound, label: 'Login Successful');
    }
    if (action.contains('LOGIN_FAILURE') || action.contains('INVALID_CREDENTIALS')) {
      return (color: AppColors.rose600, icon: LucideIcons.circleX, label: 'Login Failed');
    }
    if (action.contains('ROLE_MISMATCH') || action.contains('INACTIVE_ACCOUNT')) {
      return (color: AppColors.amber600, icon: LucideIcons.triangleAlert, label: 'Access Restricted');
    }
    if (action.contains('LOGOUT')) {
      return (color: AppColors.blue600, icon: LucideIcons.lock, label: 'Signed Out');
    }
    return (
      color: AppColors.indigo500,
      icon: LucideIcons.fileText,
      label: action.replaceAll('_', ' '),
    );
  }

  void _openDetailsModal(Map<String, dynamic> log) {
    final action = log['action']?.toString() ?? 'N/A';
    final rawPayload = log['details'] ?? log['payload'] ?? log['metadata'];
    String prettyJson = '{}';
    if (rawPayload != null) {
      try {
        prettyJson = const JsonEncoder.withIndent('  ')
            .convert(rawPayload is String ? jsonDecode(rawPayload) : rawPayload);
      } catch (_) {
        prettyJson = rawPayload.toString();
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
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
                const Icon(LucideIcons.shield, size: 18, color: AppColors.blue600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Audit Event Inspection',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: Icon(LucideIcons.x, color: ctx.textMuted),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: ListView(
                children: [
                  _detailRow(ctx, 'Action', action),
                  _detailRow(ctx, 'Timestamp', AppDateUtils.formatDateTime(log['created_at'])),
                  _detailRow(ctx, 'Actor', '${log['full_name'] ?? log['username'] ?? 'System Admin'}'),
                  _detailRow(ctx, 'Role', '${log['role'] ?? 'SYSTEM'}'),
                  _detailRow(ctx, 'IP Address', '${log['ip_address'] ?? '127.0.0.1'}'),
                  _detailRow(ctx, 'Status', '${log['status'] ?? 'SUCCESS'}'),
                  const SizedBox(height: 8),
                  Text('User-Agent', style: TextStyle(fontSize: 10, color: ctx.textMuted)),
                  const SizedBox(height: 2),
                  ShowMoreText(text: log['user_agent']?.toString() ?? 'Standard Browser', maxChars: 65),
                  const SizedBox(height: 12),
                  Text('Raw Event Payload', style: TextStyle(fontSize: 10, color: ctx.textMuted)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ctx.wellBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ctx.cardBorder),
                    ),
                    child: SelectableText(
                      prettyJson,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: ctx.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(BuildContext ctx, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(fontSize: 12, color: ctx.textMuted)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ctx.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredLogs;
    final total = filtered.length;
    final start = ((_currentPage - 1) * _pageSize).clamp(0, total);
    final end = (start + _pageSize).clamp(0, total);
    final pageLogs = filtered.sublist(start, end);

    return RefreshIndicator(
      onRefresh: () => _fetchLogs(refresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.blue600, AppColors.indigo600],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.history, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Logs',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16, color: context.textPrimary),
                      ),
                      Text(
                        'Login events & activity trace',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _refreshing ? null : () => _fetchLogs(refresh: true),
                  icon: _refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('LOGINS', 'Logins & Access'),
                ('ALL', 'All Events'),
                ('OPERATIONS', 'Operations'),
              ].map((t) {
                final active = _activeTab == t.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      t.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: AppColors.blue600,
                    backgroundColor: context.wellBg,
                    onSelected: (_) {
                      setState(() {
                        _activeTab = t.$1;
                        _currentPage = 1;
                      });
                      _fetchLogs();
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _searchQuery = v;
              _currentPage = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Search actor name, username, action, or IP address...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rose600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_error, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
            ),
          ],

          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (pageLogs.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Center(
                child: Text(
                  'No audit logs found matching this filter.',
                  style: TextStyle(fontSize: 12, color: context.textMuted),
                ),
              ),
            )
          else ...[
            ...pageLogs.map((log) {
              final action = log['action']?.toString() ?? '';
              final badge = _badgeFor(action);
              final st = log['status']?.toString() ?? 'SUCCESS';
              final stColor = st == 'SUCCESS'
                  ? AppColors.emerald600
                  : st == 'WARNING'
                      ? AppColors.amber600
                      : AppColors.rose600;
              return InkWell(
                onTap: () => _openDetailsModal(log),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: badge.color.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(badge.icon, size: 12, color: badge.color),
                                const SizedBox(width: 4),
                                Text(
                                  badge.label,
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: badge.color),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: stColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              st,
                              style: TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.w800, color: stColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${log['full_name'] ?? log['username'] ?? 'System Admin'}'
                        '${log['username'] != null ? ' (@${log['username']})' : ''}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppDateUtils.formatDateTime(log['created_at'])} · IP: ${log['ip_address'] ?? '127.0.0.1'} · Role: ${(log['role']?.toString() ?? 'SYSTEM').replaceAll('_', ' ')}',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                      const SizedBox(height: 4),
                      ShowMoreText(
                        text: log['user_agent']?.toString() ?? 'Standard Browser',
                        maxChars: 35,
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 6),
            PaginationBar(
              currentPage: _currentPage,
              totalItems: total,
              pageSize: _pageSize,
              onPageChange: (p) => setState(() => _currentPage = p),
              onPageSizeChange: (sz) => setState(() {
                _pageSize = sz;
                _currentPage = 1;
              }),
            ),
          ],
        ],
      ),
    );
  }
}
