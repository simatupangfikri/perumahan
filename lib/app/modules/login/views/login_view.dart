import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../widgets/text_form_field_widget.dart';
import '../../../../widgets/elevated_button_widget.dart';
import '../../../data/go_client.dart';
import '../controllers/login_controller.dart';
import 'server_connection.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: AutofillGroup(
            child: Form(
                key: controller.formKey,
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: 40.h),
                  children: [
                    const SizedBox(height: 150),
                    Padding(
                        padding: const EdgeInsets.all(8),
                        child: Image.asset('assets/logo.png',
                            scale: 2.5, width: 200, height: 200)),
                    const SizedBox(height: 20),
                    TextFormFieldWidget(
                        controller: controller.emailController,
                        hintText: 'Email',
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        prefix: const Icon(Icons.person),
                        validator: (v) => GetUtils.isEmail(v?.trim() ?? '')
                            ? null
                            : 'Masukkan email yang valid.'),
                    const SizedBox(height: 16),
                    Obx(() => TextFormFieldWidget(
                        controller: controller.passwordController,
                        hintText: 'Password',
                        keyboardType: TextInputType.visiblePassword,
                        obscureText: controller.isVisible.value,
                        prefix: const Icon(Icons.lock),
                        suffix: IconButton(
                            tooltip: controller.isVisible.value
                                ? 'Tampilkan kata sandi'
                                : 'Sembunyikan kata sandi',
                            onPressed: controller.isVisible.toggle,
                            icon: Icon(controller.isVisible.value
                                ? Icons.visibility_off
                                : Icons.visibility)),
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => controller.login(),
                        validator: (v) => v == null || v.isEmpty
                            ? 'Masukkan kata sandi.'
                            : null)),
                    Obx(() => controller.needsCode.value
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: TextFormField(
                                autofocus: true,
                                controller: controller.otp,
                                decoration: const InputDecoration(
                                    labelText:
                                        'Kode autentikator atau pemulihan'),
                                autofillHints: const [
                                  AutofillHints.oneTimeCode
                                ],
                                maxLength: 24,
                                onFieldSubmitted: (_) => controller.login(),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Masukkan kode.'
                                    : null))
                        : const SizedBox.shrink()),
                    Obx(() => controller.error.value.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(controller.error.value,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.error)))),
                    const SizedBox(height: 20),
                    Center(
                        child: Obx(() => SizedBox(
                            width: 150,
                            height: 50,
                            child: ElevatedButtonWidget(
                                width: 150,
                                height: 50,
                                onPressed: controller.isLoading.value
                                    ? null
                                    : controller.login,
                                text: controller.isLoading.value
                                    ? 'Sedang masuk…'
                                    : 'Login')))),
                    TextButton(
                        onPressed: () => controller.forgot(context),
                        child: const Text('Lupa kata sandi?')),
                    Wrap(alignment: WrapAlignment.center, children: [
                      TextButton(
                          onPressed: () => controller.emailLink(context, false),
                          child: const Text('Verifikasi email')),
                      TextButton(
                          onPressed: () => controller.emailLink(context, true),
                          child: const Text('Pakai tautan reset'))
                    ]),
                    if (kDebugMode)
                      Obx(
                        () => TextButton.icon(
                          onPressed: controller.isLoading.value
                              ? null
                              : () async {
                                  final changed =
                                      await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) => ServerConnection(
                                        client: Get.find<GoClient>(),
                                      ),
                                    ),
                                  );
                                  if (changed == true && context.mounted) {
                                    controller.passwordController.clear();
                                    controller.error.value = '';
                                    controller.update();
                                  }
                                },
                          icon: const Icon(Icons.dns_outlined),
                          label: const Text('Koneksi server'),
                        ),
                      ),
                    if (kDebugMode)
                      GetBuilder<LoginController>(
                        builder: (_) => Text(
                          Get.find<GoClient>().base.toString(),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                        'Gunakan akun yang diberikan oleh pengelola perumahan.',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(fontSize: 14.sp, color: Colors.black54)),
                  ],
                ))),
      );
}
