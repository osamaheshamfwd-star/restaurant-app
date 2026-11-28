import 'package:intl/intl.dart' show DateFormat;
import 'package:stackfood_multivendor_restaurant/helper/date_converter_helper.dart';

class CommissionSummaryModel {
  final double due;
  final double paid;
  final double netDebt;

  // ── أرقام "منذ آخر تسوية" (بتيجي جاهزة من السيرفر، وبتتصفّر بعد أي تسوية) ──
  final int ordersSinceSettlement;
  final double salesSinceSettlement;
  final double netProfitSinceSettlement;

  CommissionSummaryModel({
    required this.due,
    required this.paid,
    required this.netDebt,
    this.ordersSinceSettlement = 0,
    this.salesSinceSettlement = 0,
    this.netProfitSinceSettlement = 0,
  });

  factory CommissionSummaryModel.fromJson(Map<String, dynamic> json) {
    return CommissionSummaryModel(
      due: _toDouble(json['unsettled_commission'] ?? json['due'] ?? json['payable'] ?? json['المستحق']),
      paid: _toDouble(json['total_settled'] ?? json['paid'] ?? json['settled'] ?? json['المسدد']),
      netDebt: _toDouble(json['unsettled_commission'] ?? json['net_debt'] ?? json['netDebt'] ?? json['debt'] ?? json['صافي_الديون']),
      ordersSinceSettlement: _toInt(json['orders_since_settlement']) ?? 0,
      salesSinceSettlement: _toDouble(json['sales_since_settlement']),
      netProfitSinceSettlement: _toDouble(json['net_profit_since_settlement']),
    );
  }
}

class CommissionListModel {
  final int? totalSize;
  final int? limit;
  final int? offset;
  final List<CommissionRecordModel> records;

  CommissionListModel({this.totalSize, this.limit, this.offset, required this.records});

  factory CommissionListModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawList = json['data'] ?? json['debts'] ?? json['settlements'] ?? json['orders'] ?? [];
    return CommissionListModel(
      totalSize: _toInt(json['total_size'] ?? json['totalSize'] ?? json['total']),
      limit: _toInt(json['limit']),
      offset: _toInt(json['offset']),
      records: rawList is List ? rawList.map((item) => CommissionRecordModel.fromJson(Map<String, dynamic>.from(item))).toList() : [],
    );
  }
}

class CommissionRecordModel {
  final int? id;
  final int? orderId;
  final double amount;
  final double commissionAmount;
  final String? status;
  final String? date;
  final List<CommissionRecordModel> orders;

  CommissionRecordModel({
    this.id,
    this.orderId,
    required this.amount,
    required this.commissionAmount,
    this.status,
    this.date,
    this.orders = const [],
  });

  factory CommissionRecordModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawOrders = json['orders'] ?? json['related_orders'] ?? [];
    return CommissionRecordModel(
      id: _toInt(json['id']),
      orderId: _toInt(json['order_id'] ?? json['orderId']),
      amount: _toDouble(json['amount'] ?? json['order_amount'] ?? json['total']),
      commissionAmount: _toDouble(json['commission_amount'] ?? json['total_commission'] ?? json['commission'] ?? json['debt_amount']),
      status: json['status']?.toString() ?? json['payment_status']?.toString(),
      date: _recordDate(json),
      orders: rawOrders is List ? rawOrders.map((item) => CommissionRecordModel.fromJson(Map<String, dynamic>.from(item))).toList() : const [],
    );
  }
}

double _toDouble(dynamic value) {
  if(value == null) return 0;
  if(value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

int? _toInt(dynamic value) {
  if(value == null) return null;
  if(value is int) return value;
  return int.tryParse(value.toString());
}

String? _recordDate(Map<String, dynamic> json) {
  if (json['order_date'] != null) {
    return _formatRecordDate(json['order_date'].toString(), utc: false);
  }
  if (json['created_at'] != null) {
    return _formatRecordDate(json['created_at'].toString(), utc: true);
  }
  if (json['date'] != null) {
    return _formatRecordDate(json['date'].toString(), utc: false);
  }
  if (json['settled_at'] != null) {
    return _formatRecordDate(json['settled_at'].toString(), utc: true);
  }
  return null;
}

String _formatRecordDate(String raw, {required bool utc}) {
  try {
    final DateTime dt = utc
        ? DateTime.parse(raw).toLocal()
        : DateConverter.dateTimeStringToDate(raw);
    return DateFormat('dd/MM/yyyy  HH:mm', 'en').format(dt);
  } catch (_) {
    return raw;
  }
}
