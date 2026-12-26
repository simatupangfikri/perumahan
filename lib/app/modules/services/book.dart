part of 'community_view.dart';

void openBook(BuildContext context, Estate estate) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _Books(estate)));
}

class _Books extends StatefulWidget {
  const _Books(this.estate);
  final Estate estate;
  @override
  State<_Books> createState() => _BooksState();
}

class _BooksState extends State<_Books> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  DateTime month = DateTime.now().toUtc().add(const Duration(hours: 7));
  String get period => DateFormat('yyyy-MM').format(month);
  String get path => '${estatePath(widget.estate.id)}/management/finance/book';
  Future<RowData> load() => service.client.get('$path?month=$period');
  late Future<RowData> data = load();
  void refresh() => setState(() {
        data = load();
      });
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (mounted &&
          (e.affects('finance', widget.estate.id) ||
              e.affects('access', widget.estate.id))) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  void shift(int n) {
    setState(() {
      month = DateTime.utc(month.year, month.month + n);
      data = load();
    });
  }

  static const names = {
    'import': 'Impor CSV',
    'request': 'Ajukan pengeluaran',
    'limit': 'Atur batas',
    'approve': 'Setujui',
    'reject': 'Tolak',
    'match': 'Cocokkan',
    'cash': 'Tandai tunai',
    'unlink': 'Lepas pencocokan',
    'discard': 'Hapus mutasi',
    'close': 'Tutup buku',
    'reopen': 'Buka kembali'
  };
  String line(RowData v) =>
      '${v["day"]} · ${v["reference"] ?? ""} ${v["description"]} · ${_rupiah.format(v["amount"])}';
  Future<void> preview(RowData b) async {
    RowData? result;
    final ready = await editEntry(context,
        title: 'Periksa mutasi BRIAPI',
        fields: [
          EntryField('Tanggal mutasi (WIB)',
              value: '$period-01', date: true, past: true)
        ], save: (values) async {
      if (!values.first.startsWith('$period-')) {
        throw const ApiError('Pilih tanggal dalam bulan buku ini.');
      }
      result = await service.client.post(
          '$path/preview', {'day': values.first, 'version': b['version']});
    });
    if (!ready || result == null || !mounted) return;
    final data = result!;
    final rows = (data['rows'] as List).cast<RowData>();
    final live = data['mode'] == 'production' &&
        (data['id'] as String).isNotEmpty &&
        rows.isNotEmpty;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
                title: Text(data['mode'] == 'sandbox'
                    ? 'Simulasi BRIAPI'
                    : 'Periksa mutasi'),
                scrollable: true,
                content: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rows.isEmpty
                          ? 'Tidak ada mutasi.'
                          : '${rows.first["account"]} · ${rows.length} mutasi'),
                      if (data['mode'] == 'sandbox')
                        const Text('Data uji hanya untuk dilihat.'),
                      for (final row in rows)
                        Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(line(row)))
                    ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Tutup')),
                  if (live)
                    FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('Impor mutasi'))
                ]));
    if (confirmed != true || !mounted) return;
    try {
      await service.client.post(path, {
        'action': 'pull',
        'preview': data['id'],
        'month': b['month'],
        'version': b['version']
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
    if (mounted) refresh();
  }

  Future<void> act(RowData b, String action, RowData? v) async {
    final match = action == 'match';
    final bank = match || action == 'discard';
    final entries = (b['entries'] as List).cast<RowData>();
    String? selected;
    String category = 'Keamanan';
    final options = match
        ? entries
            .where((e) =>
                e['channel'] == '' &&
                (e['kind'] == 'expense' ? -e['amount'] : e['amount']) ==
                    v!['amount'])
            .toList()
        : <RowData>[];
    final fields = switch (action) {
      'import' => const [
          EntryField('Nama rekening', maxLength: 64),
          EntryField('Tempel CSV', maxLength: 55000, lines: 5)
        ],
      'request' => [
          EntryField('Tanggal (YYYY-MM-DD)', value: '$period-01'),
          const EntryField('Keterangan', maxLength: 240),
          const EntryField('Rupiah bulat')
        ],
      'limit' => [
          EntryField('Batas rupiah, 0 untuk menonaktifkan',
              value: '${b["limit"]}'),
          const EntryField('Alasan', maxLength: 240)
        ],
      _ => [
          EntryField('Alasan atau catatan',
              optional: match || action == 'cash', maxLength: 240)
        ]
    };
    final ok = await editEntry(context,
        title: names[action]!,
        submit: 'Konfirmasi',
        fields: fields,
        extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              '${b["month"]} · ${v == null ? "Saldo akhir ${_rupiah.format(b["closing"])}" : line(v)}'),
          if (action == 'close')
            const Text(
                'Penutupan mengunci semua transaksi dan anggaran sampai akhir bulan ini.'),
          if (action == 'import')
            const Text(
                'Baris pertama wajib tanggal,referensi,nominal,keterangan. Gunakan nominal rupiah negatif untuk pengeluaran. Maksimal 500 baris per bulan.'),
          if (match)
            DropdownButtonFormField<String>(
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Transaksi yang cocok'),
                items: [
                  for (final r in options)
                    DropdownMenuItem(
                        value: r['id'] as String,
                        child: Text(line(r), overflow: TextOverflow.ellipsis))
                ],
                onChanged: (x) => selected = x),
          if (action == 'request')
            DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: category,
                items: [
                  for (final title in [
                    'Keamanan',
                    'Kebersihan',
                    'Infrastruktur',
                    'Utilitas',
                    'Administrasi',
                    'Lainnya'
                  ])
                    DropdownMenuItem(value: title, child: Text(title))
                ],
                onChanged: (x) => category = x!)
        ]), save: (values) async {
      if (match && selected == null) {
        throw const ApiError('Pilih transaksi dengan nilai yang sama.');
      }
      final input = <String, dynamic>{
        'action': action,
        'month': b['month'],
        'version': b['version'],
        if (bank) 'bank_id': v!['id'],
        if (match) 'entry_id': selected,
        if (!bank && v != null) 'entry_id': v['id']
      };
      if (action == 'import') {
        input.addAll({'account': values.first, 'csv': values.last});
      } else if (action == 'request') {
        input.addAll({
          'category': category,
          'day': values.first,
          'description': values[1],
          'amount': int.tryParse(values.last)
        });
      } else {
        input['reason'] = values.last;
        if (action == 'limit') {
          input['amount'] = int.tryParse(values.first);
        }
      }
      await service.client.post(path, input);
    });
    if (ok && mounted) {
      refresh();
    }
  }

  Widget content(RowData b) {
    final mustRead = widget.estate.duty == 'auditor';
    final owner = widget.estate.role == 'owner';
    final locked = period.compareTo(b['through']) <= 0;
    final write = !locked && !mustRead;
    Widget button(String key, [RowData? row]) =>
        TextButton(onPressed: () => act(b, key, row), child: Text(names[key]!));
    Widget card(RowData v, String status, List<Widget> actions) => Card(
        child: ListTile(
            title: Text(line(v)),
            subtitle:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(status),
              if (v['duplicate'] == true) const Text('Referensi ganda'),
              Wrap(children: actions)
            ])));
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text('Saldo akhir ${_rupiah.format(b["closing"])}',
          style: Theme.of(context).textTheme.titleLarge),
      Text(
          'Mutasi bank ${_rupiah.format(b["bank"])} · Tunai ${_rupiah.format(b["cash"])}'),
      Text(locked
          ? 'Terkunci sampai ${b["through"]}'
          : '${b["remaining"]} belum selesai'),
      if (b['earlier'] != '') Text('Selesaikan ${b["earlier"]} dahulu.'),
      Wrap(children: [
        if (write) ...[
          button('import'),
          if (b['bank_source'] != null && b['bank_source'] != '')
            TextButton(
                onPressed: () => preview(b),
                child: const Text('Mutasi BRIAPI')),
          button('request'),
          if (owner) button('limit')
        ],
        if (owner &&
            !locked &&
            b['remaining'] == 0 &&
            b['earlier'] == '' &&
            period.compareTo(DateFormat('yyyy-MM').format(
                    DateTime.now().toUtc().add(const Duration(hours: 7)))) <
                0)
          button('close'),
        if (owner && period == b['through']) button('reopen')
      ]),
      for (final v in b['requests'])
        card(v, '${v["state"]} · ${v["reason"]}', [
          if (write && v['state'] == 'pending' && v['mine'] == false) ...[
            button('approve', v),
            button('reject', v)
          ]
        ]),
      const Divider(),
      const Text('Mutasi bank'),
      for (final v in b['rows'])
        card(
            v,
            '${v["account"]} · ${v["entry"] == "" ? "Belum cocok" : "Sudah cocok"}',
            [
              if (write && v['entry'] == '') ...[
                button('match', v),
                button('discard', v)
              ]
            ]),
      const Divider(),
      const Text('Buku kas'),
      for (final v in b['entries'])
        card(
            v,
            '${v["kind"] == "expense" ? "Keluar" : "Masuk"} · ${v["channel"] == "cash" ? "Tunai" : v["channel"] == "bank" ? "Bank" : "Belum ditandai"}',
            [if (write) button(v['channel'] == '' ? 'cash' : 'unlink', v)]),
      ExpansionTile(title: const Text('Riwayat'), children: [
        for (final h in b['history'])
          ListTile(
              title: Text('${names[h["action"]]} · ${h["actor"]}'),
              subtitle: Text(
                  '${DateTime.fromMillisecondsSinceEpoch(h["at"] * 1000)} · ${h["detail"]}'))
      ])
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Rekonsiliasi'), actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
              onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left)),
          Text(period),
          IconButton(
              onPressed: () => shift(1), icon: const Icon(Icons.chevron_right))
        ]),
        Expanded(
            child: FutureBuilder<RowData>(
                future: data,
                builder: (context, s) {
                  if (s.hasError) return Text(appError(s.error!));
                  if (!s.hasData || s.data!['month'] != period) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return content(s.data!);
                }))
      ])));
}
