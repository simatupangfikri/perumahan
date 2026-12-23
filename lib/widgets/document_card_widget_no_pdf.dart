import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DocumentCardWidgetNopdf extends StatelessWidget {
  const DocumentCardWidgetNopdf({
    super.key,
    required this.createdBy,
    required this.status,
    required this.nomorSurat,
    required this.date,
    this.hasPDF = false,
    this.onPDFTap,
    this.onCardTap,
  });

  final String createdBy;
  final String status;
  final String nomorSurat;
  final String date;
  final bool hasPDF;
  final Function()? onPDFTap;
  final Function()? onCardTap;

  String formatDate(String dateString) {
    try {
      DateTime parsedDate = DateTime.parse(dateString);
      return DateFormat('d MMM yyyy, HH:mm').format(parsedDate);
    } catch (e) {
      return "Invalid date";
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case "-":
        return Colors.orange.shade100;
      case "1":
        return Colors.green.shade100;
      case "0":
        return Colors.red.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  @override
  Widget build(BuildContext context) {
    String statusText =
        {"-": "Menunggu", "1": "Disetujui", "0": "Ditolak"}[status] ?? "-";

    return GestureDetector(
      onTap: onCardTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.2),
              spreadRadius: 2,
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: _getStatusColor(status),
              ),
              child: Center(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: {
                          "-": Colors.orange.shade700,
                          "1": Colors.green.shade700,
                          "0": Colors.red.shade700
                        }[status] ??
                        Colors.grey.shade700,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          nomorSurat,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.person,
                                color: Colors.grey.shade600, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              createdBy,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.calendar_today,
                                color: Colors.grey.shade600, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              formatDate(date),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Colors.grey.shade700,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (hasPDF)
                    GestureDetector(
                      onTap: onPDFTap,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf,
                          color: Colors.red,
                          size: 24,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
