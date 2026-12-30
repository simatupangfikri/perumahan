part of 'community_view.dart';

List<RowData> _bookRows(dynamic data) => (data as List? ?? []).cast<RowData>();
bool _canSuggest(RowData v) =>
    v['rule'] == 'reference' || v['rule'] == 'date_amount';
String _ruleName(RowData v) => switch (v['rule']) {
      'reference' => 'Referensi dan jumlah sesuai',
      'date_amount' => 'Tanggal, arah dan nominal unik',
      'review' => 'Referensi sama, periksa selisih nominal',
      _ => 'Belum cocok'
    };
String _delta(int delta) => delta == 0
    ? 'Sesuai'
    : '${delta > 0 ? "Lebih" : "Kurang"} ${_rupiah.format(delta.abs())}';
String _bookLabel(RowData v) => [
      v['account'],
      v['description'],
      v['unit'],
      if ((v['id'] as String).startsWith('receipt-'))
        'Kuitansi #${v["id"].substring(8)}',
      v['reference'],
      v['day'],
      _rupiah.format(v['amount']),
      if (v['duplicate'] == true) 'Referensi berulang'
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
String _stamp(int seconds) => DateFormat('dd MMM yyyy HH:mm:ss')
    .format(DateTime.fromMillisecondsSinceEpoch(seconds * 1000));

class _AllocationScreen extends StatefulWidget {
  const _AllocationScreen(this.path, this.book, this.bank, this.cancel);
  final String path;
  final RowData book;
  final RowData? bank;
  final bool cancel;
  @override
  State<_AllocationScreen> createState() => _AllocationState();
}

class _AllocationState extends State<_AllocationScreen> {
  final reason = TextEditingController();
  final picked = <String>{};
  late final List<RowData> options;
  late final Map<String, RowData> entries;
  bool confirm = false, busy = false;
  String query = '';
  String? error;

  @override
  void initState() {
    super.initState();
    final row = widget.bank;
    entries = {
      for (final e in _bookRows(widget.book['entries'])) e['id'] as String: e
    };
    if (row == null) {
      options = _bookRows(widget.book['rows']).where(_canSuggest).toList();
      picked.addAll(options
          .where((v) => v['rule'] == 'reference')
          .take(100)
          .map((r) => r['id'] as String));
    } else {
      options = entries.values
          .where((v) =>
              (v['channel'] == '' || v['bank'] == row['id']) &&
              (v['kind'] == 'expense') == (row['amount'] < 0))
          .toList();
      picked.addAll(((row['entry_ids'] ?? row['candidates'] ?? []) as List)
          .cast<String>());
    }
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> submit(int diff) async {
    if (busy) {
      return;
    }
    final row = widget.bank;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Get.find<ResidentService>().client.post(widget.path, {
        'month': widget.book['month'],
        'version': widget.book['version'],
        if (row == null) ...{
          'action': 'auto',
          'bank_ids': picked.toList()
        } else ...{
          'action': widget.cancel ? 'cancel' : 'allocate',
          'bank_id': row['id'],
          'reason': reason.text.trim(),
          if (!widget.cancel) ...{
            'entry_ids': picked.toList(),
            'allow_difference': diff != 0 && confirm
          }
        }
      });
      if (mounted) {
        context.popIfCurrent(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = appError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.bank;
    final cancel = widget.cancel;
    final chosen = options.where((e) => picked.contains(e['id']));
    final total = chosen.fold<int>(0, (n, e) => n + (e['amount'] as int).abs());
    final diff = row == null ? 0 : (row['amount'] as int).abs() - total;
    final note = row != null &&
        (cancel ||
            row['entry'] != '' ||
            row['duplicate'] == true ||
            diff != 0 ||
            chosen.any((e) =>
                e['duplicate'] == true ||
                ((e['reference'] ?? '') != '' &&
                    e['reference'].toLowerCase() !=
                        row['reference'].toLowerCase())));
    final ready = !busy &&
        (cancel || (picked.isNotEmpty && (diff == 0 || confirm))) &&
        (!note || reason.text.trim().isNotEmpty);
    final visible = options
        .where((e) => _bookLabel(e).toLowerCase().contains(query))
        .toList();
    final screen = Scaffold(
        appBar: AppBar(
            title: Text(cancel
                ? 'Pembatalan'
                : row == null
                    ? 'Usulan otomatis'
                    : 'Alokasi bank')),
        body: SafeArea(
            child: AbsorbPointer(
                absorbing: busy,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Buku ${widget.book["month"]}',
                      style: Theme.of(context).textTheme.titleLarge),
                  if (row != null) Text(_bookLabel(row)),
                  if (cancel) ...[
                    const Text(
                        'Seluruh alokasi mutasi ini akan dilepas. Kuitansi dan transaksi kas tetap tersimpan.'),
                    for (final item in chosen)
                      ListTile(title: Text(_bookLabel(item)))
                  ] else ...[
                    Text(row == null
                        ? 'Periksa usulan sebelum menyimpan. Hingga 100 mutasi dengan referensi dan total sesuai dipilih di awal.'
                        : 'Pilih satu atau beberapa transaksi searah. Maksimal 100 transaksi.'),
                    if (options.length > 6)
                      TextField(
                          decoration: const InputDecoration(
                              labelText: 'Cari transaksi'),
                          onChanged: (v) => setState(() {
                                query = v.trim().toLowerCase();
                              })),
                    if (visible.isEmpty)
                      const Text('Tidak ada transaksi yang cocok.'),
                    for (final v in visible)
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(_bookLabel(v)),
                          subtitle: row == null
                              ? Text([
                                  _ruleName(v),
                                  for (final id in v['candidates'])
                                    _bookLabel(entries[id]!)
                                ].join('\n'))
                              : null,
                          value: picked.contains(v['id']),
                          onChanged:
                              picked.length >= 100 && !picked.contains(v['id'])
                                  ? null
                                  : (value) => setState(() {
                                        if (value == true) {
                                          picked.add(v['id']);
                                        } else {
                                          picked.remove(v['id']);
                                        }
                                        confirm = false;
                                        error = null;
                                      })),
                    Text('${picked.length} dipilih · ${_rupiah.format(total)}',
                        style: Theme.of(context).textTheme.titleMedium),
                    if (row != null && picked.isNotEmpty) ...[
                      Text(_delta(diff)),
                      if (diff != 0)
                        CheckboxListTile(
                            value: confirm,
                            onChanged: (v) => setState(() {
                                  confirm = v == true;
                                }),
                            title: const Text(
                                'Catat selisih ini untuk ditinjau. Tutup buku akan tertahan.'))
                    ]
                  ],
                  if (row != null)
                    TextField(
                        controller: reason,
                        maxLength: 240,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                            labelText: note
                                ? 'Alasan atau catatan'
                                : 'Catatan (opsional)')),
                  if (error != null)
                    Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  FilledButton(
                      onPressed: ready ? () => submit(diff) : null,
                      child: Text(cancel
                          ? 'Batalkan seluruh alokasi'
                          : row == null
                              ? 'Terapkan pilihan'
                              : diff == 0
                                  ? 'Simpan alokasi'
                                  : 'Catat selisih'))
                ]))));
    return PopScope(canPop: !busy, child: screen);
  }
}

class _BookHistory extends StatefulWidget {
  const _BookHistory(this.path, this.month);
  final String path, month;
  @override
  State<_BookHistory> createState() => _HistoryState();
}

class _HistoryState extends State<_BookHistory> {
  bool only = true;
  final pages = <int>[0];
  late Future<RowData> data = load();
  Future<RowData> load() => Get.find<ResidentService>().client.get(
      '${widget.path}/reconciliations?month=${widget.month}${pages.last > 0 ? "&before=${pages.last}" : ""}${only ? "&filter=cancellations" : ""}');
  void showPage(VoidCallback update) => setState(() {
        update();
        data = load();
      });
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text('Riwayat ${widget.month}')),
      body: SafeArea(
          child: Column(children: [
        SwitchListTile(
            value: only,
            title: const Text('Hanya pembatalan'),
            onChanged: (v) => showPage(() {
                  only = v;
                  pages
                    ..clear()
                    ..add(0);
                })),
        Expanded(
            child: FutureBuilder<RowData>(
                future: data,
                builder: (context, s) {
                  if (s.hasError) {
                    return TextButton(
                        onPressed: () => showPage(() {}),
                        child: Text('${appError(s.error!)} · Coba lagi'));
                  }
                  if (s.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final rows = _bookRows(s.data!['rows']);
                  final next = s.data!['next'] as int;
                  return ListView(key: ValueKey((only, pages.last)), children: [
                    if (rows.isEmpty)
                      const ListTile(title: Text('Belum ada riwayat.')),
                    for (final r in rows) event(r, r['snapshot']),
                    Wrap(children: [
                      if (pages.length > 1)
                        TextButton(
                            onPressed: () => showPage(() {
                                  pages.removeLast();
                                }),
                            child: const Text('Lebih baru')),
                      if (next > 0)
                        TextButton(
                            onPressed: () => showPage(() {
                                  pages.add(next);
                                }),
                            child: const Text('Lebih lama'))
                    ])
                  ]);
                }))
      ])));
  Widget event(RowData r, RowData snap) => ExpansionTile(
          title: Text(
              '${_BooksState.names[r["action"]] ?? r["action"]} · ${snap["legs"] != null ? "Alokasi gabungan" : snap["reference"] ?? (r["action"] == "legacy_unlink" ? "Arsip" : "Tunai")}'),
          subtitle: Text('${r["actor"]} · ${_stamp(r["at"])}'),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.all(16),
          children: [
            for (final l in _bookRows(snap['legs'])) Text(_legLabel(l)),
            if (snap['legs'] == null && snap['amount'] != null)
              Text(
                  '${snap["day"]} · ${snap["account"]} · ${_rupiah.format(snap["amount"])}'),
            if (r['reason'] != '') Text(r['reason']),
            for (final key in ['before', 'after'])
              if (snap[key] != null) ...[
                Text(snap['legs'] != null
                    ? (key == 'before' ? 'Sebelum' : 'Sesudah')
                    : key == 'before'
                        ? 'Sebelum · ${_delta(snap["old_difference"])}'
                        : 'Sesudah · ${_delta(snap["difference"])}'),
                for (final e in _bookRows(snap[key]))
                  Text([
                    _bookLabel(e),
                    if (e['matched_by'] != null)
                      '${e["matched_by"]} · ${_stamp(e["matched_at"])}'
                  ].join('\n'))
              ]
          ]);
}
