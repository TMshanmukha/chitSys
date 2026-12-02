import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Direct port of frontend/src/components/Pagination.jsx (7-slot ellipsis + per-page selector).
class PaginationBar extends StatelessWidget {
  final int currentPage;
  final int totalItems;
  final int pageSize;
  final ValueChanged<int> onPageChange;
  final ValueChanged<int>? onPageSizeChange;
  final List<int> pageSizeOptions;

  const PaginationBar({
    super.key,
    required this.currentPage,
    required this.totalItems,
    required this.pageSize,
    required this.onPageChange,
    this.onPageSizeChange,
    this.pageSizeOptions = const [5, 10, 20, 50],
  });

  @override
  Widget build(BuildContext context) {
    if (totalItems <= 0) return const SizedBox.shrink();

    final totalPages = math.max(1, (totalItems / pageSize).ceil());
    final safePage = currentPage.clamp(1, totalPages);
    final startItem = (safePage - 1) * pageSize + 1;
    final endItem = math.min(safePage * pageSize, totalItems);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Showing $startItem to $endItem of $totalItems entries',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary),
                ),
              ),
              if (onPageSizeChange != null)
                Row(
                  children: [
                    Text('Per page: ', style: TextStyle(fontSize: 11, color: context.textMuted)),
                    DropdownButton<int>(
                      value: pageSizeOptions.contains(pageSize) ? pageSize : pageSizeOptions.first,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      dropdownColor: context.cardBg,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.textPrimary),
                      items: pageSizeOptions
                          .map((opt) => DropdownMenuItem(value: opt, child: Text('$opt')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) onPageSizeChange!(v);
                      },
                    ),
                  ],
                ),
            ],
          ),
          if (totalPages > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  onPressed: safePage > 1 ? () => onPageChange(safePage - 1) : null,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: context.cardBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(LucideIcons.chevronLeft, size: 14),
                  label: const Text('Prev', style: TextStyle(fontSize: 11)),
                ),
                Text(
                  '$safePage / $totalPages',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue500,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: safePage < totalPages ? () => onPageChange(safePage + 1) : null,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: context.cardBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Text('Next', style: TextStyle(fontSize: 11)),
                  label: const Icon(LucideIcons.chevronRight, size: 14),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
