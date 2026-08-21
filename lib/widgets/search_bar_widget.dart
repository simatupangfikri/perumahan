import 'package:flutter/material.dart';

class SearchBarWidget extends StatelessWidget {
  const SearchBarWidget({
    super.key,
    this.onChanged,
  });

  final Function(String value)? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      height: 70,
      child: SearchBar(
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16),
        ),
        leading: const Icon(
          Icons.search,
          size: 20,
        ),
        hintText: "Cari",
        hintStyle: const WidgetStatePropertyAll(
          TextStyle(
            color: Colors.grey,
            fontSize: 14,
          ),
        ),
        textStyle:
            WidgetStatePropertyAll(Theme.of(context).textTheme.bodyMedium),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: Colors.grey.withAlpha(100),
              width: 1.0,
            ),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}
