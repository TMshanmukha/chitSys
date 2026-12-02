import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/notifications/notification_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import 'confirm_modal.dart';

/// Direct port of frontend/src/components/NotificationBell.jsx
/// Renders bell button with unread badge + mobile bottom sheet drawer with All/Unread tabs,
/// Mark read, Clear all, View Details deep links & Open Notification Center.
class NotificationBell extends ConsumerWidget {
  final VoidCallback onOpenCenter;
  final void Function(AppNotification notification)? onNotificationTap;

  const NotificationBell({
    super.key,
    required this.onOpenCenter,
    this.onNotificationTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationProvider);
    final unread = state.unreadCount;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: () => _openSheet(context, ref),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.isDark
                  ? AppColors.darkSlateCard.withOpacity(0.6)
                  : Colors.white.withOpacity(0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.cardBorder),
            ),
            child: Icon(
              LucideIcons.bell,
              size: 18,
              color: context.textBody,
            ),
          ),
        ),
        if (unread > 0)
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: AppColors.rose500,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.cardBg, width: 1.5),
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _openSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _NotificationSheet(
        onOpenCenter: () {
          Navigator.of(ctx).pop();
          onOpenCenter();
        },
        onTapItem: (n) {
          ref.read(notificationProvider.notifier).markAsRead(n.id);
          Navigator.of(ctx).pop();
          if (onNotificationTap != null) {
            onNotificationTap!(n);
          } else {
            onOpenCenter();
          }
        },
      ),
    );
  }
}

class _NotificationSheet extends ConsumerStatefulWidget {
  final VoidCallback onOpenCenter;
  final void Function(AppNotification) onTapItem;

  const _NotificationSheet({
    required this.onOpenCenter,
    required this.onTapItem,
  });

  @override
  ConsumerState<_NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends ConsumerState<_NotificationSheet> {
  String _tab = 'ALL'; // ALL | UNREAD

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);
    final items = state.notifications;
    final unreadCount = state.unreadCount;
    final filtered = _tab == 'UNREAD' ? items.where((n) => !n.isRead).toList() : items;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: context.textMuted.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(
                children: [
                  const Icon(LucideIcons.bell, size: 18, color: AppColors.blue500),
                  const SizedBox(width: 8),
                  Text(
                    'Notifications',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary),
                  ),
                  const SizedBox(width: 8),
                  if (unreadCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$unreadCount new',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.rose500),
                      ),
                    ),
                  const Spacer(),
                  if (unreadCount > 0)
                    TextButton(
                      onPressed: () => ref.read(notificationProvider.notifier).markAllAsRead(),
                      child: const Text('Mark read', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  if (items.isNotEmpty)
                    IconButton(
                      onPressed: () async {
                        final ok = await ConfirmModal.show(
                          context,
                          title: 'Clear Notifications?',
                          message: 'Remove all notifications from your alert feed?',
                          confirmLabel: 'Clear All',
                          variant: ConfirmVariant.danger,
                        );
                        if (ok == true) {
                          ref.read(notificationProvider.notifier).clearAll();
                        }
                      },
                      icon: const Icon(LucideIcons.trash2, size: 17, color: AppColors.rose500),
                      tooltip: 'Clear all',
                    ),
                ],
              ),
            ),

            // All vs Unread tabs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _TabChip(
                    label: 'All (${items.length})',
                    selected: _tab == 'ALL',
                    onTap: () => setState(() => _tab = 'ALL'),
                  ),
                  const SizedBox(width: 8),
                  _TabChip(
                    label: 'Unread ($unreadCount)',
                    selected: _tab == 'UNREAD',
                    onTap: () => setState(() => _tab = 'UNREAD'),
                  ),
                ],
              ),
            ),
            const Divider(height: 12),

            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.bell, size: 36, color: context.textMuted.withOpacity(0.5)),
                            const SizedBox(height: 10),
                            Text(
                              _tab == 'UNREAD' ? 'No unread notifications' : 'No notifications yet',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Live auctions, collections & payouts will alert here in real-time.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final n = filtered[i];
                        return InkWell(
                          onTap: () => widget.onTapItem(n),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: n.isRead ? context.wellBg : AppColors.blue500.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: n.isRead ? context.cardBorder : AppColors.blue500.withOpacity(0.3),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (!n.isRead)
                                      Container(
                                        width: 7,
                                        height: 7,
                                        margin: const EdgeInsets.only(right: 6),
                                        decoration: const BoxDecoration(
                                          color: AppColors.blue500,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        n.title,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: context.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      AppDateUtils.relativeTime(n.createdAt),
                                      style: TextStyle(fontSize: 10, color: context.textMuted),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n.message,
                                  style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'View Details →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.blue500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.cardBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onOpenCenter,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.cardBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'Open Notification Center',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: const Text('Done', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.blue600 : context.wellBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppColors.blue600 : context.cardBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : context.textSecondary,
          ),
        ),
      ),
    );
  }
}
