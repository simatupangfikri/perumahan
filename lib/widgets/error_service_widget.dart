import 'package:flutter/material.dart';
import 'package:perumahan/widgets/elevated_button_widget.dart';


class ErrorServiceWidget extends StatelessWidget {
  const ErrorServiceWidget({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(100),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            "assets/icon/404-error.png",
            height: 80,
            width: 80,
          ),
          const SizedBox(
            height: 12,
          ),
          const Text(
            "Terjadi error saat mengambil data",
            textAlign: TextAlign.center,
          ),
          const SizedBox(
            height: 12,
          ),
          const ElevatedButtonWidget(
            height: 40,
            text: "Coba Lagi",
          ),
        ],
      ),
    );
  }
}
