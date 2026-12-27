part of 'community_view.dart';

class _WaterFilter {
  _WaterFilter(String focus)
      : filter = focus == 'utility_missing'
            ? 'Belum dibaca'
            : focus == 'utility_pending'
                ? 'Menunggu verifikasi'
                : 'Semua rumah';
  String filter;
  String month = '', tab = 'Rumah', search = '';
  int limit = 20;
}

class _Water extends StatefulWidget {
  const _Water(this.data, this.filter, this.path, this.photo, this.reload);
  final RowData data;
  final _WaterFilter filter;
  final String path;
  final Future<void> Function(String) photo;
  final VoidCallback reload;
  @override
  State<_Water> createState() => _WaterState();
}

class _WaterState extends State<_Water> {
  RowData get data => widget.data;
  _WaterFilter get selection => widget.filter;
  String get month => data['month'];
  bool get owner => data['owner'];
  Future<void> run(Future<bool> form) async {
    if (await form && mounted) {
      widget.reload();
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data meter air disimpan.')));
    }
  }

  void shift(int by) {
    final initial = DateTime.parse('$month-01');
    final next = DateTime(initial.year, initial.month + by);
    if (next.year < 1900 || next.year > 9998) return;
    selection.month = DateFormat('yyyy-MM').format(next);
    selection.limit = 20;
    widget.reload();
  }

  Future<void> pick() async {
    final now = DateTime.parse('$month-01');
    final v = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(1900),
        lastDate: DateTime(9998, 12, 31),
        helpText: 'Pilih tanggal dalam bulan pembacaan');
    if (v != null && mounted) {
      selection.month = DateFormat('yyyy-MM').format(v);
      selection.limit = 20;
      widget.reload();
    }
  }

  Widget button(String text, VoidCallback task) =>
      OutlinedButton(onPressed: task, child: Text(text));
  Widget card(String title, List<Widget> content) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                ...content
              ])));
  List<Widget> reading(RowData r) {
    final cancelled = r['state'] == 'cancelled';
    final pending = r['state'] == '';
    return [
      Text(cancelled
          ? 'Dibatalkan'
          : pending
              ? 'Menunggu verifikasi'
              : r['state']),
      Text(
          "${r['day']} · ${r['serial'] == '' ? 'Meter lama' : r['serial']} · ${r['payer']}"),
      Text("${r['previous']} → ${r['current']} m³"),
      _waterPrice(r),
      if (r['note'] != '') Text(r['note']),
      if (r['due'] != '' && r['total'] > 0) Text("Jatuh tempo ${r['due']}"),
      Wrap(spacing: 8, children: [
        button('Lihat bukti', () => widget.photo(r['id'])),
        if (owner && pending) ...[
          button(
              'Verifikasi',
              () => run(
                  _verifyWater(context, widget.path, r, data['today'], false))),
          if (r['can_cancel'])
            button(
                'Batalkan bacaan',
                () => run(
                    _verifyWater(context, widget.path, r, data['today'], true)))
        ]
      ])
    ];
  }

  Widget house(RowData h, RowData? r) {
    final past = (h['last_day'] as String).isNotEmpty &&
        h['last_day'].substring(0, 7).compareTo(month) > 0;
    final future = month.compareTo(data['today'].substring(0, 7)) > 0;
    final payer = h['payer'] != '';
    return card("${h['label']} · ${payer ? h['name'] : 'Tanpa pembayar'}", [
      if (r != null)
        ...reading(r)
      else ...[
        const Text('Belum dibaca'),
        if (h['version'] != '')
          Text(
              "Terakhir ${h['last_day']} · ${h['serial']} · ${h['previous']} m³"),
        if (h['carry'] > 0) Text("Bawaan meter lama ${h['carry']} m³"),
        if (!payer) const Text('Tentukan pembayar sebelum mencatat.'),
        if (past) const Text('Sudah ada catatan lebih baru.'),
      ],
      if (h['serial'] != '' && r != null && h['serial'] != r['serial'])
        Text("Meter aktif ${h['serial']} · ${h['previous']} m³"),
      if (!past && !future)
        Wrap(spacing: 8, children: [
          if (payer && r == null)
            button('Catat meter',
                () => run(_readWater(context, widget.path, data, h, false))),
          if (!h['pending'])
            button('Ganti meter',
                () => run(_readWater(context, widget.path, data, h, true))),
        ])
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final homes = _bookRows(data['homes']),
        readings = _bookRows(data['readings']),
        swaps = _bookRows(data['swaps']);
    final current = readings.where((r) => r['state'] != 'cancelled');
    final index = {for (final r in current) r['house']: r};
    final unread = homes.where((h) => !index.containsKey(h['id'])).length;
    final due = current
        .where((r) => r['state'] == 'Ditagihkan')
        .fold<int>(0, (sum, r) => sum + (r['total'] as int));
    final volume = current.fold<int>(0, (sum, r) => sum + (r['units'] as int));
    final tariff = data['tariff'];
    final tiers = _bookRows(tariff['tiers']);
    final tab = owner
        ? selection.tab
        : selection.tab == 'Penggantian'
            ? 'Penggantian'
            : 'Bacaan';
    bool match(RowData h) => h.values
        .join(' ')
        .toLowerCase()
        .contains(selection.search.trim().toLowerCase());
    bool include(RowData h) {
      if (!match(h)) return false;
      final r = index[h['id']];
      return switch (selection.filter) {
        'Belum dibaca' => r == null,
        'Tanpa pembayar' => h['payer'] == '',
        'Menunggu verifikasi' => r?['state'] == '',
        'Selesai' => r != null && r['state'] != '',
        'Lonjakan' => r?['spike'] == true,
        _ => true
      };
    }

    final rows = tab == 'Rumah'
        ? homes.where(include)
        : tab == 'Bacaan'
            ? readings.where(match)
            : swaps.where(match);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(
            tooltip: 'Bulan sebelumnya',
            onPressed: () => shift(-1),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
            child: TextButton.icon(
                onPressed: pick,
                icon: const Icon(Icons.calendar_month),
                label: Text(_waterMonth(month)))),
        IconButton(
            tooltip: 'Bulan berikutnya',
            onPressed: () => shift(1),
            icon: const Icon(Icons.chevron_right))
      ]),
      if (owner) ...[
        Text(
            "${homes.length - unread} dari ${homes.length} rumah dibaca · $unread belum dibaca"),
        if (homes.isNotEmpty)
          LinearProgressIndicator(
              value: (homes.length - unread) / homes.length),
        Text(
            "${current.where((r) => r['state'] == '').length} perlu verifikasi · ${homes.where((h) => h['payer'] == '').length} tanpa pembayar")
      ],
      Text("$volume m³ tercatat · ${_rupiah.format(due)} ditagihkan"),
      card('Tarif air', [
        if (tiers.isEmpty)
          const Text('Belum ada tarif untuk periode ini.')
        else
          Text("Berlaku sejak ${_waterMonth(tariff['month'])}"),
        for (final (i, t) in tiers.indexed)
          Text(
              "${t['upto'] > 0 ? '${i == 0 ? 1 : tiers[i - 1]['upto'] + 1}–${t['upto']} m³' : i == 0 ? 'Semua pemakaian' : 'Di atas ${tiers[i - 1]['upto']} m³'} · ${_rupiah.format(t['rate'])} / m³"),
        if (tariff['note'] != '') Text(tariff['note']),
        if (owner)
          button('Atur tarif',
              () => run(_setWaterTariff(context, widget.path, data)))
      ]),
      Wrap(spacing: 6, children: [
        for (final name in [if (owner) 'Rumah', 'Bacaan', 'Penggantian'])
          ChoiceChip(
              label: Text(name),
              selected: name == tab,
              onSelected: (_) => setState(() {
                    selection.tab = name;
                    selection.search = '';
                    selection.limit = 20;
                  }))
      ]),
      if (tab == 'Rumah')
        DropdownButton<String>(
            isExpanded: true,
            value: selection.filter,
            items: [
              for (final name in [
                'Semua rumah',
                'Belum dibaca',
                'Tanpa pembayar',
                'Menunggu verifikasi',
                'Selesai',
                'Lonjakan'
              ])
                DropdownMenuItem(value: name, child: Text(name))
            ],
            onChanged: (v) => setState(() {
                  selection.filter = v ?? 'Semua rumah';
                  selection.limit = 20;
                })),
      if (tab == 'Penggantian') const Text('Riwayat penggantian semua bulan'),
      TextFormField(
          key: ValueKey(tab),
          initialValue: selection.search,
          decoration: const InputDecoration(
              labelText: 'Cari rumah atau meter',
              prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() {
                selection.search = v;
                selection.limit = 20;
              })),
      if (rows.isEmpty)
        const Padding(
            padding: EdgeInsets.all(14),
            child: Text('Belum ada data yang sesuai.')),
      for (final v in rows.take(selection.limit))
        if (tab == 'Rumah')
          house(v, index[v['id']])
        else if (tab == 'Bacaan')
          card(v['label'], reading(v))
        else
          card(v['label'], [
            Text(
                "${v['day']} · ${v['old']} · ${v['previous']} → ${v['final']} m³"),
            Text("Meter baru ${v['serial']} · Awal ${v['initial']} m³"),
            Text(v['note']),
            button('Lihat bukti', () => widget.photo(v['id']))
          ]),
      if (rows.length > selection.limit)
        button('Tampilkan lagi', () => setState(() => selection.limit += 20))
    ]);
  }
}
