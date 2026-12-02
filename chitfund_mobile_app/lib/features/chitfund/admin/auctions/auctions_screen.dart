import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with frontend/src/pages/AuctionsPage.jsx
class AuctionsScreen extends StatefulWidget {
  const AuctionsScreen({super.key});

  @override
  State<AuctionsScreen> createState() => _AuctionsScreenState();
}

class _AuctionsScreenState extends State<AuctionsScreen> {
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _auctions = [];
  List<Map<String, dynamic>> _eligibleGroups = [];
  int? _selectedSchemeId;
  Map<String, dynamic> _breakdown = {};

  bool _loading = true;
  String _subFilter = 'ALL'; // ALL, UNPAID, PAID, PRIZED
  String _subSearch = '';
  String _globalSearch = '';
  int _subPage = 1;
  int _globalPage = 1;
  final int _pageSize = 10;

  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(['auctions', 'groups'], (_) => _loadData(silent: true));
  }

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await Future.wait([
        DioClient.instance.get<dynamic>('/admin/auctions'),
        DioClient.instance.get<dynamic>('/admin/groups'),
        DioClient.instance.get<dynamic>('/admin/auctions/summary'),
      ]);

      final allGroups = ((res[1].data is Map ? res[1].data['data'] : null) as List?)
              ?.whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList() ??
          [];
      final eligible = allGroups.where((g) {
        final ct = (g['chit_type'] ?? '').toString().toUpperCase();
        final freq = (g['collection_frequency'] ?? g['frequency'] ?? '').toString().toUpperCase();
        return ct == 'AUCTION_CHIT' || ct == 'DOUBLE_CHIT' || freq == 'MONTHLY';
      }).toList();

      int? targetId = _selectedSchemeId;
      if (targetId == null && eligible.isNotEmpty) {
        targetId = int.tryParse('${eligible.first['id']}');
      }

      Map<String, dynamic> breakdownData = {};
      if (targetId != null) {
        try {
          final bRes = await DioClient.instance.get<dynamic>('/admin/auctions/scheme/$targetId/breakdown');
          if (bRes.data is Map && bRes.data['data'] is Map) {
            breakdownData = Map<String, dynamic>.from(bRes.data['data']);
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _auctions = ((res[0].data is Map ? res[0].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _eligibleGroups = eligible;
          _selectedSchemeId = targetId;
          _breakdown = breakdownData;
          _summary = (res[2].data is Map && res[2].data['data'] is Map)
              ? Map<String, dynamic>.from(res[2].data['data'])
              : {};
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectScheme(int? groupId) async {
    setState(() {
      _selectedSchemeId = groupId;
      _subPage = 1;
    });
    if (groupId == null) return;
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/auctions/scheme/$groupId/breakdown');
      if (mounted && res.data is Map && res.data['data'] is Map) {
        setState(() => _breakdown = Map<String, dynamic>.from(res.data['data']));
      }
    } catch (_) {}
  }

  Future<void> _openConductModal() async {
    if (_eligibleGroups.isEmpty) {
      ToastBanner.show(context, title: 'No Eligible Schemes', message: 'Create an Auction or Double Chit scheme first.', type: ToastType.error);
      return;
    }
    int selGroupId = _selectedSchemeId ?? int.parse('${_eligibleGroups.first['id']}');
    List<Map<String, dynamic>> schemeMembers = [];
    int? winnerMemberId;
    final periodCtrl = TextEditingController(text: '1');
    final bidCtrl = TextEditingController(text: '0');
    final dateCtrl = TextEditingController(text: AppDateUtils.getServerYMD());
    final commPctCtrl = TextEditingController(text: '5');
    final notesCtrl = TextEditingController();
    bool enableDoubleDraw = false;
    int? draw2WinnerId;
    final draw2BidCtrl = TextEditingController(text: '0');
    bool includeReserve = false;
    bool loadedMembers = false;
    bool fetchingMembers = false;
    bool submitting = false;
    String? formErr;

    Future<void> fetchGroupMembers(int gid, StateSetter setS) async {
      if (fetchingMembers) return;
      fetchingMembers = true;
      try {
        final res = await DioClient.instance.get<dynamic>('/admin/groups/$gid');
        if (res.data is Map && res.data['data'] is Map) {
          final mems = ((res.data['data']['members']) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          setS(() {
            schemeMembers = mems;
            loadedMembers = true;
            fetchingMembers = false;
            winnerMemberId = null;
            draw2WinnerId = null;
          });
        } else {
          setS(() {
            loadedMembers = true;
            fetchingMembers = false;
          });
        }
      } catch (e) {
        setS(() {
          loadedMembers = true;
          fetchingMembers = false;
          formErr = FriendlyError.getMessage(e, 'Unable to load scheme members.');
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.modal))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          if (!loadedMembers && !fetchingMembers) {
            Future.microtask(() => fetchGroupMembers(selGroupId, setS));
          }
          final selGroup = _eligibleGroups.where((g) => int.tryParse('${g['id']}') == selGroupId).firstOrNull;
          final isDouble = (selGroup?['chit_type'] ?? '').toString().toUpperCase() == 'DOUBLE_CHIT';
          final pool = double.tryParse(
                '${selGroup?['total_pool_amount'] ?? selGroup?['total_chit_value'] ?? selGroup?['pool_amount'] ?? 0}',
              ) ??
              0;
          final commPct = double.tryParse(commPctCtrl.text) ?? 5;
          final bid = double.tryParse(bidCtrl.text) ?? 0;
          final commAmt = (pool * commPct) / 100;
          final netPrize = (pool - bid).clamp(0, pool);

          final validWinnerIds = schemeMembers
              .map((m) => int.tryParse('${m['member_id'] ?? m['id']}'))
              .whereType<int>()
              .toSet();
          final safeWinnerId =
              (winnerMemberId != null && validWinnerIds.contains(winnerMemberId)) ? winnerMemberId : null;
          final safeDraw2Id =
              (draw2WinnerId != null && validWinnerIds.contains(draw2WinnerId) && draw2WinnerId != safeWinnerId)
                  ? draw2WinnerId
                  : null;

          return PopScope(
            canPop: !submitting,
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.lg + 2, AppSpacing.lg, AppSpacing.lg + 2, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Conduct Auction', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        IconButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(), icon: Icon(LucideIcons.x, color: context.textMuted)),
                      ],
                    ),
                    if (formErr != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.rose500.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                        ),
                        child: Text(formErr!, style: const TextStyle(fontSize: 12.5, color: AppColors.rose500, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: selGroupId,
                      decoration: const InputDecoration(labelText: 'Select Chit Scheme *'),
                      items: _eligibleGroups
                          .map((g) => DropdownMenuItem(value: int.tryParse('${g['id']}'), child: Text('${g['group_name']} (${g['group_code']})')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null && v != selGroupId) {
                          setS(() {
                            selGroupId = v;
                            loadedMembers = false;
                            fetchingMembers = false;
                            winnerMemberId = null;
                            draw2WinnerId = null;
                            formErr = null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(child: TextField(controller: periodCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Period Number *'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: dateCtrl,
                            readOnly: true,
                            onTap: () async {
                              final p = await showDatePicker(context: context, initialDate: AppDateUtils.getServerDateIST(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                              if (p != null) setS(() => dateCtrl.text = AppDateUtils.ymd(p));
                            },
                            decoration: const InputDecoration(labelText: 'Auction Date *'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: safeWinnerId,
                      decoration: InputDecoration(labelText: fetchingMembers ? 'Loading Members...' : 'Winning Subscriber *'),
                      items: schemeMembers.map((m) {
                        final prized = m['is_prized'] == true || m['is_prized'] == 1;
                        final mid = int.tryParse('${m['member_id'] ?? m['id']}');
                        return DropdownMenuItem<int>(
                          value: mid,
                          enabled: !prized,
                          child: Text(
                            '#${m['ticket_number'] ?? '-'} ${m['full_name']}${prized ? ' (Already Won)' : ''}',
                            style: TextStyle(color: prized ? context.textMuted : context.textPrimary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (v) => setS(() {
                        winnerMemberId = v;
                        formErr = null;
                      }),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bidCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setS(() {}),
                            decoration: const InputDecoration(labelText: 'Bid Discount (₹) *'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: commPctCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setS(() {}),
                            decoration: const InputDecoration(labelText: 'Commission (%) *'),
                          ),
                        ),
                      ],
                    ),
                    if (isDouble) ...[
                      CheckboxListTile(
                        dense: true,
                        value: includeReserve,
                        title: const Text('Include Saved Reserve (Draw #1)', style: TextStyle(fontSize: 12)),
                        onChanged: (v) => setS(() => includeReserve = v ?? false),
                      ),
                      SwitchListTile(
                        dense: true,
                        value: enableDoubleDraw,
                        title: const Text('Enable Draw #2 Double Auction', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        onChanged: (v) => setS(() => enableDoubleDraw = v),
                      ),
                      if (enableDoubleDraw) ...[
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          value: safeDraw2Id,
                          decoration: const InputDecoration(labelText: 'Draw #2 Winner *'),
                          items: schemeMembers
                              .where((m) {
                                final mid = int.tryParse('${m['member_id'] ?? m['id']}');
                                final prized = m['is_prized'] == true || m['is_prized'] == 1;
                                return !prized && mid != safeWinnerId;
                              })
                              .map((m) => DropdownMenuItem<int>(
                                    value: int.tryParse('${m['member_id'] ?? m['id']}'),
                                    child: Text('#${m['ticket_number']} ${m['full_name']}'),
                                  ))
                              .toList(),
                          onChanged: (v) => setS(() => draw2WinnerId = v),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: draw2BidCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Draw #2 Bid Discount (₹)'),
                        ),
                      ],
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(color: context.wellBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                      child: Text(
                        'Pool: ${AppDateUtils.formatCurrency(pool)} · Comm: ${AppDateUtils.formatCurrency(commAmt)} · Net Prize: ${AppDateUtils.formatCurrency(netPrize)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.emerald500),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Auction Notes / Remarks')),
                    const SizedBox(height: AppSpacing.lg),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              if (safeWinnerId == null) {
                                setS(() => formErr = 'Please select a winning subscriber.');
                                return;
                              }
                              if (enableDoubleDraw && safeDraw2Id == null) {
                                setS(() => formErr = 'Please select Draw #2 winning subscriber.');
                                return;
                              }
                              final winnerRow = schemeMembers.cast<Map<String, dynamic>?>().firstWhere(
                                    (m) => int.tryParse('${m?['member_id'] ?? m?['id']}') == safeWinnerId,
                                    orElse: () => null,
                                  );
                              final winnerTicket = int.tryParse('${winnerRow?['ticket_number'] ?? 1}') ?? 1;

                              final draw2Row = safeDraw2Id != null
                                  ? schemeMembers.cast<Map<String, dynamic>?>().firstWhere(
                                        (m) => int.tryParse('${m?['member_id'] ?? m?['id']}') == safeDraw2Id,
                                        orElse: () => null,
                                      )
                                  : null;
                              final draw2Ticket = int.tryParse('${draw2Row?['ticket_number'] ?? 1}') ?? 1;

                              final ok = await ConfirmModal.show(
                                context,
                                title: 'Finalize Auction Round?',
                                message: 'Record Round #${periodCtrl.text} with Bid Discount ${AppDateUtils.formatCurrency(bid)}?',
                                confirmLabel: 'Finalize Auction',
                                variant: ConfirmVariant.primary,
                                icon: LucideIcons.gavel,
                              );
                              if (ok != true) return;

                              setS(() {
                                submitting = true;
                                formErr = null;
                              });
                              try {
                                Future<void> postAuction({bool forceShortfall = false}) async {
                                  await DioClient.instance.post<dynamic>(
                                    '/admin/auctions',
                                    data: {
                                      'group_id': selGroupId,
                                      'period_number': int.tryParse(periodCtrl.text.trim()) ?? 1,
                                      'draw_number': 1,
                                      'auction_type': isDouble ? 'DOUBLE_CHIT_DRAW' : 'AUCTION',
                                      'winning_member_id': safeWinnerId,
                                      'winning_ticket_number': winnerTicket,
                                      'bid_discount': bid,
                                      'auction_date': dateCtrl.text.trim(),
                                      'pool_source': includeReserve ? 'REGULAR_PLUS_RESERVE' : 'REGULAR',
                                      'custom_commission_percent': commPct,
                                      'conduct_draw2': enableDoubleDraw,
                                      if (enableDoubleDraw && safeDraw2Id != null)
                                        'draw2': {
                                          'winning_member_id': safeDraw2Id,
                                          'winning_ticket_number': draw2Ticket,
                                          'bid_discount': double.tryParse(draw2BidCtrl.text.trim()) ?? 0,
                                        },
                                      'notes': notesCtrl.text.trim(),
                                      if (forceShortfall) 'confirm_shortfall': true,
                                    },
                                  );
                                }

                                try {
                                  await postAuction();
                                } catch (err) {
                                  final errText = FriendlyError.getMessage(err, '');
                                  final raw = err.toString().toLowerCase();
                                  if ((raw.contains('shortfall') || errText.toLowerCase().contains('shortfall')) && mounted) {
                                    final proceedShortfall = await ConfirmModal.show(
                                      context,
                                      title: 'Shortfall Confirmation',
                                      message: 'Collection shortfall detected for this auction. Add shortage to admin and continue?',
                                      confirmLabel: 'Confirm & Continue',
                                      variant: ConfirmVariant.warning,
                                      icon: LucideIcons.circleAlert,
                                    );
                                    if (proceedShortfall != true) {
                                      setS(() => submitting = false);
                                      return;
                                    }
                                    await postAuction(forceShortfall: true);
                                  } else {
                                    rethrow;
                                  }
                                }

                                if (ctx.mounted) Navigator.of(ctx).pop();
                                if (mounted) {
                                  ToastBanner.show(context, title: 'Auction Finalized', message: 'Auction dividend and payout recorded.');
                                  _loadData();
                                }
                              } catch (e) {
                                setS(() {
                                  submitting = false;
                                  formErr = FriendlyError.getMessage(e, 'Failed to conduct auction.');
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.amber600, foregroundColor: Colors.white),
                      child: Text(submitting ? 'Finalizing...' : 'Conduct Auction', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    periodCtrl.dispose();
    bidCtrl.dispose();
    dateCtrl.dispose();
    commPctCtrl.dispose();
    notesCtrl.dispose();
    draw2BidCtrl.dispose();
  }

  Future<void> _openDisburseModal(Map<String, dynamic> auction) async {
    String method = 'NEFT_RTGS';
    final refCtrl = TextEditingController();
    bool saving = false;
    String? err;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !saving,
          child: AlertDialog(
            backgroundColor: context.cardBg,
            title: const Text('Prize Payout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (err != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm + 2),
                    decoration: BoxDecoration(
                      color: AppColors.rose500.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(err!, style: const TextStyle(color: AppColors.rose500, fontSize: 12)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: method,
                  decoration: const InputDecoration(labelText: 'Payment Method *'),
                  items: const [
                    DropdownMenuItem(value: 'NEFT_RTGS', child: Text('NEFT / RTGS')),
                    DropdownMenuItem(value: 'CHEQUE', child: Text('CHEQUE')),
                    DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                  ],
                  onChanged: (v) => setS(() => method = v ?? 'NEFT_RTGS'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'UTR Reference / Cheque # *',
                    hintText: 'e.g. UTR-9382019482 or CHQ-001294',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (refCtrl.text.trim().isEmpty) {
                          setS(() => err = 'Please enter UTR or Cheque reference number.');
                          return;
                        }
                        final confirm = await ConfirmModal.show(
                          context,
                          title: 'Confirm Payout?',
                          message: 'Mark prize payout as PAID via $method (${refCtrl.text.trim()})?',
                          confirmLabel: 'Mark Paid',
                          variant: ConfirmVariant.success,
                          icon: LucideIcons.coins,
                        );
                        if (confirm != true) return;
                        setS(() {
                          saving = true;
                          err = null;
                        });
                        try {
                          await DioClient.instance.put<dynamic>(
                            '/admin/auctions/${auction['id']}/payout',
                            data: {
                              'payout_status': 'DISBURSED',
                              'payment_method': method,
                              'payout_reference': refCtrl.text.trim(),
                            },
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ToastBanner.show(context, title: 'Updated', message: 'Prize payout updated.');
                            _loadData();
                          }
                        } catch (e) {
                          setS(() {
                            saving = false;
                            err = FriendlyError.getMessage(e, 'Failed to update payout.');
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                child: Text(saving ? 'Saving...' : 'Confirm Payout'),
              ),
            ],
          ),
        ),
      ),
    );
    refCtrl.dispose();
  }

  void _printVoucher(Map<String, dynamic> a) {
    DeviceActions.printKeyValueDocument(
      context: context,
      title: 'Auction Dividend Voucher',
      subtitle: '${a['group_name'] ?? ''} · Draw #${a['auction_month'] ?? a['period_number'] ?? 1}',
      summaryRows: [
        MapEntry('Prize Winner', '${a['winner_name'] ?? 'N/A'}'),
        MapEntry('Auction Date', AppDateUtils.formatDate(a['auction_date'])),
        MapEntry('Winning Bid Discount', AppDateUtils.formatCurrency(a['bid_amount'] ?? a['bid_discount'] ?? 0)),
        MapEntry('Foreman Commission', AppDateUtils.formatCurrency(a['foreman_commission'] ?? 0)),
        MapEntry('Dividend / Member', AppDateUtils.formatCurrency(a['dividend_per_member'] ?? 0)),
        MapEntry('Net Prize Payout', AppDateUtils.formatCurrency(a['net_prize_amount'] ?? a['net_payable_amount'] ?? a['payout_amount'] ?? 0)),
        MapEntry('Payout Status', '${a['payout_status'] ?? 'PENDING'}'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final schemeMembers = (_breakdown['members'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final filteredSubs = schemeMembers.where((m) {
      final prized = m['is_prized'] == true || m['is_prized'] == 1;
      final unpaid = (double.tryParse('${m['pending_amount'] ?? m['cycle_due'] ?? 0}') ?? 0) > 0.01;
      if (_subFilter == 'UNPAID' && !unpaid) return false;
      if (_subFilter == 'PAID' && unpaid) return false;
      if (_subFilter == 'PRIZED' && !prized) return false;
      if (_subSearch.trim().isNotEmpty) {
        final q = _subSearch.toLowerCase();
        return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
            (m['ticket_number']?.toString().contains(q) ?? false);
      }
      return true;
    }).toList();

    final filteredGlobal = _auctions.where((a) {
      if (_globalSearch.trim().isEmpty) return true;
      final q = _globalSearch.toLowerCase();
      return (a['group_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (a['winner_name']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final pagedSubs = filteredSubs.skip((_subPage - 1) * _pageSize).take(_pageSize).toList();
    final pagedGlobal = filteredGlobal.skip((_globalPage - 1) * _pageSize).take(_pageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Auctions & Dividends', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      Text('Reverse bidding & Double Chit pool reserve ledger', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _openConductModal,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.amber600, foregroundColor: Colors.white, elevation: 0),
                  icon: const Icon(LucideIcons.gavel, size: 15),
                  label: const Text('Conduct', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4 Global KPI Cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.0,
            children: [
              _AuctionKpi('Auctions Conducted', '${_summary['totalAuctions'] ?? _auctions.length}', AppColors.amber500),
              _AuctionKpi('Dividends Distributed', AppDateUtils.formatCurrency(_summary['totalDividends'] ?? 0), AppColors.emerald500),
              _AuctionKpi('Prize Money Awarded', AppDateUtils.formatCurrency(_summary['totalPrizeMoney'] ?? 0), AppColors.blue500),
              _AuctionKpi('Double Chit Pool Reserve', AppDateUtils.formatCurrency(_summary['totalReserve'] ?? 0), AppColors.violet600),
            ],
          ),
          const SizedBox(height: 14),

          // Section 1: Chit Scheme Transparency & Distribution Ledger
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Chit Scheme Transparency & Distribution Ledger',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 10),
                if (_eligibleGroups.isNotEmpty)
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: _selectedSchemeId,
                    decoration: const InputDecoration(labelText: 'Select Scheme'),
                    items: _eligibleGroups
                        .map((g) => DropdownMenuItem(value: int.tryParse('${g['id']}'), child: Text('${g['group_name']} (${g['group_code']})')))
                        .toList(),
                    onChanged: _selectScheme,
                  ),
                const SizedBox(height: 10),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    _subSearch = v;
                    _subPage = 1;
                  }),
                  decoration: const InputDecoration(hintText: 'Search subscriber...', prefixIcon: Icon(LucideIcons.search, size: 15)),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: const [
                      MapEntry('ALL', 'All Members'),
                      MapEntry('UNPAID', 'Unpaid Dues'),
                      MapEntry('PAID', 'Paid Installments'),
                      MapEntry('PRIZED', 'Prized'),
                    ].map((e) {
                      final sel = _subFilter == e.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(e.value, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                          selected: sel,
                          onSelected: (_) => setState(() {
                            _subFilter = e.key;
                            _subPage = 1;
                          }),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
                ...pagedSubs.map((m) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: context.wellBg, borderRadius: BorderRadius.circular(10), border: Border.all(color: context.cardBorder)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('#${m['ticket_number'] ?? '-'} ${m['full_name'] ?? 'Member'}',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary)),
                                Text('Dividend Credited: ${AppDateUtils.formatCurrency(m['dividend_credited'] ?? 0)}',
                                    style: TextStyle(fontSize: 10.5, color: context.textSecondary)),
                              ],
                            ),
                          ),
                          Text(
                            (m['is_prized'] == true || m['is_prized'] == 1) ? 'PRIZED' : 'OPEN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: (m['is_prized'] == true || m['is_prized'] == 1) ? AppColors.amber500 : AppColors.emerald500,
                            ),
                          ),
                        ],
                      ),
                    )),
                if (filteredSubs.isNotEmpty)
                  PaginationBar(
                    currentPage: _subPage,
                    totalItems: filteredSubs.length,
                    pageSize: _pageSize,
                    onPageChange: (p) => setState(() => _subPage = p),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Section 2: Global Auctions & Draws Ledger
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Global Auctions & Draws Ledger', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 8),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    _globalSearch = v;
                    _globalPage = 1;
                  }),
                  decoration: const InputDecoration(hintText: 'Search scheme, winner, ticket...', prefixIcon: Icon(LucideIcons.search, size: 15)),
                ),
                const SizedBox(height: 10),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else
                  ...pagedGlobal.map((a) {
                    final payoutStatus = (a['payout_status'] ?? 'PENDING').toString().toUpperCase();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: context.wellBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.cardBorder)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${a['group_name'] ?? 'Scheme'} · Draw #${a['auction_month'] ?? a['period_number'] ?? 1}',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (payoutStatus == 'DISBURSED' ? AppColors.emerald500 : AppColors.amber500).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(payoutStatus,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: payoutStatus == 'DISBURSED' ? AppColors.emerald500 : AppColors.amber500,
                                    )),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('Winner: ${a['winner_name'] ?? 'N/A'} · Bid: ${AppDateUtils.formatCurrency(a['bid_amount'] ?? 0)}',
                              style: TextStyle(fontSize: 11.5, color: context.textSecondary)),
                          Text('Net Prize: ${AppDateUtils.formatCurrency(a['net_prize_amount'] ?? a['payout_amount'] ?? 0)} · Dividend/Member: ${AppDateUtils.formatCurrency(a['dividend_per_member'] ?? 0)}',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.emerald500)),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _printVoucher(a),
                                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                                icon: const Icon(LucideIcons.printer, size: 13),
                                label: const Text('Voucher', style: TextStyle(fontSize: 11)),
                              ),
                              if (payoutStatus != 'DISBURSED') ...[
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () => _openDisburseModal(a),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.emerald600,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                    elevation: 0,
                                  ),
                                  child: const Text('Disburse', style: TextStyle(fontSize: 11)),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                if (filteredGlobal.isNotEmpty)
                  PaginationBar(
                    currentPage: _globalPage,
                    totalItems: filteredGlobal.length,
                    pageSize: _pageSize,
                    onPageChange: (p) => setState(() => _globalPage = p),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuctionKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _AuctionKpi(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: context.textMuted)),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
