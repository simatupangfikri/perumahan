part of 'community_view.dart';

void openBook(BuildContext context, Estate estate,
    {String? initial, String? bank}) {
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _Books(estate, initial, bank)));
}

class _Books extends StatefulWidget {
  const _Books(this.estate, this.initial, this.bank);
  final String? bank;
  final String? initial;
  final Estate estate;
  @override
  State<_Books> createState() => _BooksState();
}

class _BooksState extends State<_Books> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  bool differencesOnly = false;
  late String? pinned = widget.bank;
  late DateTime month = widget.initial == null
      ? DateTime.now().toUtc().add(const Duration(hours: 7))
      : DateTime.tryParse('${widget.initial}-01') ??
          DateTime.now().toUtc().add(const Duration(hours: 7));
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
      differencesOnly = false;
      pinned = null;
      month = DateTime.utc(month.year, month.month + n);
      data = load();
    });
  }

  static const names = {
    'settle': 'Alokasi gabungan',
    'resolve': 'Pencocokan referensi',
    'automation': 'Otomasi selisih',
    'release': 'Pembatalan kelompok',
    'import': 'Impor CSV',
    'request': 'Ajukan pengeluaran',
    'limit': 'Atur batas',
    'approve': 'Setujui',
    'reject': 'Tolak',
    'match': 'Cocokkan',
    'auto': 'Pencocokan otomatis',
    'allocate': 'Alokasi',
    'cancel': 'Pembatalan',
    'legacy_unlink': 'Pembatalan lama',
    'pull': 'Impor bank',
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
    if (!ready || result == null || !mounted || !context.isCurrentRoute) return;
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
                      onPressed: () => dialog.popIfCurrent(false),
                      child: const Text('Tutup')),
                  if (live)
                    FilledButton(
                        onPressed: () => dialog.popIfCurrent(true),
                        child: const Text('Impor mutasi'))
                ]));
    if (confirmed != true || !mounted || !context.isCurrentRoute) return;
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
    final bank = action == 'discard';
    String category = 'Keamanan';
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
              optional: action == 'cash', maxLength: 240)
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
      final input = <String, dynamic>{
        'action': action,
        'month': b['month'],
        'version': b['version'],
        if (bank) 'bank_id': v!['id'],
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
    final entries = {for (final e in _bookRows(b['entries'])) e['id']: e};
    final hasDifferences = (b['differences'] ?? 0) > 0;
    final suggestions = _bookRows(b['rows']).where(_canSuggest).length;
    Future<void> allocate([RowData? row, bool cancel = false]) async {
      final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => _AllocationScreen(path, b, row, cancel)));
      if (mounted && done == true) {
        refresh();
      }
    }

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
          'Kas via bank ${_rupiah.format(b["bank"])} · Tunai ${_rupiah.format(b["cash"])}'),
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
      _ClearingPanel(path, b, write, owner, refresh),
      Text('Mutasi bank · ${b["differences"] ?? 0} berselisih',
          style: Theme.of(context).textTheme.titleMedium),
      Text(
          'Kurang ${_rupiah.format(b["short"] ?? 0)} · Lebih ${_rupiah.format(b["excess"] ?? 0)}'),
      if ((b['differences'] ?? 0) > 0)
        const Text(
            'Mutasi berselisih belum masuk total bank. Selesaikan setiap selisih sebelum tutup buku.'),
      Wrap(children: [
        if (write && suggestions > 0)
          FilledButton(
              onPressed: () => allocate(),
              child: Text('Cocokkan otomatis ($suggestions)')),
        TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => _BookHistory(path, b['month']))),
            child: const Text('Riwayat alokasi dan pembatalan'))
      ]),
      if (hasDifferences)
        SwitchListTile(
            title: const Text('Hanya mutasi berselisih'),
            value: differencesOnly,
            onChanged: (v) => setState(() {
                  differencesOnly = v;
                })),
      if (pinned != null)
        ListTile(
            title: const Text('Mutasi dari tindak lanjut'),
            subtitle: TextButton(
                onPressed: () => setState(() => pinned = null),
                child: const Text('Tampilkan semua mutasi'))),
      for (final v in _bookRows(b['rows']).where((v) =>
          (pinned == null || pinned == v['id']) &&
          (!hasDifferences || !differencesOnly || v['difference'] != 0)))
        card(
            v,
            [
              v["account"],
              if (v["batch"] != null)
                'Alokasi gabungan'
              else if (v["entry"] == "")
                _ruleName(v)
              else ...[
                '${_rupiah.format(v["allocated"] ?? v["amount"])} dialokasikan · ${_delta(v["difference"] ?? 0)}',
                for (final id in v["entry_ids"] ?? [v["entry"]])
                  if (entries[id] != null) _bookLabel(entries[id]!)
              ]
            ].join('\n'),
            [
              if (write && v['batch'] == null) ...[
                TextButton(
                    onPressed: () => allocate(v),
                    child:
                        Text(v['entry'] == '' ? 'Cocokkan' : 'Ubah alokasi')),
                if (v['entry'] == '')
                  button('discard', v)
                else
                  TextButton(
                      onPressed: () => allocate(v, true),
                      child: const Text('Batalkan rekonsiliasi'))
              ]
            ]),
      const Divider(),
      const Text('Buku kas'),
      for (final v in b['entries'])
        card(
            v,
            '${v["kind"] == "expense" ? "Keluar" : "Masuk"} · ${v["channel"] == "cash" ? "Tunai" : v["channel"] == "bank" ? "Bank" : v["channel"] == "settled" ? "Alokasi gabungan" : v["channel"] == "difference" ? "Berselisih" : "Belum ditandai"}',
            [
              if (write && (v['channel'] == '' || v['channel'] == 'cash'))
                button(v['channel'] == '' ? 'cash' : 'unlink', v)
            ]),
      ExpansionTile(title: const Text('Riwayat'), children: [
        for (final h in b['history'])
          ListTile(
              title:
                  Text('${names[h["action"]] ?? h["action"]} · ${h["actor"]}'),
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
