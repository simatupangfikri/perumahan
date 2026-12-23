import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ResidentFilters extends StatelessWidget {
  const ResidentFilters(
      {super.key,
      required this.options,
      required this.selected,
      required this.onSelected});
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final value in options)
            Padding(
              padding: EdgeInsets.only(right: 8.w),
              child: ChoiceChip(
                  label: Text(value),
                  selected: selected == value,
                  showCheckmark: false,
                  onSelected: (_) => onSelected(value),
                  selectedColor: const Color(0xFF176B55),
                  backgroundColor: Colors.white,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11.sp,
                      color: selected == value
                          ? Colors.white
                          : Colors.grey.shade700)),
            )
        ]),
      );
}
