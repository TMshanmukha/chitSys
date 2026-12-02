import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/notifications/notification_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../shared/widgets/confirm_modal.dart';

/// 1:1 parity with frontend/src/pages/NotificationsPage.jsx across all 4 portals.
class NotificationsScreen extends ConsumerStatefulWidget {
  final void Function(String targetRoute)? onNavigate;
  final bool isAgentContext;
  final bool isFinLendContext;

  const NotificationsScreen({
    super.key,
    this.onNavigate,
    this.isAgentContext = false,
    this.isFinLendContext = false,
  });

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _filter = 'ALL'; // ALL, UNREAD, AUCTION, COLLECTION, ROUTE, SCHEME
  String _search = '';

  String _resolveActionLabel(String type) {
    if (widget.isFinLendContext && widget.isAgentContext) {
      switch (type) {
        case 'COLLECTION':
          return 'View Receipts';
        default:
          return "Go to Today's Route";
      }
    }
    if (widget.isAgentContext) {
      switch (type) {
        case 'AUCTION':
          return "View Today's Tasks";
        case 'COLLECTION':
          return 'View Collection History';
        case 'ROUTE':
          return 'Open Assigned Routes';
        case 'SCHEME':
          return 'View Assigned Routes';
        case 'MEMBER':
          return 'View Pending Dues';
        default:
          return "Go to Today's Tasks";
      }
    }
    if (widget.isFinLendContext) {
      switch (type) {
        case 'COLLECTION':
          return 'View Collections Ledger';
        case 'MEMBER':
          return 'View Borrowers';
        default:
          return 'Go to FinLend Home';
      }
    }
    switch (type) {
      case 'AUCTION':
        return 'View Auction Breakdown';
      case 'COLLECTION':
        return 'View Collections Ledger';
      case 'ROUTE':
        return 'Open Route Tracking';
      case 'SCHEME':
        return 'View Chit Schemes';
      case 'MEMBER':
        return 'View Enrolled Members';
      default:
        return 'Go to Operations Dashboard';
    }
  }

  String _resolveTargetRoute(AppNotification n) {
    if (widget.isFinLendContext && widget.isAgentContext) {
      if (n.type == 'COLLECTION') return '/interest/agent/receipts';
      return '/interest/agent/collections';
    }
    if (widget.isAgentContext) {
      if (n.type == 'COLLECTION') return '/agent/history';
      if (n.type == 'ROUTE' || n.type == 'SCHEME') return '/agent/routes';
      if (n.type == 'MEMBER') return '/agent/pending-dues';
      return '/agent/tasks';
    }
    if (widget.isFinLendContext) {
      if (n.type == 'COLLECTION') return '/interest/collect';
      if (n.type == 'MEMBER') return '/interest/customers';
      return '/interest/home';
    }
    if (n.link != null && n.link!.isNotEmpty) return n.link!;
    switch (n.type) {
      case 'AUCTION':
        return '/admin/auctions';
      case 'COLLECTION':
        return '/admin/collections';
      case 'ROUTE':
        return '/admin/tracking';
      case 'SCHEME':
        return '/admin/chit-groups';
      case 'MEMBER':
        return '/admin/members';
      default:
        return '/admin/dashboard';
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'AUCTION':
        return LucideIcons.coins;
      case 'COLLECTION':
        return LucideIcons.receipt;
      case 'ROUTE':
        return LucideIcons.compass;
      case 'SCHEME':
        return LucideIcons.layers;
      case 'MEMBER':
        return LucideIcons.users;
      default:
        return LucideIcons.bell;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'AUCTION':
        return AppColors.amber500;
      case 'COLLECTION':
        return AppColors.emerald500;
      case 'ROUTE':
        return AppColors.cyan600;
      case 'SCHEME':
        return AppColors.indigo500;
      case 'MEMBER':
        return AppColors.teal600;
      default:
        return AppColors.blue500;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);
    final all = state.notifications;
    final unread = all.where((n) => !n.isRead).length;
    final auctions = all.where((n) => n.type == 'AUCTION').length;
    final collections = all.where((n) => n.type == 'COLLECTION').length;
    final routes = all.where((n) => n.type == 'ROUTE').length;
    final schemes = all.where((n) => n.type == 'SCHEME').length;

    final filtered = all.where((n) {
      if (_filter == 'UNREAD' && n.isRead) return false;
      if (_filter != 'ALL' && _filter != 'UNREAD' && n.type != _filter) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        return n.title.toLowerCase().contains(q) || n.message.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: () => ref.read(notificationProvider.notifier).fetchNotifications(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
        children: [
          // Header Card + Actions
          Container(
            padding: const EdgeInsets.all(16),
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
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.blue500.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(LucideIcons.bell, size: 18, color: AppColors.blue500),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alerts',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary),
                          ),
                          Text(
                            'Real-time activity feed',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => ref.read(notificationProvider.notifier).fetchNotifications(),
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      label: const Text('Refresh', style: TextStyle(fontSize: 11.5)),
                    ),
                    if (unread > 0)
                      ElevatedButton.icon(
                        onPressed: () => ref.read(notificationProvider.notifier).markAllAsRead(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blue600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                        ),
                        icon: const Icon(LucideIcons.checkCheck, size: 14),
                        label: const Text('Mark All as Read', style: TextStyle(fontSize: 11.5)),
                      ),
                    if (all.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () async {
                          final ok = await ConfirmModal.show(
                            context,
                            title: 'Clear Notifications',
                            message: 'Are you sure you want to clear all notifications?',
                            confirmLabel: 'Clear Feed',
                            variant: ConfirmVariant.danger,
                          );
                          if (ok == true) {
                            await ref.read(notificationProvider.notifier).clearAll();
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.rose500,
                          side: BorderSide(color: AppColors.rose500.withOpacity(0.4)),
                        ),
                        icon: const Icon(LucideIcons.trash2, size: 14),
                        label: const Text('Clear Feed', style: TextStyle(fontSize: 11.5)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 6 KPI Summary Strip
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.65,
            children: [
              _MiniKpi('Total Feed', '${all.length}', AppColors.blue500),
              _MiniKpi('Unread Alerts', '$unread', AppColors.rose500),
              _MiniKpi('Auctions', '$auctions', AppColors.amber500),
              _MiniKpi('Collections', '$collections', AppColors.emerald500),
              _MiniKpi('Route Pings', '$routes', AppColors.cyan600),
              _MiniKpi('Chit Schemes', '$schemes', AppColors.indigo500),
            ],
          ),
          const SizedBox(height: 12),

          // Search + 6 Filter Pills
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: 'Search alerts, groups, receipts...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      icon: const Icon(LucideIcons.x, size: 15),
                      onPressed: () => setState(() => _search = ''),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ALL', 'UNREAD', 'AUCTION', 'COLLECTION', 'ROUTE', 'SCHEME'].map((key) {
                final sel = _filter == key;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(key, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                    selected: sel,
                    selectedColor: AppColors.blue600,
                    labelStyle: TextStyle(color: sel ? Colors.white : context.textBody),
                    onSelected: (_) => setState(() => _filter = key),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                children: [
                  const Icon(LucideIcons.circleCheck, size: 34, color: AppColors.emerald500),
                  const SizedBox(height: 8),
                  Text(
                    _search.isNotEmpty || _filter != 'ALL'
                        ? 'No matching notifications found'
                        : 'All caught up!',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Real-time collections, route updates, and auction notifications will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((n) {
              final accent = _colorForType(n.type);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: n.isRead ? context.cardBg : accent.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: n.isRead ? context.cardBorder : accent.withOpacity(0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(_iconForType(n.type), size: 17, color: accent),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AppDateUtils.relativeTime(n.createdAt)} · ${AppDateUtils.formatDate(n.createdAt)}',
                                style: TextStyle(fontSize: 10.5, color: context.textMuted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => ref.read(notificationProvider.notifier).toggleRead(n.id, !n.isRead),
                          icon: Icon(
                            n.isRead ? LucideIcons.eyeOff : LucideIcons.eye,
                            size: 16,
                            color: context.textMuted,
                          ),
                          tooltip: n.isRead ? 'Mark unread' : 'Mark read',
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          onPressed: () => ref.read(notificationProvider.notifier).deleteNotification(n.id),
                          icon: const Icon(LucideIcons.trash2, size: 16, color: AppColors.rose500),
                          tooltip: 'Delete',
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.wellBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Event Context & Details Explanation',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: context.textMuted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            n.message,
                            style: TextStyle(fontSize: 12, color: context.textBody),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onNavigate != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            if (!n.isRead) {
                              ref.read(notificationProvider.notifier).markAsRead(n.id);
                            }
                            widget.onNavigate!(_resolveTargetRoute(n));
                          },
                          icon: const Icon(LucideIcons.arrowRight, size: 14),
                          label: Text(
                            _resolveActionLabel(n.type),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniKpi(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: context.textMuted),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }
}
