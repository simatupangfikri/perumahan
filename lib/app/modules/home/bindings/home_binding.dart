import 'package:get/get.dart';

import '../../../data/resident_service.dart';
import '../../cctv/bindings/cctv_binding.dart';
import '../../laporan/bindings/laporan_binding.dart';
import '../../profil/bindings/profil_binding.dart';
import '../controllers/home_controller.dart';

class HomeBinding extends Bindings {
  HomeBinding(this.tab);
  final int tab;
  @override
  void dependencies() {
    Get.lazyPut(
        () => ResidentService(Get.find<GoClient>(), Get.find<LiveSync>()));
    Get.lazyPut(() => HomeController(tab));
    LaporanBinding().dependencies();
    CctvBinding().dependencies();
    ProfilBinding().dependencies();
  }
}
