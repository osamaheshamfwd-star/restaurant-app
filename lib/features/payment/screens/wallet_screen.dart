import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:stackfood_multivendor_restaurant/common/widgets/custom_app_bar_widget.dart';
import 'package:stackfood_multivendor_restaurant/common/widgets/custom_loader_widget.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/controllers/commission_controller.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/domain/models/commission_model.dart';
import 'package:stackfood_multivendor_restaurant/helper/date_converter_helper.dart';
import 'package:stackfood_multivendor_restaurant/helper/price_converter_helper.dart';
import 'package:stackfood_multivendor_restaurant/util/dimensions.dart';
import 'package:stackfood_multivendor_restaurant/util/styles.dart';
import 'package:stackfood_multivendor_restaurant/common/widgets/paginated_list_view_widget.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/screens/commission_screen.dart';

/// Formats a raw ISO-8601 string to [dd/MM/yyyy  HH:mm] local time.
/// Falls back to the original string on any parse failure. Never throws.
String _formatIsoDate(String raw) {
  try {
    final dt = DateConverter.isoUtcStringToLocalTimeOnly(raw);
    return DateFormat('dd/MM/yyyy  HH:mm', 'en').format(dt);
  } catch (_) {
    return raw;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// WalletScreen — UI + summary data wired to CommissionController
// List data (debts/settlements tabs) wired in a separate step.
// ─────────────────────────────────────────────────────────────────────────────

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _debtScrollController = ScrollController();
  final ScrollController _settlementScrollController = ScrollController();

  // Date filter state — mirrors ReportController / SubscriptionController pattern.
  // Stored as 'yyyy-MM-dd' strings (null = no filter active).
  String? _from;
  String? _to;

  @override
  void initState() {
    super.initState();
    // initialIndex: 0 → "المستحق" is index 0 (right side in RTL) and active by default
    _tabController = TabController(length: 2, vsync: this, initialIndex: 0);
    // Fetch summary + both lists — same call pattern as CommissionScreen.initState()
    final c = Get.find<CommissionController>();
    c.getSummary();
    c.getDebts();
    c.getSettlements();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _debtScrollController.dispose();
    _settlementScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBarWidget(title: 'wallet'.tr, isBackButtonExist: false),
      body: GetBuilder<CommissionController>(
        builder: (controller) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Top cards section ─────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Dimensions.paddingSizeDefault,
                  Dimensions.paddingSizeDefault,
                  Dimensions.paddingSizeDefault,
                  0,
                ),
                child: Column(
                  children: [
                    _BannerCard(summary: controller.summary, hasError: controller.summaryError),
                    const SizedBox(height: Dimensions.paddingSizeDefault),
                    _StatsGrid(summary: controller.summary),
                    const SizedBox(height: Dimensions.paddingSizeSmall),
                  ],
                ),
              ),

              // ── Tab bar ───────────────────────────────────────────────────
              _WalletTabBar(tabController: _tabController),

              // ── Filter row ────────────────────────────────────────────────
              _FilterRow(
                from: _from,
                to: _to,
                onPickDate: () async {
                  final DateTimeRange? result = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    currentDate: DateTime.now(),
                    saveText: 'done'.tr,
                    confirmText: 'done'.tr,
                    cancelText: 'cancel'.tr,
                    fieldStartLabelText: 'start_date'.tr,
                    fieldEndLabelText: 'end_date'.tr,
                  );
                  if (result != null) {
                    setState(() {
                      _from = result.start.toString().split(' ')[0];
                      _to   = result.end.toString().split(' ')[0];
                    });
                    final c = Get.find<CommissionController>();
                    c.getDebts(from: _from, to: _to);
                    c.getSettlements(from: _from, to: _to);
                  }
                },
                onClearFilter: () {
                  setState(() { _from = null; _to = null; });
                  final c = Get.find<CommissionController>();
                  c.getDebts();
                  c.getSettlements();
                },
              ),

              // ── Tab content ───────────────────────────────────────────────
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _WalletTransactionList(
                      scrollController: _debtScrollController,
                      records: controller.debts,
                      totalSize: controller.debtsPageSize,
                      hasError: controller.debtsError,
                      onRetry: () => Get.find<CommissionController>().getDebts(from: _from, to: _to),
                      onPaginate: (offset) =>
                          Get.find<CommissionController>().getDebts(offset: offset ?? 1, from: _from, to: _to),
                      emptyText: 'no_transaction_found'.tr,
                    ),
                    _WalletTransactionList(
                      scrollController: _settlementScrollController,
                      records: controller.settlements,
                      totalSize: controller.settlementsPageSize,
                      hasError: controller.settlementsError,
                      onRetry: () => Get.find<CommissionController>().getSettlements(from: _from, to: _to),
                      onPaginate: (offset) =>
                          Get.find<CommissionController>().getSettlements(offset: offset ?? 1, from: _from, to: _to),
                      emptyText: 'no_transaction_found'.tr,
                      onTap: (record) => Get.to(
                          () => CommissionSettlementDetailsScreen(settlementId: record.id!)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Orange Banner Card ───────────────────────────────────────────────────────
//
// Shows the net outstanding debt (commission owed to platform).
// Field: CommissionSummaryModel.netDebt
// Shows a loader while summary == null (API in flight).

class _BannerCard extends StatelessWidget {
  final CommissionSummaryModel? summary;
  final bool hasError;
  const _BannerCard({required this.summary, this.hasError = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.paddingSizeLarge,
        vertical: Dimensions.paddingSizeDefault,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor,
        borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
      ),
      // AlignmentDirectional.centerStart = right edge in RTL
      // Row children in RTL render right-to-left: index 0 = rightmost
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Icon: rightmost (index 0 in RTL Row = right edge of the group)
            Container(
              padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
              ),
              child: const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(width: Dimensions.paddingSizeDefault),
            // Text column: to the left of the icon
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'net_outstanding'.tr,
                  style: robotoRegular.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: Dimensions.fontSizeDefault,
                  ),
                ),
                const SizedBox(height: Dimensions.paddingSizeExtraSmall),
                hasError
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('sorry_something_went_wrong'.tr, style: robotoRegular.copyWith(color: Colors.white, fontSize: Dimensions.fontSizeSmall)),
                          TextButton(
                            onPressed: () => Get.find<CommissionController>().getSummary(),
                            child: Text('try_again'.tr, style: robotoMedium.copyWith(color: Colors.white)),
                          ),
                        ],
                      )
                    : summary == null
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        PriceConverter.convertPrice(summary!.netDebt),
                        textDirection: TextDirection.ltr, // keep LTR for numerals
                        style: robotoBlack.copyWith(
                          color: Colors.white,
                          fontSize: Dimensions.fontSizeOverLarge,
                        ),
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── 2 × 2 Stats Grid ─────────────────────────────────────────────────────────
//
// كل الأرقام دي بتيجي جاهزة من السيرفر (GET /api/v1/vendor/commission/summary)
// وبتتحسب "منذ آخر تسوية"، فبتتصفّر لوحدها بعد ما الأدمن يعمل تسوية للمطعم:
//   "إجمالي الأوردرات" → CommissionSummaryModel.ordersSinceSettlement
//   "صافي الربح"       → CommissionSummaryModel.netProfitSinceSettlement
//   "المبلغ المستحق"   → CommissionSummaryModel.due
//   "إجمالي مبيعاتك"   → CommissionSummaryModel.salesSinceSettlement

class _StatsGrid extends StatelessWidget {
  final CommissionSummaryModel? summary;
  const _StatsGrid({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'total_order'.tr,
                value: (summary?.ordersSinceSettlement ?? 0).toDouble(),
                isLoading: summary == null,
                isCount: true,
              ),
            ),
            const SizedBox(width: Dimensions.paddingSizeSmall),
            Expanded(
              child: _StatCard(
                label: 'net_income'.tr,
                value: summary?.netProfitSinceSettlement,
                isLoading: summary == null,
              ),
            ),
          ],
        ),
        const SizedBox(height: Dimensions.paddingSizeSmall),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'due_amount'.tr,
                value: summary?.due,
                isLoading: summary == null,
              ),
            ),
            const SizedBox(width: Dimensions.paddingSizeSmall),
            Expanded(
              child: _StatCard(
                label: 'your_total_sales'.tr,
                value: summary?.salesSinceSettlement,
                isLoading: summary == null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final double? value;   // null = not available from this API endpoint
  final bool isLoading;
  /// When true, renders [value] as a plain integer (no currency symbol/decimals).
  final bool isCount;
  const _StatCard({required this.label, required this.value, required this.isLoading, this.isCount = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      // CrossAxisAlignment.start = leading edge; in RTL this is the right side
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isLoading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  isCount
                      ? (value?.toInt() ?? 0).toString()
                      : (value != null ? PriceConverter.convertPrice(value) : '0.00'),
                  textDirection: TextDirection.ltr, // keep LTR for numerals
                  style: robotoBold.copyWith(
                    fontSize: Dimensions.fontSizeDefault,
                  ),
                ),
          const SizedBox(height: Dimensions.paddingSizeExtraSmall),
          Text(
            label,
            // No explicit textDirection — inherits app's RTL Directionality
            textAlign: TextAlign.start, // start = right in RTL
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: robotoRegular.copyWith(
              color: Theme.of(context).hintColor,
              fontSize: Dimensions.fontSizeSmall,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Tab Bar ──────────────────────────────────────────────────────────────────
//
// Tab 0: "المستحق" — outstanding / due records  (default active, right in RTL)
// Tab 1: "المدفوع" — settled / paid records     (left in RTL)

class _WalletTabBar extends StatelessWidget {
  final TabController tabController;
  const _WalletTabBar({required this.tabController});

  @override
  Widget build(BuildContext context) {
    return TabBar(
      controller: tabController,
      labelStyle: robotoMedium,
      unselectedLabelStyle: robotoRegular,
      labelColor: Theme.of(context).primaryColor,
      unselectedLabelColor: Theme.of(context).hintColor,
      indicatorColor: Theme.of(context).primaryColor,
      indicatorWeight: 2.5,
      indicatorSize: TabBarIndicatorSize.tab,
      tabs: [
        Tab(text: 'due'.tr), // index 0 → right side in RTL, active by default
        Tab(text: 'paid'.tr), // index 1 → left side in RTL
      ],
    );
  }
}

// ─── Filter Row ───────────────────────────────────────────────────────────────
//
// Calendar-icon button (app-wide pattern from SubscriptionController/ReportController).
// When a date range is active, shows a "from → to" chip with a clear (×) button.

class _FilterRow extends StatelessWidget {
  final String? from;
  final String? to;
  final VoidCallback onPickDate;
  final VoidCallback onClearFilter;

  const _FilterRow({
    required this.from,
    required this.to,
    required this.onPickDate,
    required this.onClearFilter,
  });

  bool get _hasFilter => from != null && to != null;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.paddingSizeDefault,
        vertical: Dimensions.paddingSizeSmall,
      ),
      child: Row(
        children: [
          // ── Calendar-icon button ──────────────────────────────────────────
          InkWell(
            onTap: onPickDate,
            borderRadius: BorderRadius.circular(Dimensions.radiusSmall),
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(Dimensions.radiusSmall),
                border: Border.all(
                  color: Theme.of(context).hintColor.withValues(alpha: 0.4),
                ),
              ),
              padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
              child: Icon(
                Icons.calendar_today_outlined,
                color: _hasFilter
                    ? Theme.of(context).primaryColor
                    : Theme.of(context).hintColor,
                size: 20,
              ),
            ),
          ),

          // ── Active date chip (visible only when from/to are set) ──────────
          if (_hasFilter) ...[
            const SizedBox(width: Dimensions.paddingSizeSmall),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimensions.paddingSizeSmall,
                  vertical: Dimensions.paddingSizeExtraSmall,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(Dimensions.radiusSmall),
                  border: Border.all(
                    color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${'from'.tr}: $from  →  ${'to'.tr}: $to',
                        style: robotoRegular.copyWith(
                          fontSize: Dimensions.fontSizeSmall,
                          color: Theme.of(context).primaryColor,
                        ),
                        textDirection: TextDirection.ltr,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: onClearFilter,
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Transaction List ─────────────────────────────────────────────────────────
//
// Mirrors _CommissionList from commission_screen.dart exactly.
//   records == null      → loading spinner (API in flight)
//   records!.isEmpty     → empty-state text
//   records!.isNotEmpty  → paginated scrollable list of _RecordCards

class _WalletTransactionList extends StatelessWidget {
  final ScrollController scrollController;
  final List<CommissionRecordModel>? records;
  final int? totalSize;
  final Future<void> Function(int? offset) onPaginate;
  final String emptyText;
  final void Function(CommissionRecordModel record)? onTap;
  final bool hasError;
  final VoidCallback? onRetry;

  const _WalletTransactionList({
    required this.scrollController,
    required this.records,
    required this.totalSize,
    required this.onPaginate,
    required this.emptyText,
    this.onTap,
    this.hasError = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Dimensions.paddingSizeLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('sorry_something_went_wrong'.tr, style: robotoMedium.copyWith(color: Theme.of(context).hintColor), textAlign: TextAlign.center),
              const SizedBox(height: Dimensions.paddingSizeSmall),
              TextButton(onPressed: onRetry, child: Text('try_again'.tr)),
            ],
          ),
        ),
      );
    }
    if (records == null) {
      return const Center(child: CustomLoaderWidget());
    }
    if (records!.isEmpty) {
      return _EmptyText(text: emptyText);
    }
    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
      child: PaginatedListViewWidget(
        scrollController: scrollController,
        onPaginate: onPaginate,
        totalSize: totalSize,
        offset: null,
        productView: Column(
          children: records!.map((record) {
            return _RecordCard(
              record: record,
              onTap: record.id != null ? () => onTap?.call(record) : null,
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ─── Record Card ─────────────────────────────────────────────────────────────
//
// Mirrors _RecordCard from commission_screen.dart.
// Fields: orderId (or id fallback), commissionAmount (or amount), date, status.

class _RecordCard extends StatelessWidget {
  final CommissionRecordModel record;
  final VoidCallback? onTap;
  const _RecordCard({required this.record, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: Dimensions.paddingSizeSmall),
        padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                record.orderId != null
                    ? '${'order'.tr} #${record.orderId}'
                    : '#${record.id ?? '-'}',
                style: robotoMedium,
              ),
            ),
            Text(
              PriceConverter.convertPrice(
                record.commissionAmount > 0 ? record.commissionAmount : record.amount,
              ),
              style: robotoBold,
              textDirection: TextDirection.ltr,
            ),
          ]),
          if (record.date != null) ...[
            const SizedBox(height: Dimensions.paddingSizeExtraSmall),
            Text(
              _formatIsoDate(record.date!),
              style: robotoRegular.copyWith(color: Theme.of(context).hintColor),
              textDirection: TextDirection.ltr,
            ),
          ],
          if (record.status != null) ...[
            const SizedBox(height: Dimensions.paddingSizeExtraSmall),
            Text(record.status!,
                style: robotoRegular.copyWith(color: Theme.of(context).primaryColor)),
          ],
        ]),
      ),
    );
  }
}

// ─── Empty Text ───────────────────────────────────────────────────────────────

class _EmptyText extends StatelessWidget {
  final String text;
  const _EmptyText({required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Dimensions.paddingSizeLarge),
        child: Text(
          text,
          style: robotoMedium.copyWith(color: Theme.of(context).hintColor),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
