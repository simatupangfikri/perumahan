import 'package:flutter/material.dart';

class EmptySearchWidget extends StatelessWidget {
  const EmptySearchWidget({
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
            "assets/icon/no-results.png",
            height: 80,
            width: 80,
          ),
          const SizedBox(
            height: 12,
          ),
          const Text(
            "Data yang ingin anda cari tidak tersedia",
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
