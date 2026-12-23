import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/go_client.dart';
import '../../../../widgets/entry_form.dart';

import '../../../services/auth_service.dart';

class LoginController extends GetxController {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final isVisible = true.obs;
  final isLoading = false.obs;
  final error = ''.obs;

  Future<void> forgot(BuildContext context) async {
    final saved =
        await editEntry(context, title: 'Atur ulang kata sandi', fields: [
      EntryField('Email',
          value: emailController.text.trim(),
          validate: (value) =>
              GetUtils.isEmail(value) ? null : 'Masukkan email yang valid.')
    ], save: (values) async {
      await Get.find<GoClient>().post('/auth/forgot', {'email': values.single});
    });
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Jika email terdaftar, buka tautan yang dikirim untuk membuat kata sandi baru.')));
    }
  }

  Future<void> login() async {
    if (isLoading.value || !formKey.currentState!.validate()) return;
    isLoading.value = true;
    error.value = '';
    try {
      await Get.find<GoClient>().login(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
    } catch (e) {
      error.value = appError(e);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
