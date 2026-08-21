import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';

import 'package:get/get.dart';
import 'package:perumahan/app/constant/color_const.dart';
import 'package:perumahan/widgets/elevated_button_widget.dart';
import 'package:perumahan/widgets/text_form_field_widget.dart';

import '../controllers/login_controller.dart';

class LoginView extends GetView<LoginController> {
  const LoginView({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorConst.white,
      body: ListView(
        padding: EdgeInsets.symmetric(horizontal: 40.h),
        children: [
          const SizedBox(
            height: 150,
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Image.asset(
              "assets/logo.png",
              scale: 2.5,
              width: 200,
              height: 200,
            ),
          ),
          const SizedBox(
            height: 20,
          ),
          TextFormFieldWidget(
            controller: controller.usernameC,
            prefix: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SvgPicture.asset(
                "assets/icon/user.svg",
                height: 20,
                width: 30,
              ),
            ),
            hintText: "Username",
          ),
          const SizedBox(
            height: 16,
          ),
          Obx(
            () {
              return TextFormFieldWidget(
                controller: controller.passC,
                prefix: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: SvgPicture.asset(
                    "assets/icon/lock.svg",
                    height: 20,
                    width: 30,
                  ),
                ),
                suffix: controller.isVisible.value
                    ? IconButton(
                        icon: const Icon(Icons.visibility_off),
                        onPressed: () {
                          controller.passVisibility();
                        },
                      )
                    : IconButton(
                        icon: const Icon(Icons.visibility),
                        onPressed: () {
                          controller.passVisibility();
                        },
                      ),
                hintText: "Password",
                keyboardType: TextInputType.visiblePassword,
                obscureText: controller.isVisible.value ? true : false,
              );
            },
          ),
          const SizedBox(
            height: 30,
          ),
          Center(
            child: ElevatedButtonWidget(
              width: 150,
              height: 50,
              text: "Login",
              onPressed: () {
                controller.login();
              },
            ),
          ),
          SizedBox(height: 20),
          Text(
            "Version ${dotenv.env['VERSION']}",
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
