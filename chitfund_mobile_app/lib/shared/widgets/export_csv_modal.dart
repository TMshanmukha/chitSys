import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Direct port of frontend/src/components/ExportCsvModal.jsx
class ExportCsvModal extends StatefulWidget {
  final String defaultFileName;
  final String title;
  final String description;
  final void Function(String finalFileName) onExport;

  const ExportCsvModal({
    super.key,
    this.defaultFileName = 'Export_Report',
    this.title = 'Export CSV Report',
    this.description = 'Enter a custom file name for your exported spreadsheet',
    required this.onExport,
  });

  static Future<void> show(
    BuildContext context, {
    String defaultFileName = 'Export_Report',
    String title = 'Export CSV Report',
    String description = 'Enter a custom file name for your exported spreadsheet',
    required void Function(String finalFileName) onExport,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF020617).withOpacity(0.60),
      builder: (ctx) => ExportCsvModal(
        defaultFileName: defaultFileName,
        title: title,
        description: description,
        onExport: onExport,
      ),
    );
  }

  @override
  State<ExportCsvModal> createState() => _ExportCsvModalState();
}

class _ExportCsvModalState extends State<ExportCsvModal> {
  late final TextEditingController _ctrl;
  String? _err;

  @override
  void initState() {
    super.initState();
    final base = widget.defaultFileName.replaceAll(RegExp(r'\.csv$', caseSensitive: false), '');
    _ctrl = TextEditingController(text: base);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _ctrl.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _err = 'Please enter a file name before exporting.');
      return;
    }
    final clean = trimmed.toLowerCase().endsWith('.csv') ? trimmed : '$trimmed.csv';
    Navigator.of(context).pop();
    widget.onExport(clean);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _ctrl.text.trim().isEmpty
        ? 'Report.csv'
        : (_ctrl.text.trim().toLowerCase().endsWith('.csv') ? _ctrl.text.trim() : '${_ctrl.text.trim()}.csv');

    return Dialog(
      backgroundColor: context.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.isDark ? AppColors.darkModalBorder : AppColors.lightBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.emerald500.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.fileSpreadsheet, color: AppColors.emerald500, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary),
                      ),
                      Text(
                        widget.description,
                        style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'File Name',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.textBody),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _ctrl,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _err = null),
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: 'Report_Name'),
            ),
            if (_err != null) ...[
              const SizedBox(height: 6),
              Text(_err!, style: const TextStyle(color: AppColors.rose500, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 8),
            Text(
              'Will save as: $preview',
              style: TextStyle(fontSize: 11, color: context.textMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: context.cardBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('Cancel', style: TextStyle(color: context.textBody)),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('Export CSV', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
