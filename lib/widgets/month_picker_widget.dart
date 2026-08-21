import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:perumahan/app/constant/color_const.dart';


class MonthPickerWidget extends StatelessWidget {
  final Function(String) onMonthSelected;
  final String currentMonth;

  const MonthPickerWidget({
    Key? key,
    required this.onMonthSelected,
    required this.currentMonth,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Periode: ${DateFormat('MMMM yyyy').format(DateFormat('yyyy-MM').parse(currentMonth))}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final DateTime? picked = await showDatePicker(
                context: context,
                initialDate: DateFormat('yyyy-MM').parse(currentMonth),
                firstDate: DateTime(2024),
                lastDate: DateTime.now(),
                initialEntryMode: DatePickerEntryMode.calendarOnly,
                builder: (BuildContext context, Widget? child) {
                  return Theme(
                    data: ThemeData(
                      colorScheme:  ColorScheme.light(
                        primary: ColorConst.primaryColor,
                      ),
                      textTheme: const TextTheme(
                        headlineMedium: TextStyle(
                          fontSize: 20,
                        ),
                      ),
                    ),
                    child: child!,
                  );
                },
              );

              if (picked != null) {
                final formattedDate = DateFormat('yyyy-MM').format(picked);
                onMonthSelected(formattedDate);
              }
            },
          ),
        ],
      ),
    );
  }
}
