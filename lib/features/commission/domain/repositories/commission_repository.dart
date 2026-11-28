import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:stackfood_multivendor_restaurant/api/api_client.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/domain/models/commission_model.dart';
import 'package:stackfood_multivendor_restaurant/util/app_constants.dart';

class CommissionRepository {
  final ApiClient apiClient;
  CommissionRepository({required this.apiClient});

  Future<CommissionSummaryModel?> getSummary() async {
    Response response = await apiClient.getData(AppConstants.vendorCommissionSummaryUri);
    // TODO: Remove before release.
    if (kDebugMode) debugPrint('[COMMISSION_RAW] getSummary: ${response.body}');
    if(response.statusCode == 200) {
      return CommissionSummaryModel.fromJson(Map<String, dynamic>.from(response.body));
    }
    return null;
  }

  Future<CommissionListModel?> getDebts({required int offset, int limit = 10, String? from, String? to}) async {
    return _getList(AppConstants.vendorCommissionDebtsUri, offset: offset, limit: limit, from: from, to: to);
  }

  Future<CommissionListModel?> getSettlements({required int offset, int limit = 10, String? from, String? to}) async {
    return _getList(AppConstants.vendorCommissionSettlementsUri, offset: offset, limit: limit, from: from, to: to);
  }

  Future<CommissionRecordModel?> getSettlementDetails(int id) async {
    Response response = await apiClient.getData('${AppConstants.vendorCommissionSettlementsUri}/$id');
    if(response.statusCode == 200) {
      return CommissionRecordModel.fromJson(Map<String, dynamic>.from(response.body['data'] ?? response.body));
    }
    return null;
  }

  Future<CommissionListModel?> _getList(String uri, {required int offset, required int limit, String? from, String? to}) async {
    String query = '$uri?limit=$limit&offset=$offset';
    if(from != null && from.isNotEmpty) {
      query = '$query&from=$from';
    }
    if(to != null && to.isNotEmpty) {
      query = '$query&to=$to';
    }
    Response response = await apiClient.getData(query);
    // TODO: Remove before release.
    if (kDebugMode) {
      final name = uri.contains('debt') ? 'getDebts' : 'getSettlements';
      debugPrint('[COMMISSION_RAW] $name: ${response.body}');
    }
    if(response.statusCode == 200) {
      return CommissionListModel.fromJson(Map<String, dynamic>.from(response.body));
    }
    return null;
  }
}

/// Page size constant shared with [PaginatedListViewWidget] (which hard-codes 10).
const int kCommissionPageSize = 10;
