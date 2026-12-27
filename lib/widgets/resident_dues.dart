import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/data/community_service.dart';
import '../app/data/resident_service.dart';

DateTime billingDay(DateTime now) {
  final wib = now.toUtc().add(const Duration(hours: 7));
  return DateTime.utc(wib.year, wib.month, wib.day);
}

int overdueDays(RowData row, DateTime day) {
  if (row['paid_at'] != null || row['due_confirmations'] != null) return 0;
  final date = DateTime.parse("${row['due_date']}T00:00:00Z");
  return day.isAfter(date) ? day.difference(date).inDays : 0;
}

final _currency = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);
String _date(String raw) =>
    DateFormat('dd/MM/yyyy').format(DateTime.parse(raw));

class ResidentDues extends StatefulWidget {
  const ResidentDues({
    super.key,
    required this.rows,
    required this.confirm,
    this.receipt,
    this.history,
  });
  final ValueChanged<RowData>? receipt, history;
  final List<RowData> rows;
  final ValueChanged<RowData> confirm;
  @override
  State<ResidentDues> createState() => _ResidentDuesState();
}

class _ResidentDuesState extends State<ResidentDues> {
  String filter = 'Semua';
  DateTime day = billingDay(DateTime.now());
  late final Timer clock;
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final current = billingDay(DateTime.now());
      if (current != day) setState(() => day = current);
    });
  }

  @override
  void dispose() {
    clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lateRows = widget.rows
        .where((item) => overdueDays(item, day) > 0)
        .toList()
      ..sort((a, b) => (a['due_date'] as String).compareTo(b['due_date']));
    final amount = lateRows.fold<int>(
      0,
      (sum, due) => sum + (due['amount'] as int),
    );
    final labels = ['1–7 hari', '8–30 hari', 'Lebih dari 30 hari'];
    String group(RowData row) {
      final n = overdueDays(row, day);
      return n > 30
          ? labels[2]
          : n > 7
              ? labels[1]
              : labels[0];
    }

    final partial = widget.rows
        .where((row) => row['paid_at'] == null && (row['part_paid'] ?? 0) > 0)
        .toList();
    final visible = filter == 'Dibayar sebagian'
        ? partial
        : filter == 'Semua'
            ? widget.rows
            : filter == 'Tunggakan'
                ? lateRows
                : lateRows.where((r) => group(r) == filter).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color:
                amount > 0 ? const Color(0xfffff2dd) : const Color(0xffe7f5ed),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total tunggakan',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              Text(
                _currency.format(amount),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                lateRows.isEmpty
                    ? 'Tidak ada tunggakan.'
                    : "${lateRows.length} tagihan · Terlama ${overdueDays(lateRows.first, day)} hari",
              ),
              const Text(
                'Pembayaran yang sedang diperiksa tidak dihitung. Tanggal mengikuti WIB.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final label in [
              'Semua',
              'Tunggakan',
              if (partial.isNotEmpty || filter == 'Dibayar sebagian')
                'Dibayar sebagian',
              ...labels.where(
                (label) =>
                    label == filter ||
                    lateRows.any((item) => group(item) == label),
              ),
            ])
              ChoiceChip(
                label: Text(label),
                selected: filter == label,
                onSelected: (_) => setState(() => filter = label),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(filter == 'Dibayar sebagian'
                ? 'Tidak ada tagihan yang baru dibayar sebagian.'
                : 'Tidak ada tunggakan untuk pilihan ini.'),
          ),
        for (final row in visible)
          DueCard(
            row: row,
            day: day,
            confirm: widget.confirm,
            receipt: widget.receipt,
            history: widget.history,
          ),
      ],
    );
  }
}

class DueCard extends StatelessWidget {
  const DueCard({
    super.key,
    required this.row,
    required this.day,
    required this.confirm,
    this.receipt,
    this.history,
  });
  final ValueChanged<RowData>? receipt, history;
  final RowData row;
  final DateTime day;
  final ValueChanged<RowData> confirm;
  @override
  Widget build(BuildContext context) {
    final days = overdueDays(row, day);
    final unpaid = row['paid_at'] == null && row['due_confirmations'] == null;
    final last = row['last_reminder'] as String? ?? '';
    final status = days > 0 ? 'Terlambat $days hari' : dueStatus(row);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row['title'], style: Theme.of(context).textTheme.titleMedium),
            Text(
              "${row['paid_at'] == null && (row['part_paid'] ?? 0) > 0 ? 'Sisa ' : ''}${_currency.format(row['paid_at'] == null ? row['amount'] : row['total'] ?? row['amount'])} · $status",
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: days > 0 ? const Color(0xff9a3e18) : null,
              ),
            ),
            Text("Jatuh tempo ${_date(row['due_date'])}"),
            if (row['unit'] != null) Text("Rumah ${row['unit']}"),
            if ((row['part_paid'] ?? 0) > 0)
              Text(
                  "Total ${_currency.format(row['total'])} · Bertahap ${_currency.format(row['part_paid'])}${row['paid_at'] == null ? '' : ' · Pelunasan ${_currency.format(row['amount'])}'}"),
            if ((row['part_count'] ?? 0) > 0 && history != null)
              TextButton(
                  onPressed: () => history!(row),
                  child: const Text('Riwayat pembayaran bertahap')),
            if (row['paid_at'] == null && row['proposed'] != null)
              Text('Diajukan ${_currency.format(row["proposed"])}'),
            if (row['has_proof'] == true)
              const Text('Bukti transfer terlampir'),
            if (row['receipt_no'] != null && receipt != null)
              TextButton.icon(
                onPressed: () => receipt!(row),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Simpan kuitansi PDF'),
              ),
            if (row['automatic'] == true) const Text('Iuran bulanan'),
            if (unpaid && row['reminders'] == true)
              const Text('Pengingat aktif'),
            if (last.isNotEmpty) Text('Pengingat terakhir ${_date(last)}'),
            if (row['rejection_reason'] != null)
              Text("Ditolak · ${row['rejection_reason']}"),
            if (row['due_confirmations'] != null)
              Text("Referensi ${row['due_confirmations']['reference']}"),
            if (unpaid)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => confirm(row),
                  child: const Text('Konfirmasi'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
