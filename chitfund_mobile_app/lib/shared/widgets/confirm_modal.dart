import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_animations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

enum ConfirmVariant { danger, warning, primary, success }

/// Direct port of frontend/src/components/ConfirmModal.jsx
class ConfirmModal extends StatelessWidget {
  final bool isOpen;
  final VoidCallback onClose;
  final VoidCallback onConfirm;
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final ConfirmVariant variant;
  final IconData? icon;
  final bool isLoading;
  final String? subtext;

  const ConfirmModal({
    super.key,
    required this.isOpen,
    required this.onClose,
    required this.onConfirm,
    this.title = 'Are you sure?',
    this.message = 'Please confirm if you want to proceed with this action.',
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.variant = ConfirmVariant.danger,
    this.icon,
    this.isLoading = false,
    this.subtext,
  });

  static Future<bool?> show(
    BuildContext context, {
    String title = 'Are you sure?',
    String message = 'Please confirm if you want to proceed with this action.',
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    ConfirmVariant variant = ConfirmVariant.danger,
    IconData? icon,
    String? subtext,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: const Color(0xFF020617).withOpacity(0.60),
      builder: (ctx) => _ConfirmDialogContent(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        variant: variant,
        icon: icon,
        subtext: subtext,
        onConfirm: () => Navigator.of(ctx).pop(true),
        onCancel: () => Navigator.of(ctx).pop(false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isOpen) return const SizedBox.shrink();
    return _ConfirmDialogContent(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      variant: variant,
      icon: icon,
      isLoading: isLoading,
      subtext: subtext,
      onConfirm: onConfirm,
      onCancel: onClose,
    );
  }
}

class _ConfirmDialogContent extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final ConfirmVariant variant;
  final IconData? icon;
  final bool isLoading;
  final String? subtext;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _ConfirmDialogContent({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.variant,
    this.icon,
    this.isLoading = false,
    this.subtext,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<_ConfirmDialogContent> createState() => _ConfirmDialogContentState();
}

class _ConfirmDialogContentState extends State<_ConfirmDialogContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: AppAnimations.confirmScale)..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final IconData defaultIcon;
    switch (widget.variant) {
      case ConfirmVariant.danger:
        accent = AppColors.rose600;
        defaultIcon = LucideIcons.circleAlert;
      case ConfirmVariant.warning:
        accent = AppColors.amber600;
        defaultIcon = LucideIcons.triangleAlert;
      case ConfirmVariant.primary:
        accent = AppColors.blue600;
        defaultIcon = LucideIcons.info;
      case ConfirmVariant.success:
        accent = AppColors.emerald600;
        defaultIcon = LucideIcons.circleCheck;
    }

    final anim = CurvedAnimation(parent: _ctrl, curve: AppAnimations.easeOutQuint);

    return Center(
      child: ScaleTransition(
        scale: Tween(begin: 0.93, end: 1.0).animate(anim),
        child: FadeTransition(
          opacity: anim,
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: context.isDark ? AppColors.darkModalBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(context.isDark ? 0.75 : 0.25),
                    blurRadius: 40,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(widget.icon ?? defaultIcon, color: accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.message,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: widget.isLoading ? null : widget.onCancel,
                        icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  if (widget.subtext != null && widget.subtext!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: context.wellBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: Text(
                        widget.subtext!,
                        style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: widget.isLoading ? null : widget.onCancel,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: context.cardBorder),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(
                            widget.cancelLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: context.textBody,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: widget.isLoading ? null : widget.onConfirm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          child: widget.isLoading
                              ? const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    ),
                                    SizedBox(width: 6),
                                    Text('Processing...', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                                  ],
                                )
                              : Text(
                                  widget.confirmLabel,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
