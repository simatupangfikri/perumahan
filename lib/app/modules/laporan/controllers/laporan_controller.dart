import 'package:get/get.dart';
import '../../../data/resident_service.dart';

class LaporanController extends GetxController {
  final service = Get.find<ResidentService>();
  final filter = 'Semua'.obs;
  String? _estate;
  late Future<List<RowData>> _history;

  Future<List<RowData>> history(String estate) {
    if (_estate != estate) {
      _estate = estate;
      _history = service.reports(estate);
    }
    return _history;
  }

  void invalidate() {
    _estate = null;
    update();
  }
}
