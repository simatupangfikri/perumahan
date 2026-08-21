import 'package:intl/intl.dart';

String formatDate(String dateString) {
  try {
    DateTime parsedDate = DateTime.parse(dateString);

    return DateFormat('d MMM yyyy, HH:mm').format(parsedDate);
  } catch (e) {
    return "Invalid date";
  }
}
