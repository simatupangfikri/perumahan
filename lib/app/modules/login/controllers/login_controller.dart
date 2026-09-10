
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:perumahan/app/routes/app_pages.dart';
import 'package:perumahan/app/services/login_service.dart';
import 'package:perumahan/widgets/custom_loading_pop_up.dart';

class LoginController extends GetxController {
  static const String tag = "LOGIN_CONTROLLER";
  var isVisible = true.obs;
  final TextEditingController usernameC = TextEditingController();
  final TextEditingController passC = TextEditingController();
  final customLoading = CustomLoadingPopUp();
  final LoginService _loginService = LoginService();
  final isLoading = false.obs;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }

  void passVisibility() {
    isVisible.value = !isVisible.value;
  }

  Future<void> login() async {
    try {
      isLoading.value = true;

      await _loginService.login(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      Get.offAllNamed(Routes.HOME);

      Get.snackbar(
        "Success",
        "Login berhasil",
      );
    } catch (e) {
      Get.snackbar(
        "Error",
        e.toString(),
      );
    } finally {
      isLoading.value = false;
    }
  }
}
