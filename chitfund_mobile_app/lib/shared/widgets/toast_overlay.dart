import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_animations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

enum ToastType { success, error, info }

/// Direct port of frontend/src/components/Toast.jsx (4500ms auto-close, emerald/rose/blue).
class ToastBanner extends StatelessWidget {
  final String title;
  final String message;
  final ToastType type;
  final VoidCallback onClose;

  const ToastBanner({
    super.key,
    this.title = 'Notification',
    required this.message,
    this.type = ToastType.success,
    required this.onClose,
  });

  static void show(
    BuildContext context, {
    String title = 'Notification',
    required String message,
    ToastType type = ToastType.success,
    Duration? duration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 12,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: ToastBanner(
            title: title,
            message: message,
            type: type,
            onClose: () {
              if (entry.mounted) entry.remove();
            },
          ),
        ),
      ),
    );
    overlay.insert(entry);
    Future<void>.delayed(duration ?? AppAnimations.toastDuration, () {
      if (entry.mounted) entry.remove();
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    switch (type) {
      case ToastType.success:
        color = AppColors.emerald600;
        icon = LucideIcons.circleCheck;
      case ToastType.error:
        color = AppColors.rose600;
        icon = LucideIcons.circleAlert;
      case ToastType.info:
        color = AppColors.blue600;
        icon = LucideIcons.send;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(context.isDark ? 0.55 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: context.textPrimary),
                ),
                Text(
                  message,
                  style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(LucideIcons.x, size: 16, color: context.textMuted),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
