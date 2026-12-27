part of 'community_view.dart';

const _autoText =
    'Sistem hanya menyelesaikan selisih tercatat jika referensi bank unik dan semua kuitansi terkait tepat menutup nominal. Mutasi tanpa pasangan tetap perlu persetujuan.';
String _legLabel(RowData l) =>
    '${_rupiah.format(l['kind'] == 'expense' ? -l['amount'] : l['amount'])} · ${l['account']} ${l['bank_ref']} (${l['bank_day']}) → ${l['entry_ref'] == '' ? l['description'] : l['entry_ref']} (${l['entry_day']})';

class _ClearingPanel extends StatelessWidget {
  const _ClearingPanel(
      this.path, this.book, this.write, this.owner, this.refresh);
  final String path;
  final RowData book;
  final bool write, owner;
  final VoidCallback refresh;
  Future<void> change(BuildContext context, {List<RowData>? group}) async {
    final enabled = book['auto_resolve'] == true;
    final done = await editEntry(context,
        title: group != null
            ? 'Batalkan kelompok alokasi?'
            : enabled
                ? 'Nonaktifkan otomasi?'
                : 'Aktifkan otomasi?',
        submit: 'Konfirmasi',
        extra: group == null
            ? const Text(_autoText)
            : Column(children: [
                const Text(
                    'Semua pasangan ini dilepas di setiap bulan terkait. Kas dan riwayat tetap tersimpan.'),
                for (final l in group) Text(_legLabel(l))
              ]),
        fields: const [EntryField('Alasan', maxLength: 240)], save: (v) async {
      await Get.find<ResidentService>().client.post(path, {
        'month': book['month'],
        'version': book['version'],
        'reason': v.first,
        if (group == null) ...{
          'action': 'automation',
          'enabled': !enabled
        } else ...{
          'action': 'release',
          'batch': group.first['batch']
        }
      });
    });
    if (done && context.mounted) refresh();
  }

  Future<void> pick(BuildContext context, bool auto) async {
    final done = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => _ClearingScreen(path, book, auto)));
    if (done == true && context.mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<RowData>>{};
    for (final l in _bookRows(book['settlements'])) {
      (groups[l['batch']] ??= []).add(l);
    }
    final enabled = book['auto_resolve'] == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Alokasi gabungan dan lintas bulan',
          style: Theme.of(context).textTheme.titleMedium),
      Text(
          'Mutasi cocok bulan ini ${_rupiah.format(book["movement"] ?? 0)} · Beda waktu ${_rupiah.format(book["timing"] ?? 0)}'),
      if (write)
        Wrap(children: [
          FilledButton(
              onPressed: () => pick(context, false),
              child: const Text('Alokasi lintas bulan')),
          TextButton(
              onPressed: () => pick(context, true),
              child: const Text('Cari pasangan otomatis'))
        ]),
      ExpansionTile(
          title: Text('Otomasi selisih · ${enabled ? "Aktif" : "Nonaktif"}'),
          children: [
            const Text(_autoText),
            if (write && owner)
              OutlinedButton(
                  onPressed: () => change(context),
                  child: Text(
                      enabled ? 'Nonaktifkan otomasi' : 'Aktifkan otomasi'))
          ]),
      for (final items in groups.values)
        ExpansionTile(
            key: ValueKey(items.first['batch']),
            title: Text('${items.first["bank_ref"]} · ${items.length} alokasi'),
            subtitle: Text(
                '${items.first["actor"]}${items.first["locked"] == true ? " · Terkunci" : ""}'),
            children: [
              for (final l in items) Text(_legLabel(l)),
              if (write && items.first['locked'] != true)
                TextButton(
                    onPressed: () => change(context, group: items),
                    child: const Text('Batalkan kelompok'))
            ]),
      const Divider()
    ]);
  }
}

class _ClearingScreen extends StatefulWidget {
  const _ClearingScreen(this.path, this.book, this.auto);
  final String path;
  final RowData book;
  final bool auto;
  @override
  State<_ClearingScreen> createState() => _ClearingState();
}

class _ClearingState extends State<_ClearingScreen> {
  final api = Get.find<ResidentService>().client;
  final banks = <String>{}, cash = <String>{};
  String query = '';
  String get month => widget.book['month'];
  Future<RowData> load() => api.get('${widget.path}/pool?month=$month');
  late Future<RowData> data = load();
  void toggle(Set<String> set, String id) => setState(() {
        if (!set.remove(id)) set.add(id);
      });
  List<String> preview(List<RowData> rows, List<RowData> entries) {
    final result = <String>[];
    int j = 0, remaining = entries.first['amount'];
    for (final r in rows) {
      var left = (r['amount'] as int).abs();
      while (left > 0 && j < entries.length) {
        final e = entries[j];
        final n = left < remaining ? left : remaining;
        result.add(_legLabel({
          'account': r['account'],
          'kind': e['kind'],
          'bank_ref': r['reference'],
          'bank_day': r['day'],
          'amount': n,
          'entry_day': e['day'],
          'entry_ref': e['reference'],
          'description': e['description']
        }));
        left -= n;
        remaining -= n;
        if (remaining == 0) {
          j++;
          if (j < entries.length) {
            remaining = entries[j]['amount'];
          }
        }
      }
    }
    return result;
  }

  Future<void> submit(
      RowData pool, List<RowData> entries, List<String> lines) async {
    final done = await editEntry(context,
        title: 'Periksa alokasi',
        submit: 'Simpan alokasi',
        extra: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final l in lines) Text(l)]),
        fields: widget.auto
            ? const []
            : const [EntryField('Alasan', maxLength: 240)], save: (v) async {
      await api.post(widget.path, {
        'action': widget.auto ? 'resolve' : 'settle',
        'version': widget.book['version'],
        'month': month,
        'pool_version': pool['version'],
        'bank_ids': banks.toList(),
        if (!widget.auto) ...{
          'entry_ids': entries.map((e) => e['id']).toList(),
          'reason': v.first
        }
      });
    });
    if (done && mounted) Navigator.pop(context, true);
  }

  Widget content(RowData pool) {
    final auto = widget.auto;
    final options = _bookRows(pool['rows'])
        .where((r) =>
            !auto || r['rule'] == 'reference' && r['day'].startsWith(month))
        .toList();
    final rows = options.where((r) => banks.contains(r['id'])).toList();
    final ledger = _bookRows(pool['entries']);
    bool chosen(RowData e) =>
        e['bank'] == '' ? cash.contains(e['id']) : banks.contains(e['bank']);
    final entries = ledger.where(chosen).toList();
    final total = rows.fold<int>(0, (n, r) => n + (r['amount'] as int));
    final posted = entries.fold<int>(0,
        (n, e) => n + (e['amount'] as int) * (e['kind'] == 'expense' ? -1 : 1));
    final anchor =
        [...rows, ...entries].any((r) => r['day'].startsWith(month) == true);
    final same = rows.every((r) => (r['amount'] > 0) == (total > 0)) &&
        entries.every((e) => (e['kind'] == 'income') == (total > 0));
    final warning = banks.isEmpty
        ? 'Pilih mutasi.'
        : banks.length > 100 || (!auto && entries.length > 100)
            ? 'Maksimal 100 baris per sisi.'
            : auto
                ? ''
                : entries.isEmpty
                    ? 'Pilih transaksi kas.'
                    : !anchor
                        ? 'Sertakan transaksi bulan $month.'
                        : !same
                            ? 'Semua transaksi harus searah.'
                            : total != posted
                                ? 'Total belum sama.'
                                : '';
    final byID = {for (final e in ledger) e['id']: e};
    String label(RowData r) => [
          _bookLabel(r),
          if (r['entry'] != '') 'Selisih ${_rupiah.format(r["difference"])}',
          if (auto)
            for (final id in r['candidates']) '→ ${_bookLabel(byID[id]!)}'
        ].join('\n');
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(auto
          ? 'Pasangan berdasarkan referensi unik dan jumlah tepat untuk $month.'
          : 'Pilih transaksi searah dari bulan terbuka. Kas yang sudah tertaut ikut dipilih. Alokasi dimulai dari yang paling awal.'),
      TextField(
          decoration: const InputDecoration(
              labelText: 'Cari tanggal, uraian atau referensi'),
          onChanged: (v) => setState(() => query = v.trim().toLowerCase())),
      Text('Mutasi bank · ${rows.length} dipilih'),
      if (options.isEmpty) const Text('Tidak ada mutasi yang memenuhi syarat.'),
      for (final r in options)
        if (banks.contains(r['id']) || label(r).toLowerCase().contains(query))
          CheckboxListTile(
              value: banks.contains(r['id']),
              title: Text(label(r)),
              onChanged: (_) => toggle(banks, r['id'])),
      if (!auto) ...[
        Text('Kas · ${entries.length} dipilih'),
        for (final e in ledger)
          if (chosen(e) ||
              e['bank'] == '' && _bookLabel(e).toLowerCase().contains(query))
            CheckboxListTile(
                value: chosen(e),
                title: Text(
                    '${e["kind"] == "income" ? "Masuk" : "Keluar"} · ${_bookLabel(e)}'),
                onChanged:
                    e['bank'] == '' ? (_) => toggle(cash, e['id']) : null),
        Text(
            'Bank ${_rupiah.format(total)} · Kas ${_rupiah.format(posted)} · Selisih ${_rupiah.format(total - posted)}')
      ],
      if (warning != '') Text(warning),
      FilledButton(
          onPressed: warning.isEmpty
              ? () => submit(pool, entries,
                  auto ? rows.map(label).toList() : preview(rows, entries))
              : null,
          child: const Text('Periksa alokasi'))
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(
              widget.auto ? 'Cari pasangan otomatis' : 'Alokasi lintas bulan')),
      body: SafeArea(
          child: RemoteSection<RowData>(
              future: data,
              retry: () => setState(() {
                    data = load();
                  }),
              builder: content)));
}
