import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/go_client.dart';
import '../../../data/email_link.dart';
import '../../../../widgets/entry_form.dart';

import '../../../services/auth_service.dart';

class LoginController extends GetxController {
  final emailController = TextEditingController();
  final needsCode = false.obs;
  final otp = TextEditingController();
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final isVisible = true.obs;
  final isLoading = false.obs;
  final error = ''.obs;

  Future<void> emailLink(BuildContext context, bool reset,
      {String initialCode = ''}) async {
    final api = Get.find<GoClient>();
    final done = await editEntry(context,
        title: reset ? 'Buat kata sandi baru' : 'Verifikasi email',
        fields: [
          EntryField(
              initialCode.isEmpty
                  ? 'Tempel tautan atau kode email'
                  : 'Kode dari email',
              value: initialCode,
              password: true,
              maxLength: 2048),
          if (reset) ...[
            const EntryField('Kata sandi baru', password: true, maxLength: 72),
            const EntryField('Ulangi kata sandi baru',
                password: true, maxLength: 72)
          ]
        ], save: (v) async {
      final code = emailCode(v.first, api.base, reset: reset);
      if (reset && v[1] != v[2]) throw const ApiError('Kata sandi tidak sama.');
      await api.post(reset ? '/auth/reset' : '/auth/verify',
          {'code': code, if (reset) 'password': v[1]});
    });
    if (done && context.mounted) {
      passwordController.clear();
      otp.clear();
      needsCode.value = false;
      error.value = '';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(reset
              ? 'Kata sandi diperbarui. Silakan masuk.'
              : 'Email terverifikasi. Silakan masuk.')));
    }
  }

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
        otp: otp.text,
      );
    } on SecondStepRequired catch (e) {
      needsCode.value = true;
      error.value = e.message;
    } catch (e) {
      error.value = appError(e);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    otp.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
