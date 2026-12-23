import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../widgets/entry_form.dart';
import '../../../services/invitation/invitation_service.dart';
import '../../laporan/controllers/laporan_controller.dart';
import '../../cctv/controllers/cctv_controller.dart';

import '../../../data/resident_service.dart';

class HomeController extends GetxController {
  HomeController(int tab) : selectedIndex = tab.obs;
  final RxInt selectedIndex;
  final service = Get.find<ResidentService>();
  late Future<ResidentAccount> account = service.account();
  final selectedEstate = RxnString();

  late final StreamSubscription<Changes> _sub;
  @override
  void onInit() {
    super.onInit();
    _sub = service.sync.updates.listen((changes) {
      if (changes.affects('access') || changes.affects('houses')) {
        refreshAccount();
      }
      if (changes.affects('reports')) {
        Get.find<LaporanController>().invalidate();
      }
      if (changes.affects('cameras') || changes.affects('access')) {
        Get.find<CctvController>().reload();
      }
    });
  }

  @override
  void onClose() {
    _sub.cancel();
    super.onClose();
  }

  Future<void> invite(BuildContext context) async {
    final saved = await editEntry(context,
        title: 'Terima undangan',
        fields: const [
          EntryField('Tautan atau kode undangan', maxLength: 2048)
        ],
        save: (fields) =>
            InvitationService(service.client).acceptInvitation(fields.single));
    if (saved && !isClosed) refreshAccount();
  }

  void refreshAccount() {
    account = service.account();
    update();
  }
}
