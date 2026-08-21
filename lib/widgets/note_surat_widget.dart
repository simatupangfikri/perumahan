import 'package:flutter/material.dart';

class NoteSuratWidget extends StatelessWidget {
  const NoteSuratWidget({
    super.key,
    this.text,
  });

  final String? text;

  @override
  Widget build(BuildContext context) {
    return const Text("Tidak ada catatan");
  }
}
