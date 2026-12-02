import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with frontend/src/pages/HolidaysPage.jsx
class HolidaysScreen extends StatefulWidget {
  const HolidaysScreen({super.key});

  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  List<Map<String, dynamic>> _holidays = [];
  Map<String, dynamic> _todayStatus = {};
  bool _loading = true;
  DateTime _currentMonth = DateTime(
    AppDateUtils.getServerDateIST().year,
    AppDateUtils.getServerDateIST().month,
    1,
  );
  int? _deleteConfirmId;
  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(['holidays'], (_) => _loadData(silent: true));
  }

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/holidays');
      if (mounted && res.data is Map) {
        final payload = res.data['data'] is Map ? res.data['data'] as Map : res.data as Map;
        setState(() {
          _holidays = ((payload['holidays'] ?? res.data['data']) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _todayStatus = payload['todayStatus'] is Map ? Map<String, dynamic>.from(payload['todayStatus']) : {};
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDeclareModal([String? initialYmd]) async {
    final titleC = TextEditingController();
    final startC = TextEditingController(text: initialYmd ?? AppDateUtils.getServerYMD());
    final endC = TextEditingController(text: initialYmd ?? '');
    String type = 'FESTIVAL';
    final descC = TextEditingController();
    bool submitting = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !submitting,
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Declare Company Holiday', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                        icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (formErr != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                      ),
                      child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 10),
                  ],
                TextField(
                  controller: titleC,
                  decoration: const InputDecoration(
                    labelText: 'Holiday Title or Festival *',
                    hintText: 'e.g. Diwali Festival, Pongal, Independence Day',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: startC,
                        readOnly: true,
                        onTap: () async {
                          final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(startC.text) ?? AppDateUtils.getServerDateIST(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                          if (p != null) {
                            setS(() {
                              startC.text = AppDateUtils.ymd(p);
                              if (endC.text.isNotEmpty && endC.text.compareTo(startC.text) < 0) endC.text = startC.text;
                            });
                          }
                        },
                        decoration: const InputDecoration(labelText: 'Start Date *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: endC,
                        readOnly: true,
                        onTap: () async {
                          final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(endC.text) ?? AppDateUtils.getServerDateIST(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                          if (p != null) setS(() => endC.text = AppDateUtils.ymd(p));
                        },
                        decoration: const InputDecoration(labelText: 'End Date (Optional)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: type,
                  decoration: const InputDecoration(labelText: 'Holiday Type'),
                  items: const [
                    DropdownMenuItem(value: 'FESTIVAL', child: Text('FESTIVAL')),
                    DropdownMenuItem(value: 'NATIONAL', child: Text('NATIONAL')),
                    DropdownMenuItem(value: 'ADMIN_DECLARED', child: Text('ADMIN_DECLARED')),
                    DropdownMenuItem(value: 'EMERGENCY', child: Text('EMERGENCY')),
                    DropdownMenuItem(value: 'OTHER', child: Text('OTHER')),
                  ],
                  onChanged: (v) => setS(() => type = v ?? 'FESTIVAL'),
                ),
                const SizedBox(height: 10),
                TextField(controller: descC, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes / Description (Optional)')),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (titleC.text.trim().isEmpty) {
                            setS(() => formErr = 'Please provide a holiday or festival name.');
                            ToastBanner.show(context, title: 'Validation', message: 'Please provide a holiday or festival name.', type: ToastType.error);
                            return;
                          }
                          if (startC.text.trim().isEmpty) {
                            setS(() => formErr = 'Please select a valid start date.');
                            ToastBanner.show(context, title: 'Validation', message: 'Please select a valid start date.', type: ToastType.error);
                            return;
                          }
                          setS(() {
                            submitting = true;
                            formErr = null;
                          });
                          try {
                            await DioClient.instance.post<dynamic>(
                              '/admin/holidays',
                              data: {
                                'title': titleC.text.trim(),
                                'holiday_type': type,
                                'start_date': startC.text.trim(),
                                if (endC.text.trim().isNotEmpty) 'end_date': endC.text.trim(),
                                'description': descC.text.trim(),
                              },
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              ToastBanner.show(context, title: 'Holiday Declared', message: '${titleC.text.trim()} saved.');
                              _loadData();
                            }
                          } catch (e) {
                            final msg = FriendlyError.getMessage(e);
                            setS(() {
                              submitting = false;
                              formErr = msg;
                            });
                            if (mounted) ToastBanner.show(context, title: 'Error', message: msg, type: ToastType.error);
                          }
                        },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.sky600, foregroundColor: Colors.white),
                  child: Text(submitting ? 'Declaring...' : 'Declare Holiday', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
    titleC.dispose();
    startC.dispose();
    endC.dispose();
    descC.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isHolidayToday = _todayStatus['isHoliday'] == true;
    final holidayDates = {for (final h in _holidays) (h['holiday_date']?.toString().split('T').first ?? ''): h};
    final daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final firstWeekday = _currentMonth.weekday % 7;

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
                Text('Company Holidays', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.textPrimary)),
                ElevatedButton.icon(
                  onPressed: () => _openDeclareModal(),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.sky600, foregroundColor: Colors.white, elevation: 0),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text('Declare Holiday', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              const _PolicyKpi('Weekly Off Policy', 'Every Tuesday', AppColors.sky500),
              _PolicyKpi("Today's Status", isHolidayToday ? 'HOLIDAY' : 'WORKING DAY', isHolidayToday ? AppColors.amber500 : AppColors.emerald500),
              _PolicyKpi('Declared Holidays', '${_holidays.length}', AppColors.indigo500),
              const _PolicyKpi('Chit Installment Rule', 'Days Count Paused', AppColors.blue500),
            ],
          ),
          const SizedBox(height: 12),

          // Interactive Monthly Calendar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.cardBorder)),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1)), icon: const Icon(LucideIcons.chevronLeft, size: 18)),
                    Text('${_currentMonth.year}-${_currentMonth.month.toString().padLeft(2, '0')}', style: TextStyle(fontWeight: FontWeight.w800, color: context.textPrimary)),
                    IconButton(onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1)), icon: const Icon(LucideIcons.chevronRight, size: 18)),
                  ],
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 4, crossAxisSpacing: 4),
                  itemCount: firstWeekday + daysInMonth,
                  itemBuilder: (_, idx) {
                    if (idx < firstWeekday) return const SizedBox.shrink();
                    final day = idx - firstWeekday + 1;
                    final dt = DateTime(_currentMonth.year, _currentMonth.month, day);
                    final ymd = AppDateUtils.ymd(dt);
                    final isTue = dt.weekday == DateTime.tuesday;
                    final dec = holidayDates[ymd];
                    return InkWell(
                      onTap: () => _openDeclareModal(ymd),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        decoration: BoxDecoration(
                          color: dec != null
                              ? AppColors.amber500.withOpacity(0.22)
                              : (isTue ? AppColors.sky500.withOpacity(0.2) : context.wellBg),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: ymd == AppDateUtils.getServerYMD() ? AppColors.blue500 : context.cardBorder),
                        ),
                        alignment: Alignment.center,
                        child: Text('$day', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.textPrimary)),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Text('Declared Holidays (${_holidays.length})', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else
            ..._holidays.map((h) {
              final id = int.tryParse('${h['id']}') ?? 0;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(h['title']?.toString() ?? 'Holiday', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                          Text('${AppDateUtils.formatDate(h['holiday_date'])} · ${h['holiday_type'] ?? 'FESTIVAL'}',
                              style: TextStyle(fontSize: 11, color: context.textSecondary)),
                        ],
                      ),
                    ),
                    if (_deleteConfirmId == id) ...[
                      TextButton(
                        onPressed: () async {
                          try {
                            await DioClient.instance.delete<dynamic>('/admin/holidays/$id');
                            if (context.mounted) {
                              setState(() => _deleteConfirmId = null);
                              ToastBanner.show(context, title: 'Deleted', message: 'Holiday removed.');
                              _loadData();
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ToastBanner.show(
                                context,
                                title: 'Delete Failed',
                                message: FriendlyError.getMessage(e, 'Could not remove holiday.'),
                                type: ToastType.error,
                              );
                            }
                          }
                        },
                        child: const Text('Confirm', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.rose500)),
                      ),
                      IconButton(onPressed: () => setState(() => _deleteConfirmId = null), icon: const Icon(LucideIcons.x, size: 15)),
                    ] else
                      IconButton(
                        onPressed: () => setState(() => _deleteConfirmId = id),
                        icon: const Icon(LucideIcons.trash2, size: 16, color: AppColors.rose500),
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

class _PolicyKpi extends StatelessWidget {
  final String label;
  final String val;
  final Color color;
  const _PolicyKpi(this.label, this.val, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: context.textMuted)),
          Text(val, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
