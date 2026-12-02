import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

enum BigButtonVariant { primary, success, secondary, danger }

/// Tactile FinLend Pro primary action button (`BigButton.jsx`).
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final BigButtonVariant variant;
  final IconData? icon;
  final bool loading;

  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BigButtonVariant.primary,
    this.icon,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    Color bg;
    Color fg;
    BorderSide? side;

    switch (variant) {
      case BigButtonVariant.success:
        bg = AppColors.emerald600;
        fg = Colors.white;
        break;
      case BigButtonVariant.secondary:
        bg = isDark ? AppColors.darkSlateHover : AppColors.lightWell;
        fg = context.textPrimary;
        side = BorderSide(color: context.cardBorder);
        break;
      case BigButtonVariant.danger:
        bg = AppColors.rose600.withOpacity(0.12);
        fg = isDark ? AppColors.rose400 : AppColors.rose600;
        side = BorderSide(color: AppColors.rose500.withOpacity(0.35));
        break;
      case BigButtonVariant.primary:
        bg = AppColors.indigo600;
        fg = Colors.white;
        break;
    }

    return SizedBox(
      height: 48,
      child: ElevatedButton.icon(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          side: side,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        icon: loading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            : (icon != null ? Icon(icon, size: 18) : const SizedBox.shrink()),
        label: Text(label),
      ),
    );
  }
}

/// Role pill (`OWNER` / `MANAGER` / `AGENT` / `VIEWER` — matches `RoleChip.jsx`).
class RoleChip extends StatelessWidget {
  final String role;

  const RoleChip({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final normalized = role.trim().isEmpty ? 'AGENT' : role.trim().toUpperCase();
    final isDark = context.isDark;

    Color color;
    switch (normalized) {
      case 'OWNER':
        color = isDark ? AppColors.purple300 : AppColors.purple600;
        break;
      case 'MANAGER':
        color = isDark ? AppColors.indigo300 : AppColors.indigo600;
        break;
      case 'VIEWER':
        color = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        break;
      default:
        color = isDark ? AppColors.emerald300 : AppColors.emerald600;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        normalized,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

/// Indigo permission toggle switch (`PermissionSwitch.jsx`).
class PermissionSwitch extends StatelessWidget {
  final String label;
  final String? description;
  final bool checked;
  final ValueChanged<bool> onChanged;
  final bool disabled;

  const PermissionSwitch({
    super.key,
    required this.label,
    this.description,
    required this.checked,
    required this.onChanged,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                if (description != null && description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: checked,
            activeTrackColor: AppColors.indigo600,
            onChanged: disabled ? null : onChanged,
          ),
        ],
      ),
    );
  }
}
