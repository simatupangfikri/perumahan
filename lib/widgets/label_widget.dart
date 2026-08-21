import 'package:flutter/material.dart';

class LabelWidget extends StatelessWidget {
  const LabelWidget({
    super.key,
    this.icon,
    required this.label,
    this.paddingBottom = 8,
  });

  final IconData? icon;
  final String label;
  final double paddingBottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: paddingBottom),
      child: Row(
        children: [
          icon == null
              ? const SizedBox.shrink()
              : Icon(
                  icon,
                  size: 20,
                ),
          const SizedBox(
            width: 4,
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
