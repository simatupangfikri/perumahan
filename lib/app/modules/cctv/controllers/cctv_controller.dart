import 'package:get/get.dart';
import '../../../data/resident_service.dart';

class CctvController extends GetxController {
  final query = ''.obs;
  final status = 'Semua'.obs;
  String? _estate;
  late Future<List<RowData>> _cameras;

  Future<List<RowData>> cameras(String estate) {
    if (_estate != estate) {
      _estate = estate;
      _cameras = Get.find<ResidentService>().cameras(estate);
    }
    return _cameras;
  }

  void reload() {
    _estate = null;
    update();
  }
}
