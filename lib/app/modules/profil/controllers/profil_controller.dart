import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../widgets/entry_form.dart';
import '../../../data/resident_service.dart';
import '../../../services/auth_service.dart';
import '../../home/controllers/home_controller.dart';

class ProfilController extends GetxController {
  final service = Get.find<ResidentService>();
  final signingOut = false.obs;

  Future<void> edit(BuildContext context, ResidentAccount account) async {
    final saved = await editEntry(context,
        title: 'Edit profil',
        fields: [
          EntryField('Nama lengkap', value: account.name),
          EntryField('Nomor telepon', value: account.phone, optional: true),
        ],
        save: (v) => service.updateProfile(v[0], v[1]));
    if (saved && context.mounted) Get.find<HomeController>().refreshAccount();
  }

  Future<void> password(BuildContext context) async {
    final saved = await editEntry(context, title: 'Ubah kata sandi', fields: [
      const EntryField('Kata sandi saat ini', password: true),
      EntryField('Kata sandi baru',
          password: true,
          validate: (value) =>
              value.length < 8 ? 'Gunakan minimal 8 karakter.' : null),
      const EntryField('Ulangi kata sandi baru', password: true),
    ], save: (fields) async {
      if (fields[1] != fields[2]) {
        throw const ApiError('Kedua kata sandi harus sama.');
      }
      await service.client.changePassword(fields[0], fields[1]);
    });
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kata sandi diperbarui.')));
    }
  }

  Future<void> logout(BuildContext context) async {
    if (signingOut.value) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Keluar Akun'),
                content:
                    const Text('Apakah kamu yakin ingin keluar dari akun?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Batal')),
                  ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(64, 40),
                          backgroundColor: const Color(0xFF176B55),
                          foregroundColor: Colors.white),
                      child: const Text('Keluar')),
                ]));
    if (confirmed != true || !context.mounted) return;
    signingOut.value = true;
    try {
      await service.client.logout();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    } finally {
      signingOut.value = false;
    }
  }
}
