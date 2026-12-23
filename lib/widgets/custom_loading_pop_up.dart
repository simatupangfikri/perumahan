import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:perumahan/app/constant/color_const.dart';


class CustomLoadingPopUp extends GetxController {
  void loading(BuildContext context) {
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          key: const Key("DialogPopUp"),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                 CircularProgressIndicator(
                  color: ColorConst.primaryColor,
                ),
                const SizedBox(height: 20.0),
                Text(
                  "Loading",
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
