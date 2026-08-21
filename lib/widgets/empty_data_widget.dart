import 'package:flutter/material.dart';

class EmptyDataWidget extends StatefulWidget {
  final Future<void> Function() onRefresh;

  const EmptyDataWidget({
    super.key,
    required this.onRefresh,
  });

  @override
  State<EmptyDataWidget> createState() => _EmptyDataWidgetState();
}

class _EmptyDataWidgetState extends State<EmptyDataWidget> {
  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Container(
          padding: const EdgeInsets.all(100),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                "assets/icon/empty.png",
                height: 80,
                width: 80,
              ),
              const SizedBox(
                height: 12,
              ),
              const Text(
                "Tidak ada data",
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
