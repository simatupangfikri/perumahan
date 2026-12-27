import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app/data/resident_service.dart';
import '../app/services/auth_service.dart';
import 'remote_section.dart';

const _documents = MethodChannel('perumahan/documents');

class TransferPicker extends StatefulWidget {
  const TransferPicker({
    super.key,
    required this.update,
    this.label = 'bukti transfer',
    this.mandatory = false,
  });
  final String label;
  final bool mandatory;
  final void Function(String?) update;
  @override
  State<TransferPicker> createState() => _TransferPickerState();
}

class _TransferPickerState extends State<TransferPicker> {
  Uint8List? proof;
  bool busy = false;
  String? error;
  Future<void> pick() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = await _documents.invokeMethod<Uint8List>('pickProof');
      if (!mounted || bytes == null) return;
      if (bytes.length > 2 * 1024 * 1024 || bytes.isEmpty) {
        throw const FormatException();
      }
      proof = bytes;
      widget.update(base64Encode(bytes));
    } catch (_) {
      error = 'Pilih file JPG atau PNG hingga 2 MB.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : pick,
              icon: const Icon(Icons.attach_file),
              label: Text(
                proof == null
                    ? 'Lampirkan ${widget.label}'
                    : 'Ganti ${widget.label}',
              ),
            ),
            Text(
              "${widget.mandatory ? 'Wajib' : 'Opsional'} · JPG atau PNG hingga 2 MB dan 8 megapiksel. Tutupi data yang tidak perlu.",
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (proof != null) ...[
              Image.memory(
                proof!,
                cacheWidth: 300,
                height: 115,
                errorBuilder: (_, e, s) => const Text('Gambar tidak terbaca.'),
              ),
              TextButton(
                onPressed: () {
                  widget.update(null);
                  setState(() => proof = null);
                },
                child: const Text('Hapus lampiran'),
              ),
            ],
          ],
        ),
      );
}

Future<void> saveLetter(
    BuildContext context, GoClient client, String path, RowData letter) async {
  try {
    final Uint8List data = await client.request('GET', path);
    if (!context.mounted) return;
    final result = await _documents.invokeMethod<bool>('saveReceipt',
        {'bytes': data, 'letter': true, 'number': letter['issued']});
    if (context.mounted && result == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Surat PDF disimpan.')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(appError(e))));
    }
  }
}

Future<void> saveReceipt(
    BuildContext context, GoClient client, String estate, RowData due,
    {int? part}) async {
  try {
    final path =
        '${estatePath(estate)}/dues/${segment(due['id'])}/receipt${part == null ? '' : '?part=$part'}';
    final Uint8List data = await client.request('GET', path);
    if (!context.mounted) return;
    final result = await _documents.invokeMethod<bool>('saveReceipt', {
      'bytes': data,
      'number': part ?? due['receipt_no'],
      if (part != null) 'part': true,
    });
    if (context.mounted && result == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kuitansi PDF disimpan.')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is PlatformException
                ? 'Kuitansi belum dapat disimpan.'
                : appError(e),
          ),
        ),
      );
    }
  }
}

class FinanceView extends StatefulWidget {
  const FinanceView({super.key, required this.service, required this.estate});
  final ResidentService service;
  final Estate estate;
  @override
  State<FinanceView> createState() => _FinanceViewState();
}

class _FinanceViewState extends State<FinanceView> {
  final money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );
  DateTime month = DateTime.now().toUtc().add(const Duration(hours: 7));
  bool annual = false;
  late Future<RowData> summary = load();
  late final StreamSubscription<Changes> subscription;
  Future<RowData> load() {
    final period = DateFormat(annual ? 'yyyy' : 'yyyy-MM').format(month);
    return widget.service.client.get(
      '${estatePath(widget.estate.id)}/finance?period=$period',
    );
  }

  void refresh() {
    final next = load();
    setState(() {
      summary = next;
    });
  }

  @override
  void initState() {
    super.initState();
    subscription = widget.service.sync.updates.listen((changes) {
      if (mounted &&
          (changes.affects('finance', widget.estate.id) ||
              changes.affects('access'))) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  void move(int n) {
    month = DateTime.utc(month.year, month.month + (annual ? 12 : 1) * n);
    refresh();
  }

  Widget line(String name, num value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          children: [
            Text(name),
            Text(
              money.format(value),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Keuangan perumahan'),
          actions: [
            IconButton(
              onPressed: refresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.estate.details['name'] ?? '',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final yearly in [false, true])
                    ChoiceChip(
                      label: Text(yearly ? 'Tahunan' : 'Bulanan'),
                      selected: annual == yearly,
                      onSelected: (_) {
                        annual = yearly;
                        refresh();
                      },
                    ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Sebelumnya',
                    onPressed: () => move(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat(
                        annual ? 'yyyy' : 'MMMM yyyy',
                        'id_ID',
                      ).format(month),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Berikutnya',
                    onPressed: () => move(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              RemoteSection(
                future: summary,
                retry: refresh,
                builder: (report) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xff12533f),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Saldo kas saat ini',
                            style: TextStyle(color: Colors.white),
                          ),
                          Text(
                            money.format(report['balance']),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    line('Saldo awal periode', report['opening']),
                    line('Pemasukan', report['income']),
                    line('Pengeluaran', report['expense']),
                    line('Saldo akhir periode', report['closing']),
                    const Divider(),
                    Text(
                      'Realisasi dan anggaran',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final b in (report['budgets'] as List).cast<RowData>())
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b['category']),
                            Text(
                              "${money.format(b['spent'])} dari ${money.format(b['amount'])}",
                            ),
                            LinearProgressIndicator(
                              value: b['amount'] == 0
                                  ? (b['spent'] == 0 ? 0 : 1)
                                  : (b['spent'] / b['amount'] as double).clamp(
                                      0.0,
                                      1.0,
                                    ),
                              color: b['spent'] > b['amount']
                                  ? Colors.deepOrange
                                  : const Color(0xff146c50),
                            ),
                          ],
                        ),
                      ),
                    if (annual) ...[
                      const Divider(),
                      Text(
                        'Arus kas bulanan',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      for (final m
                          in (report['months'] as List).cast<RowData>())
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(m['month']),
                          subtitle: Text(
                            "Masuk ${money.format(m['income'])}\nKeluar ${money.format(m['expense'])}",
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
