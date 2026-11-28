import 'package:get/get.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/domain/models/commission_model.dart';
import 'package:stackfood_multivendor_restaurant/features/commission/domain/repositories/commission_repository.dart';

class CommissionController extends GetxController implements GetxService {
  final CommissionRepository commissionRepository;
  CommissionController({required this.commissionRepository});

  CommissionSummaryModel? summary;
  List<CommissionRecordModel>? debts;
  List<CommissionRecordModel>? settlements;
  CommissionRecordModel? settlementDetails;
  int? debtsPageSize;
  int? settlementsPageSize;
  bool isLoading = false;
  bool isDetailsLoading = false;

  // Error flags — set true only on a real fetch failure (non-200 / exception).
  // An empty result (total_size=0) is NOT an error.
  bool summaryError = false;
  bool debtsError = false;
  bool settlementsError = false;

  final List<int> _debtOffsets = [];
  final List<int> _settlementOffsets = [];

  Future<void> getSummary() async {
    summary = null;
    summaryError = false;
    update();
    final result = await commissionRepository.getSummary();
    if (result != null) {
      summary = result;
    } else {
      summaryError = true;
    }
    update();
  }

  Future<void> getDebts({int offset = 1, String? from, String? to}) async {
    if(offset == 1) {
      debts = null;
      debtsPageSize = null;
      debtsError = false;
      _debtOffsets.clear();
      isLoading = true;
      update();
    }
    if(_debtOffsets.contains(offset)) return;
    _debtOffsets.add(offset);
    CommissionListModel? response;
    try {
      response = await commissionRepository.getDebts(offset: offset, from: from, to: to);
    } catch (_) {
      response = null;
    }
    debts ??= [];
    if(response != null) {
      debts!.addAll(response.records);
      debtsPageSize = response.totalSize;
    } else {
      // Only flag error if first page failed — subsequent page failures are silent retries.
      if (offset == 1 || debts!.isEmpty) debtsError = true;
    }
    isLoading = false;
    update();
  }

  Future<void> getSettlements({int offset = 1, String? from, String? to}) async {
    if(offset == 1) {
      settlements = null;
      settlementsPageSize = null;
      settlementsError = false;
      _settlementOffsets.clear();
      isLoading = true;
      update();
    }
    if(_settlementOffsets.contains(offset)) return;
    _settlementOffsets.add(offset);
    CommissionListModel? response;
    try {
      response = await commissionRepository.getSettlements(offset: offset, from: from, to: to);
    } catch (_) {
      response = null;
    }
    settlements ??= [];
    if(response != null) {
      settlements!.addAll(response.records);
      settlementsPageSize = response.totalSize;
    } else {
      if (offset == 1 || settlements!.isEmpty) settlementsError = true;
    }
    isLoading = false;
    update();
  }

  Future<void> getSettlementDetails(int id) async {
    settlementDetails = null;
    isDetailsLoading = true;
    update();
    settlementDetails = await commissionRepository.getSettlementDetails(id);
    isDetailsLoading = false;
    update();
  }
}
