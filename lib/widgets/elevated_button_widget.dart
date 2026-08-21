import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:perumahan/app/constant/color_const.dart';

class ElevatedButtonWidget extends StatelessWidget {
  const ElevatedButtonWidget({
    super.key,
    this.onPressed,
    this.height = 60,
    this.width = double.infinity,
    this.backgroundColor,
    this.text = "",
  });

  final Function()? onPressed;
  final double height;
  final double width;
  final Color? backgroundColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(
          backgroundColor ?? ColorConst.primaryColor,
        ),
        fixedSize: WidgetStatePropertyAll(
          Size(
            width,
            height,
          ),
        ),
        shape: WidgetStateProperty.all<RoundedRectangleBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
        ),
      ),
      child: Text(
        text,
        style: Get.theme.textTheme.titleSmall,
      ),
    );
  }
}
