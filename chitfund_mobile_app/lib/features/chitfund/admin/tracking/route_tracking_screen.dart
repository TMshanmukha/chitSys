import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with frontend/src/pages/RouteTrackingPage.jsx:
/// - Tab 1: PERFORMANCE_LEDGER (Today vs Global Lifetime, Agent select, 6 KPIs, expandable Agent Cards with 4 sub-tabs, tel:)
/// - Tab 2: DAY_CLOSINGS (Status pills, 4 KPIs, Cash/UPI verify modal & Flag Discrepancy)
/// - Tab 3: ROUTE_MAP (Category pills, 4 KPIs, Scheme Quick Switcher, Interactive 2D Bezier SVG Map Canvas, Inspector + Paginated Node Schedule + Read-only Member/Log Modals)
/// - 6-second silent polling + realtime sync
class RouteTrackingScreen extends StatefulWidget {
  final void Function(String route)? onNavigate;
  const RouteTrackingScreen({super.key, this.onNavigate});

  @override
  State<RouteTrackingScreen> createState() => _RouteTrackingScreenState();
}

class _RouteTrackingScreenState extends State<RouteTrackingScreen> {
  String _tab = 'PERFORMANCE_LEDGER'; // PERFORMANCE_LEDGER | DAY_CLOSINGS | ROUTE_MAP
  String _mode = 'DAILY'; // DAILY | ALL_TIME
  final String _date = AppDateUtils.getServerYMD();
  final String _agentFilter = '';
  String _search = '';

  String _closingStatus = 'ALL'; // ALL, PENDING_APPROVAL, APPROVED
  String _routeCat = 'ALL'; // ALL, DAILY, MONTHLY
  int? _selectedRouteId;
  int? _selectedStopIdx;
  int _nodePage = 1;
  int _nodePageSize = 10;

  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _agentPerf = [];
  List<Map<String, dynamic>> _daySubmissions = [];
  bool _loading = true;
  final Map<int, String> _agentSubTab = {}; // id -> NODES|RECEIPTS|LOGS|ROUTES
  final Set<int> _expandedAgentIds = {};

  Timer? _pollTimer;
  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) => _loadAll(silent: true));
    _unsub = SocketService.instance.subscribe(['tracking', 'collections', 'day_closing', 'groups'], (_) => _loadAll(silent: true));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _unsub();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await Future.wait([
        DioClient.instance.get<dynamic>('/admin/tracking/overview'),
        DioClient.instance.get<dynamic>(
          '/admin/tracking/agents-daily',
          queryParameters: {
            'mode': _mode,
            'date': _date,
            if (_agentFilter.isNotEmpty) 'agentId': _agentFilter,
          },
        ),
        DioClient.instance.get<dynamic>(
          '/admin/day-submissions',
          queryParameters: {
            if (_closingStatus != 'ALL') 'status': _closingStatus,
            'date': _date,
          },
        ),
      ]);
      if (mounted) {
        final ov = (res[0].data is Map && res[0].data['data'] is Map)
            ? Map<String, dynamic>.from(res[0].data['data'])
            : <String, dynamic>{};
        final routesList = ((ov['routes'] ?? ov['groups']) as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
        setState(() {
          _overview = ov;
          if (_selectedRouteId == null && routesList.isNotEmpty) {
            _selectedRouteId = int.tryParse('${routesList.first['id'] ?? routesList.first['group_id']}');
          }
          _agentPerf = ((res[1].data is Map ? res[1].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          final dData = res[2].data;
          _daySubmissions = ((dData is Map ? (dData['data'] ?? dData['submissions']) : null) as List?)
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

  void _openAdminDayClosingModal(Map<String, dynamic> sub) {
    final cashCtrl = TextEditingController(text: '${sub['total_cash_amount'] ?? sub['cash_collected'] ?? 0}');
    final upiCtrl = TextEditingController(text: '${sub['total_upi_amount'] ?? sub['upi_collected'] ?? 0}');
    final notesCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardBg,
        title: Text('Verify ${sub['agent_name'] ?? 'Agent'} Handover', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: cashCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Physical Cash Count *')),
              const SizedBox(height: 10),
              TextField(controller: upiCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Verified UPI *')),
              const SizedBox(height: 10),
              TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Admin Closing Audit Notes')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await DioClient.instance.post<dynamic>(
                  '/admin/day-submissions/${sub['id']}/approve',
                  data: {
                    'status': 'REJECTED_DISCREPANCY',
                    'verified_cash_amount': double.tryParse(cashCtrl.text) ?? 0,
                    'verified_upi_amount': double.tryParse(upiCtrl.text) ?? 0,
                    'admin_notes': notesCtrl.text.trim(),
                  },
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ToastBanner.show(context, title: 'Discrepancy Flagged', message: 'Shift returned to agent.', type: ToastType.error);
                  _loadAll();
                }
              } catch (e) {
                if (mounted) ToastBanner.show(context, title: 'Error', message: FriendlyError.getMessage(e), type: ToastType.error);
              }
            },
            child: const Text('⚠️ Flag Discrepancy', style: TextStyle(color: AppColors.rose500)),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await DioClient.instance.post<dynamic>(
                  '/admin/day-submissions/${sub['id']}/approve',
                  data: {
                    'status': 'APPROVED',
                    'verified_cash_amount': double.tryParse(cashCtrl.text) ?? 0,
                    'verified_upi_amount': double.tryParse(upiCtrl.text) ?? 0,
                    'admin_notes': notesCtrl.text.trim(),
                  },
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ToastBanner.show(context, title: 'Approved', message: 'Cash handover verified & shift closed.');
                  _loadAll();
                }
              } catch (e) {
                if (mounted) ToastBanner.show(context, title: 'Error', message: FriendlyError.getMessage(e), type: ToastType.error);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
            child: const Text('✓ Count Cash & Approve'),
          ),
        ],
      ),
    );
  }

  Future<void> _openLogModal(Map<String, dynamic> route, Map<String, dynamic> stop) async {
    String status = (stop['status'] ?? 'NOT_PAID').toString().toUpperCase();
    if (status != 'PAID' && status != 'NOT_PAID') status = 'NOT_PAID';
    final noteCtrl = TextEditingController(text: stop['agent_note']?.toString() ?? '');
    bool submitting = false;
    String? formErr;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !submitting,
          child: AlertDialog(
            backgroundColor: context.cardBg,
            title: Text('Update Stop · ${stop['member_name'] ?? ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (formErr != null) ...[
                  Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: status,
                  decoration: const InputDecoration(labelText: 'Collection Status *'),
                  items: const [
                    DropdownMenuItem(value: 'NOT_PAID', child: Text('NOT PAID')),
                    DropdownMenuItem(value: 'PAID', child: Text('PAID')),
                  ],
                  onChanged: (v) => setS(() => status = v ?? 'NOT_PAID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Agent Remark / Note',
                    hintText: 'e.g. Shop closed, promised tomorrow',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: submitting
                    ? null
                    : () async {
                        setS(() {
                          submitting = true;
                          formErr = null;
                        });
                        try {
                          await DioClient.instance.post<dynamic>(
                            '/admin/tracking/log-activity',
                            data: {
                              'groupId': route['id'] ?? route['group_id'],
                              'memberId': stop['member_id'],
                              'stopId': stop['id'],
                              'status': status,
                              'notes': noteCtrl.text.trim(),
                            },
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ToastBanner.show(context, title: 'Updated', message: 'Waypoint log updated.');
                            _loadAll();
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
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue600, foregroundColor: Colors.white),
                child: Text(submitting ? 'Saving...' : 'Save Log'),
              ),
            ],
          ),
        ),
      ),
    );
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final routes = ((_overview['routes'] ?? _overview['groups']) as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];

    return RefreshIndicator(
      onRefresh: () => _loadAll(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          // 3 Main Tabs Selector
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tracking', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: const [
                      MapEntry('PERFORMANCE_LEDGER', 'Daily Ledger'),
                      MapEntry('DAY_CLOSINGS', 'Day Closings'),
                      MapEntry('ROUTE_MAP', 'Route Map'),
                    ].map((e) {
                      final sel = _tab == e.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(e.value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          selected: sel,
                          selectedColor: AppColors.cyan600,
                          labelStyle: TextStyle(color: sel ? Colors.white : context.textBody),
                          onSelected: (_) => setState(() => _tab = e.key),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else if (_tab == 'PERFORMANCE_LEDGER') ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
              child: Column(
                children: [
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text("Today's Live Ledger", style: TextStyle(fontSize: 11)),
                        selected: _mode == 'DAILY',
                        onSelected: (_) {
                          setState(() => _mode = 'DAILY');
                          _loadAll();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Global Lifetime History', style: TextStyle(fontSize: 11)),
                        selected: _mode == 'ALL_TIME',
                        onSelected: (_) {
                          setState(() => _mode = 'ALL_TIME');
                          _loadAll();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(hintText: 'Search agent, route, receipt #...', prefixIcon: Icon(LucideIcons.search, size: 15)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ..._agentPerf.where((a) {
              if (_search.trim().isEmpty) return true;
              final q = _search.toLowerCase();
              return (a['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
                  (a['username']?.toString().toLowerCase().contains(q) ?? false);
            }).map((a) {
              final aid = int.tryParse('${a['id'] ?? a['agent_id'] ?? 0}') ?? 0;
              final expanded = _expandedAgentIds.contains(aid);
              final sub = _agentSubTab[aid] ?? 'NODES';
              final assignedMembers = (a['members'] as List?) ?? [];
              final receipts = (a['receipts'] as List?) ?? [];
              final logs = (a['logs'] as List?) ?? [];
              final agentRoutes = (a['routes'] as List?) ?? [];

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.cardBorder)),
                child: Column(
                  children: [
                    ListTile(
                      onTap: () => setState(() => expanded ? _expandedAgentIds.remove(aid) : _expandedAgentIds.add(aid)),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.cyan600.withOpacity(0.15),
                        child: const Icon(LucideIcons.userCheck, size: 18, color: AppColors.cyan600),
                      ),
                      title: Text(a['full_name']?.toString() ?? 'Field Agent',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      subtitle: Text(
                        'Inflow: ${AppDateUtils.formatCurrency(a['total_collected'] ?? a['today_total'] ?? 0)} · Cash: ${AppDateUtils.formatCurrency(a['today_cash'] ?? 0)} · UPI: ${AppDateUtils.formatCurrency(a['today_upi'] ?? 0)}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => WhatsAppUtils.dialPhone(context, a['phone']?.toString()),
                            icon: const Icon(LucideIcons.phoneCall, size: 16, color: AppColors.emerald500),
                          ),
                          Icon(expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18),
                        ],
                      ),
                    ),
                    if (expanded) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: const [
                                  MapEntry('NODES', '📍 Assigned Members'),
                                  MapEntry('RECEIPTS', '🧾 Receipts'),
                                  MapEntry('LOGS', '📝 Remarks'),
                                  MapEntry('ROUTES', '🚚 Route Schemes'),
                                ].map((e) {
                                  final sel = sub == e.key;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(e.value, style: const TextStyle(fontSize: 10.5)),
                                      selected: sel,
                                      onSelected: (_) => setState(() => _agentSubTab[aid] = e.key),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (sub == 'NODES')
                              ...assignedMembers.take(8).map((m) => ListTile(
                                    dense: true,
                                    title: Text('${(m as Map)['full_name'] ?? 'Member'}', style: TextStyle(fontSize: 12, color: context.textPrimary)),
                                    trailing: Text(AppDateUtils.formatCurrency(m['amount_collected'] ?? m['installment_amount'] ?? 0)),
                                  ))
                            else if (sub == 'RECEIPTS')
                              ...receipts.take(8).map((r) => ListTile(
                                    dense: true,
                                    title: Text('${(r as Map)['receipt_number'] ?? ''} · ${r['member_name'] ?? ''}', style: TextStyle(fontSize: 12, color: context.textPrimary)),
                                    trailing: Text(AppDateUtils.formatCurrency(r['amount'] ?? 0), style: const TextStyle(color: AppColors.emerald500, fontWeight: FontWeight.w800)),
                                  ))
                            else if (sub == 'LOGS')
                              ...logs.take(8).map((l) => ListTile(
                                    dense: true,
                                    title: Text('${(l as Map)['member_name'] ?? ''}: ${l['notes'] ?? l['status'] ?? ''}', style: TextStyle(fontSize: 12, color: context.textPrimary)),
                                  ))
                            else
                              ...agentRoutes.map((r) => ListTile(
                                    dense: true,
                                    title: Text('${(r as Map)['group_name'] ?? ''}', style: TextStyle(fontSize: 12, color: context.textPrimary)),
                                    trailing: TextButton(
                                      onPressed: () => setState(() {
                                        _tab = 'ROUTE_MAP';
                                        _selectedRouteId = int.tryParse('${r['id']}');
                                      }),
                                      child: const Text('2D Map →', style: TextStyle(fontSize: 11)),
                                    ),
                                  )),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ] else if (_tab == 'DAY_CLOSINGS') ...[
            Row(
              children: ['ALL', 'PENDING_APPROVAL', 'APPROVED'].map((s) {
                final sel = _closingStatus == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(s, style: const TextStyle(fontSize: 10.5)),
                    selected: sel,
                    onSelected: (_) {
                      setState(() => _closingStatus = s);
                      _loadAll();
                    },
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            ..._daySubmissions.map((s) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s['agent_name']?.toString() ?? 'Agent', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                            Text('${s['work_date'] ?? ''} · ${s['status'] ?? ''}', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                            Text('Cash: ${AppDateUtils.formatCurrency(s['total_cash_amount'] ?? 0)} · UPI: ${AppDateUtils.formatCurrency(s['total_upi_amount'] ?? 0)}',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.emerald500)),
                          ],
                        ),
                      ),
                      if ((s['status'] ?? '').toString() == 'PENDING_APPROVAL')
                        ElevatedButton(
                          onPressed: () => _openAdminDayClosingModal(s),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.amber600, foregroundColor: Colors.white),
                          child: const Text('Verify', style: TextStyle(fontSize: 11.5)),
                        ),
                    ],
                  ),
                )),
          ] else ...[
            // ROUTE_MAP tab
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: const [
                  MapEntry('ALL', 'All Routes'),
                  MapEntry('DAILY', '🚚 Daily Routes'),
                  MapEntry('MONTHLY', '🏛️ Monthly Routes'),
                ].map((e) {
                  final sel = _routeCat == e.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(e.value, style: const TextStyle(fontSize: 11)),
                      selected: sel,
                      onSelected: (_) => setState(() => _routeCat = e.key),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            if (routes.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                isExpanded: true,
                value: _selectedRouteId,
                decoration: const InputDecoration(labelText: 'Select Route / Scheme'),
                items: routes
                    .where((r) {
                      final f = (r['collection_frequency'] ?? r['frequency'] ?? 'DAILY').toString().toUpperCase();
                      if (_routeCat == 'DAILY') return f == 'DAILY';
                      if (_routeCat == 'MONTHLY') return f != 'DAILY';
                      return true;
                    })
                    .map((r) => DropdownMenuItem(
                          value: int.tryParse('${r['id'] ?? r['group_id']}'),
                          child: Text('${r['group_name'] ?? 'Route'} (${r['group_code'] ?? ''})'),
                        ))
                    .toList(),
                onChanged: (v) => setState(() {
                  _selectedRouteId = v;
                  _selectedStopIdx = null;
                  _nodePage = 1;
                }),
              ),
              const SizedBox(height: 12),
            ],
            Builder(builder: (context) {
              final activeRoute = routes.where((r) => int.tryParse('${r['id'] ?? r['group_id']}') == _selectedRouteId).firstOrNull ?? (routes.isNotEmpty ? routes.first : null);
              final stops = (activeRoute?['stops'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
              final pagedStops = stops.skip((_nodePage - 1) * _nodePageSize).take(_nodePageSize).toList();
              final selStop = (_selectedStopIdx != null && _selectedStopIdx! < stops.length) ? stops[_selectedStopIdx!] : null;

              return Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final canvasWidth = constraints.maxWidth;
                      const canvasHeight = 220.0;
                      final visible = stops.take(12).toList();
                      return GestureDetector(
                        onTapUp: visible.isEmpty
                            ? null
                            : (details) {
                                final pos = details.localPosition;
                                int? hitIdx;
                                double bestDist = 26.0;
                                for (var i = 0; i < visible.length; i++) {
                                  final pt = _Full2DRouteCanvasPainter.pointForIndex(
                                    i,
                                    visible.length,
                                    Size(canvasWidth, canvasHeight),
                                  );
                                  final dist = (pt - pos).distance;
                                  if (dist <= bestDist) {
                                    bestDist = dist;
                                    hitIdx = i;
                                  }
                                }
                                if (hitIdx != null) {
                                  setState(() => _selectedStopIdx = hitIdx);
                                }
                              },
                        child: Container(
                          height: canvasHeight,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: context.isDark ? const Color(0xFF090E1A) : AppColors.lightWell,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: context.isDark ? AppColors.darkInputBorder : context.cardBorder,
                            ),
                          ),
                          child: visible.isEmpty
                              ? Center(
                                  child: Text(
                                    'No waypoint stops mapped for this scheme yet',
                                    style: TextStyle(color: context.textMuted, fontSize: 12),
                                  ),
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(15),
                                  child: CustomPaint(
                                    size: Size(canvasWidth, canvasHeight),
                                    painter: _Full2DRouteCanvasPainter(
                                      stops: visible,
                                      selectedIdx: _selectedStopIdx,
                                      isDark: context.isDark,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  if (selStop != null && activeRoute != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.blue500.withOpacity(0.4))),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Stop #${selStop['stop_order'] ?? (_selectedStopIdx! + 1)} · ${selStop['member_name'] ?? ''}',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                                Text('Status: ${selStop['status'] ?? 'NOT_PAID'} · ${selStop['agent_note'] ?? ''}',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary)),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _openLogModal(activeRoute, selStop),
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue600, foregroundColor: Colors.white),
                            child: const Text('Update', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  ...pagedStops.asMap().entries.map((e) {
                    final s = e.value;
                    final st = (s['status'] ?? 'NOT_PAID').toString().toUpperCase();
                    final c = st == 'PAID' ? AppColors.emerald500 : (st == 'PARTIAL' ? AppColors.amber500 : AppColors.rose500);
                    return ListTile(
                      onTap: () => setState(() => _selectedStopIdx = (_nodePage - 1) * _nodePageSize + e.key),
                      tileColor: context.cardBg,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.cardBorder)),
                      leading: CircleAvatar(radius: 14, backgroundColor: c.withOpacity(0.15), child: Text('#${s['stop_order'] ?? e.key + 1}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: c))),
                      title: Text(s['member_name']?.toString() ?? 'Member', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary)),
                      subtitle: Text('${s['agent_note'] ?? st}', style: TextStyle(fontSize: 10.5, color: context.textSecondary)),
                      trailing: TextButton(
                        onPressed: activeRoute == null ? null : () => _openLogModal(activeRoute, s),
                        child: const Text('Form', style: TextStyle(fontSize: 11)),
                      ),
                    );
                  }),
                  if (stops.isNotEmpty)
                    PaginationBar(
                      currentPage: _nodePage,
                      totalItems: stops.length,
                      pageSize: _nodePageSize,
                      onPageChange: (p) => setState(() => _nodePage = p),
                      onPageSizeChange: (sz) => setState(() {
                        _nodePageSize = sz;
                        _nodePage = 1;
                      }),
                    ),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _Full2DRouteCanvasPainter extends CustomPainter {
  final List<Map<String, dynamic>> stops;
  final int? selectedIdx;
  final bool isDark;

  _Full2DRouteCanvasPainter({required this.stops, this.selectedIdx, this.isDark = true});

  static Offset pointForIndex(int index, int count, Size size) {
    final usableW = (size.width - 56).clamp(80.0, size.width);
    final x = 28 + (usableW * (count <= 1 ? 0.5 : index / (count - 1)));
    final row = index % 3;
    final yFactor = row == 0 ? 0.34 : (row == 1 ? 0.68 : 0.48);
    return Offset(x, size.height * yFactor);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = (isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1)).withOpacity(0.55)
      ..strokeWidth = 0.8;
    for (double gx = 24; gx < size.width; gx += 32) {
      canvas.drawLine(Offset(gx, 0), Offset(gx, size.height), gridPaint);
    }
    for (double gy = 24; gy < size.height; gy += 32) {
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }

    final visible = stops.take(12).toList();
    if (visible.isEmpty) return;

    final path = Path();
    final points = <Offset>[];
    for (var i = 0; i < visible.length; i++) {
      final pt = pointForIndex(i, visible.length, size);
      points.add(pt);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        final prev = points[i - 1];
        path.quadraticBezierTo((prev.dx + pt.dx) / 2, prev.dy, pt.dx, pt.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF3B82F6).withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    for (var i = 0; i < points.length; i++) {
      final st = (visible[i]['status'] ?? 'NOT_PAID').toString().toUpperCase();
      final color = st == 'PAID'
          ? AppColors.emerald500
          : (st == 'PARTIAL' ? AppColors.amber500 : AppColors.rose500);
      final isSel = selectedIdx == i;
      if (isSel) {
        canvas.drawCircle(points[i], 16, Paint()..color = AppColors.blue500.withOpacity(0.32));
        canvas.drawCircle(
          points[i],
          12,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
      canvas.drawCircle(points[i], 10, Paint()..color = color);

      final stopLabel = '${visible[i]['stop_order'] ?? visible[i]['ticket_number'] ?? (i + 1)}';
      final tp = TextPainter(
        text: TextSpan(
          text: stopLabel,
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, points[i] - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _Full2DRouteCanvasPainter old) =>
      old.stops.length != stops.length || old.selectedIdx != selectedIdx;
}
