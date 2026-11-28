import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:stackfood_multivendor_restaurant/common/widgets/custom_app_bar_widget.dart';
import 'package:stackfood_multivendor_restaurant/common/widgets/custom_loader_widget.dart';
import 'package:stackfood_multivendor_restaurant/common/widgets/paginated_list_view_widget.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/controllers/commission_controller.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/domain/models/commission_model.dart';
import 'package:stackfood_multivendor_restaurant/helper/date_converter_helper.dart';
import 'package:stackfood_multivendor_restaurant/helper/price_converter_helper.dart';
import 'package:stackfood_multivendor_restaurant/util/dimensions.dart';
import 'package:stackfood_multivendor_restaurant/util/styles.dart';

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

class CommissionScreen extends StatefulWidget {
  const CommissionScreen({super.key});

  @override
  State<CommissionScreen> createState() => _CommissionScreenState();
}

class _CommissionScreenState extends State<CommissionScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final ScrollController _debtScrollController = ScrollController();
  final ScrollController _settlementScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final controller = Get.find<CommissionController>();
    controller.getSummary();
    controller.getDebts();
    controller.getSettlements();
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
      appBar: CustomAppBarWidget(title: 'العمولات'),
      body: GetBuilder<CommissionController>(builder: (controller) {
        return Column(children: [
          _SummaryView(summary: controller.summary, hasError: controller.summaryError),
          TabBar(
            controller: _tabController,
            labelColor: Theme.of(context).primaryColor,
            unselectedLabelColor: Theme.of(context).hintColor,
            tabs: const [
              Tab(text: 'الديون غير المسددة'),
              Tab(text: 'المسدّدات'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _CommissionList(
                  scrollController: _debtScrollController,
                  records: controller.debts,
                  totalSize: controller.debtsPageSize,
                  hasError: controller.debtsError,
                  onRetry: () => controller.getDebts(),
                  onPaginate: (offset) => controller.getDebts(offset: offset ?? 1),
                  emptyText: 'لا توجد ديون غير مسددة',
                ),
                _CommissionList(
                  scrollController: _settlementScrollController,
                  records: controller.settlements,
                  totalSize: controller.settlementsPageSize,
                  hasError: controller.settlementsError,
                  onRetry: () => controller.getSettlements(),
                  onPaginate: (offset) => controller.getSettlements(offset: offset ?? 1),
                  emptyText: 'لا توجد مسدّدات مكتملة',
                  onTap: (record) => Get.to(() => CommissionSettlementDetailsScreen(settlementId: record.id!)),
                ),
              ],
            ),
          ),
        ]);
      }),
    );
  }
}

class CommissionSettlementDetailsScreen extends StatefulWidget {
  final int settlementId;
  const CommissionSettlementDetailsScreen({super.key, required this.settlementId});

  @override
  State<CommissionSettlementDetailsScreen> createState() => _CommissionSettlementDetailsScreenState();
}

class _CommissionSettlementDetailsScreenState extends State<CommissionSettlementDetailsScreen> {
  @override
  void initState() {
    super.initState();
    Get.find<CommissionController>().getSettlementDetails(widget.settlementId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBarWidget(title: 'تفاصيل السداد'),
      body: GetBuilder<CommissionController>(builder: (controller) {
        final settlement = controller.settlementDetails;
        if(controller.isDetailsLoading || settlement == null) {
          return const Center(child: CustomLoaderWidget());
        }
        return ListView(
          padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
          children: [
            _RecordCard(record: settlement),
            const SizedBox(height: Dimensions.paddingSizeDefault),
            Text('الطلبات المرتبطة', style: robotoBold),
            const SizedBox(height: Dimensions.paddingSizeSmall),
            if(settlement.orders.isEmpty) _EmptyText(text: 'لا توجد طلبات مرتبطة'),
            ...settlement.orders.map((order) => _RecordCard(record: order)),
          ],
        );
      }),
    );
  }
}

class _SummaryView extends StatelessWidget {
  final CommissionSummaryModel? summary;
  final bool hasError;
  const _SummaryView({required this.summary, this.hasError = false});

  @override
  Widget build(BuildContext context) {
    if (hasError) {
      return Padding(
        padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
        child: Column(
          children: [
            Text('sorry_something_went_wrong'.tr, style: robotoMedium.copyWith(color: Theme.of(context).hintColor), textAlign: TextAlign.center),
            const SizedBox(height: Dimensions.paddingSizeSmall),
            TextButton(onPressed: () => Get.find<CommissionController>().getSummary(), child: Text('try_again'.tr)),
          ],
        ),
      );
    }
    if(summary == null) {
      return const Padding(
        padding: EdgeInsets.all(Dimensions.paddingSizeLarge),
        child: Center(child: CustomLoaderWidget()),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
      child: Row(children: [
        Expanded(child: _SummaryCard(title: 'المستحق', amount: summary!.due)),
        const SizedBox(width: Dimensions.paddingSizeSmall),
        Expanded(child: _SummaryCard(title: 'المسدّد', amount: summary!.paid)),
        const SizedBox(width: Dimensions.paddingSizeSmall),
        Expanded(child: _SummaryCard(title: 'صافي الديون', amount: summary!.netDebt)),
      ]),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final double amount;
  const _SummaryCard({required this.title, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Dimensions.paddingSizeSmall),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(Dimensions.radiusDefault),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: robotoRegular.copyWith(color: Theme.of(context).hintColor)),
        const SizedBox(height: Dimensions.paddingSizeExtraSmall),
        Text(PriceConverter.convertPrice(amount), style: robotoBold, textDirection: TextDirection.ltr),
      ]),
    );
  }
}

class _CommissionList extends StatelessWidget {
  final ScrollController scrollController;
  final List<CommissionRecordModel>? records;
  final int? totalSize;
  final Future<void> Function(int? offset) onPaginate;
  final String emptyText;
  final void Function(CommissionRecordModel record)? onTap;
  final bool hasError;
  final VoidCallback? onRetry;

  const _CommissionList({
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
    if(records == null) {
      return const Center(child: CustomLoaderWidget());
    }
    if(records!.isEmpty) {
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
        productView: Column(children: records!.map((record) {
          return _RecordCard(record: record, onTap: record.id != null ? () => onTap?.call(record) : null);
        }).toList()),
      ),
    );
  }
}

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
            Expanded(child: Text(record.orderId != null ? '${'order'.tr} #${record.orderId}' : '#${record.id ?? '-'}', style: robotoMedium)),
            Text(PriceConverter.convertPrice(record.commissionAmount > 0 ? record.commissionAmount : record.amount), style: robotoBold, textDirection: TextDirection.ltr),
          ]),
          if(record.date != null) ...[
            const SizedBox(height: Dimensions.paddingSizeExtraSmall),
            Text(
              _formatIsoDate(record.date!),
              style: robotoRegular.copyWith(color: Theme.of(context).hintColor),
              textDirection: TextDirection.ltr,
            ),
          ],
          if(record.status != null) ...[
            const SizedBox(height: Dimensions.paddingSizeExtraSmall),
            Text(record.status!, style: robotoRegular.copyWith(color: Theme.of(context).primaryColor)),
          ],
        ]),
      ),
    );
  }
}

class _EmptyText extends StatelessWidget {
  final String text;
  const _EmptyText({required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Dimensions.paddingSizeLarge),
        child: Text(text, style: robotoMedium.copyWith(color: Theme.of(context).hintColor), textAlign: TextAlign.center),
      ),
    );
  }
}
