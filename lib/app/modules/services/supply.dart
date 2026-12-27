part of 'community_view.dart';

class _SupplyFilter {
  _SupplyFilter(String focus)
      : tab = focus == 'stock_late' ? 'Pesanan' : 'Stok',
        alerts = focus == 'stock_late' || focus == 'stock_low';
  String tab;
  bool alerts;
  String search = '';
}

const _purchaseState = {
  'ordered': 'Dipesan',
  'partial': 'Diterima sebagian',
  'received': 'Diterima lengkap',
  'closed': 'Sisa ditutup',
  'cancelled': 'Dibatalkan',
  'pending': 'Menunggu persetujuan',
  'posted': 'Tercatat di kas',
  'approved': 'Disetujui dan tercatat di kas',
  'rejected': 'Ditolak'
};

class _Supply extends StatefulWidget {
  const _Supply(
      this.board, this.filter, this.path, this.submit, this.photo, this.reload);
  final RowData board;
  final _SupplyFilter filter;
  final String path;
  final Future<void> Function(RowData, [String?]) submit;
  final Future<void> Function(String) photo;
  final VoidCallback reload;
  @override
  State<_Supply> createState() => _SupplyState();
}

class _SupplyState extends State<_Supply> {
  _SupplyFilter get filter => widget.filter;
  bool get owner => widget.board['editor'] == true;
  String get today => widget.board['today'];
  List<RowData> rows(String key) => _bookRows(widget.board['supply'][key]);
  bool active(RowData v) =>
      v['active'] == true &&
      ((v['contract_end'] ?? '') == '' ||
          (v['contract_end'] as String).compareTo(today) >= 0);
  bool ongoing(RowData p) => ['ordered', 'partial'].contains(p['state']);
  bool lateOrder(RowData p) =>
      ongoing(p) && (p['due'] as String).compareTo(today) < 0;
  bool payable(RowData p) =>
      ['received', 'closed'].contains(p['state']) &&
      ['', 'rejected'].contains(p['bill']);
  bool matches(RowData row) => row.values
      .join(' ')
      .toLowerCase()
      .contains(filter.search.trim().toLowerCase());

  void saved(bool ok) {
    if (ok && mounted) widget.reload();
  }

  Future<void> catalog([RowData? part]) async {
    final path = widget.path;
    final fixed = (part?['version'] ?? 0) > 0;
    saved(await editEntry(context,
        title: part == null ? 'Tambah barang' : 'Atur barang',
        fields: [
          if (part == null) const EntryField('Kode barang', maxLength: 80),
          EntryField('Nama barang', value: part?['name'] ?? '', maxLength: 120),
          if (!fixed) const EntryField('Satuan', maxLength: 30),
          EntryField('Stok minimum', value: "${part?['minimum'] ?? 0}",
              validate: (v) {
            final x = int.tryParse(v);
            return x == null || x < 0 || x > 999999999
                ? 'Isi bilangan bulat dari 0 hingga 999999999.'
                : null;
          })
        ],
        extra: part == null
            ? null
            : Text(
                "${part['sku']} · ${fixed ? part['unit'] : 'Pilih satuan tetap.'}"),
        save: (v) async {
      await Get.find<ResidentService>().client.post('$path/supply', {
        'action': 'part',
        'version': part?['version'] ?? 0,
        'sku': part?['sku'] ?? v.first,
        'name': v[part == null ? 1 : 0],
        'unit': fixed ? part!['unit'] : v[v.length - 2],
        'minimum': int.parse(v.last)
      });
    }));
  }

  Future<void> vendor([RowData? provider]) async {
    final base = widget.path.substring(0, widget.path.length - '/desk'.length);
    final path = '$base/management/maintenance/providers';
    bool enabled = provider?['active'] ?? true;
    saved(await editEntry(context,
        title: provider == null ? 'Tambah vendor' : 'Ubah vendor',
        fields: [
          EntryField('Nama vendor',
              value: provider?['name'] ?? '', maxLength: 120),
          EntryField('Bidang layanan',
              value: provider?['specialty'] ?? '', maxLength: 100),
          EntryField('Nomor telepon',
              value: provider?['phone'] ?? '', maxLength: 32),
          EntryField('Narahubung',
              value: provider?['contact'] ?? '',
              optional: true,
              maxLength: 140),
          EntryField('Kontrak hingga (YYYY-MM-DD)',
              value: provider?['contract_end'] ?? '', optional: true),
          EntryField('Catatan',
              value: provider?['notes'] ?? '',
              optional: true,
              lines: 2,
              maxLength: 500)
        ],
        extra: StatefulBuilder(
            builder: (ctx, refresh) => SwitchListTile(
                title: const Text('Vendor aktif'),
                value: enabled,
                onChanged: (v) => refresh(() => enabled = v))),
        save: (v) async {
      await Get.find<ResidentService>().client.request(
          provider == null ? 'POST' : 'PUT',
          provider == null ? path : '$path/${segment(provider['id'])}', {
        'kind': 'vendor',
        'revision': provider?['revision'] ?? 0,
        'active': enabled,
        'name': v[0],
        'specialty': v[1],
        'phone': v[2],
        'contact': v[3],
        'contract_end': v[4],
        'notes': v[5]
      });
    }));
  }

  Future<void> move(String action, [RowData? target]) async {
    const labels = {
      'order': 'Buat pesanan',
      'receive': 'Terima barang',
      'cancel': 'Tutup pesanan',
      'bill': 'Catat faktur',
      'use': 'Pakai barang',
      'return': 'Kembalikan barang'
    };
    final path = widget.path;
    final order = action == 'order',
        receive = action == 'receive',
        bill = action == 'bill',
        cancel = action == 'cancel';
    final vendors = rows('vendors').where(active).toList();
    final quotes = rows('quotes').where((q) => q['available'] == true);
    final limits = <String, int>{};
    if (receive) {
      for (final line in _bookRows(target!['lines'])) {
        final int left = line['qty'] - (line['received'] ?? 0);
        if (left > 0) limits[line['sku']] = left;
      }
    } else if (!bill && !cancel) {
      for (final p in rows('parts')) {
        final sku = p['sku'];
        final int count = order
            ? 999999999
            : action == 'use'
                ? p['qty']
                : target?['used']?[sku] ?? 0;
        if (count > 0 && p['version'] > 0) limits[sku] = count;
      }
    }
    final units = {
      for (final p in rows('parts')) p['sku']: "${p['name']} (${p['unit']})"
    };
    final lines = <RowData>[];
    String? proof;
    String? vendorID;
    String quote = '';
    saved(await editEntry(context,
        title: labels[action]!,
        fields: [
          if (!cancel)
            EntryField(
                order
                    ? 'Nomor pesanan'
                    : receive
                        ? 'Nomor surat jalan'
                        : bill
                            ? 'Nomor faktur'
                            : 'Nomor bukti',
                maxLength: 80),
          if (order)
            EntryField('Batas penerimaan (WIB)', value: today, date: true),
          EntryField(cancel ? 'Alasan penutupan' : 'Catatan',
              maxLength: 500, lines: 2),
        ],
        extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (target != null)
            Text(target['title'] ??
                "${target['number']} · ${target['supplier']}"),
          if (cancel)
            const Text(
                'Sisa pesanan dibatalkan. Barang yang sudah diterima tetap ada di stok.'),
          if (bill)
            Text(
                "Nilai faktur sesuai penerimaan · ${_rupiah.format(target!['accepted'])}. Pengeluaran mengikuti batas persetujuan kas."),
          if (order)
            StatefulBuilder(
                builder: (context, refresh) => Column(children: [
                      DropdownButtonFormField<String>(
                          decoration:
                              const InputDecoration(labelText: 'Vendor aktif'),
                          isExpanded: true,
                          initialValue: vendorID,
                          items: [
                            for (final v in vendors)
                              DropdownMenuItem(
                                  value: v['id'] as String,
                                  child: Text(v['name'],
                                      overflow: TextOverflow.ellipsis))
                          ],
                          validator: (v) => v == null ? 'Pilih vendor.' : null,
                          onChanged: (v) => refresh(() {
                                vendorID = v;
                                quote = '';
                              })),
                      DropdownButtonFormField<String>(
                          key: ValueKey(vendorID),
                          initialValue: quote,
                          decoration: const InputDecoration(
                              labelText: 'Penawaran disetujui'),
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                                value: '', child: Text('Tanpa penawaran')),
                            for (final q
                                in quotes.where((v) => v['vendor'] == vendorID))
                              DropdownMenuItem(
                                  value: q['id'] as String,
                                  child: Text(
                                      "${_rupiah.format(q['amount'])} · ${q['title']}",
                                      overflow: TextOverflow.ellipsis))
                          ],
                          onChanged: (v) => quote = v ?? ''),
                    ])),
          if (!bill && !cancel) _SupplyLines(limits, units, lines, order),
          if (receive || bill)
            TransferPicker(
                label: bill ? 'faktur' : 'surat jalan',
                update: (v) => proof = v),
        ]), save: (values) async {
      if ((receive || bill) && proof == null) {
        throw const ApiError('Lampirkan foto bukti.');
      }
      if (!bill && !cancel && lines.isEmpty) {
        throw const ApiError('Tambahkan minimal satu barang.');
      }
      await Get.find<ResidentService>().client.post('$path/supply', {
        'action': action,
        'version': target?['version'] ?? 0,
        if (target != null) 'id': target['id'],
        if (!cancel) 'reference': values.first,
        'note': values.last,
        if (order) ...{'vendor': vendorID, 'quote': quote, 'due': values[1]},
        if (proof != null) 'proof': proof,
        if (lines.isNotEmpty) 'lines': lines
      });
    }));
  }

  Widget button(String text, VoidCallback onTap) =>
      OutlinedButton(onPressed: onTap, child: Text(text));
  Widget legacy(String key, [String? selected]) {
    final form = _bookRows(widget.board['forms'])
        .where((v) => v['key'] == key)
        .firstOrNull;
    if (form == null) return const SizedBox.shrink();
    return button(form['title'], () => widget.submit(form, selected));
  }

  Widget card(String title, List<Widget> children) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                ...children
              ])));

  @override
  Widget build(BuildContext context) {
    final parts = rows('parts'), orders = rows('orders');
    final canOrder =
        rows('vendors').any(active) && parts.any((v) => v['version'] > 0);
    final canIssue = parts.any((v) => v['version'] > 0 && v['qty'] > 0);
    final items = <Widget>[];
    final actions = <Widget>[];
    switch (filter.tab) {
      case 'Stok':
        if (owner) {
          actions.addAll([button('Tambah barang', catalog), legacy('stock')]);
        }
        for (final p in parts.where(matches)) {
          if (filter.alerts && p['low'] != true) continue;
          items.add(card("${p['sku']} · ${p['name']}", [
            Text(
                "Tersedia ${p['qty']} ${p['unit']} · Dipesan ${p['incoming']}"),
            Text(p['version'] == 0
                ? 'Lengkapi satuan dan batas stok.'
                : "Minimum ${p['minimum']}${p['low'] == true ? ' · Perlu diisi' : ''}"),
            if (owner)
              button(p['version'] == 0 ? 'Lengkapi barang' : 'Atur barang',
                  () => catalog(p))
          ]));
        }
      case 'Pesanan':
        if (owner) {
          actions.add(canOrder
              ? button('Buat pesanan', () => move('order'))
              : const Text(
                  'Tambahkan barang dan vendor aktif terlebih dahulu.'));
        }
        for (final p in orders.where(matches)) {
          if (filter.alerts && !lateOrder(p)) continue;
          items.add(card("${p['number']} · ${p['supplier']}", [
            Text(
                "${_purchaseState[p['state']]} · ${lateOrder(p) ? 'Terlambat' : 'Batas'} ${p['due']} WIB"),
            Text(p['note']),
            for (final l in _bookRows(p['lines']))
              Text(
                  "${l['sku']} · ${l['received'] ?? 0}/${l['qty']} diterima × ${_rupiah.format(l['price'])}"),
            Text(
                "Total ${_rupiah.format(p['total'])} · Diterima ${_rupiah.format(p['accepted'])}"),
            if (p['bill'] != '')
              Text(
                  "${p['invoice']} · ${_purchaseState[p['bill']]} ${p['reason']}"),
            if (owner && ongoing(p))
              Wrap(spacing: 8, children: [
                button('Terima barang', () => move('receive', p)),
                button(
                    p['state'] == 'partial' ? 'Tutup sisa' : 'Batalkan pesanan',
                    () => move('cancel', p))
              ]),
            if (owner && payable(p))
              button('Catat faktur', () => move('bill', p))
          ]));
        }
      case 'Vendor':
        if (owner) {
          actions.addAll([button('Tambah vendor', vendor), legacy('quote')]);
        }
        for (final v in rows('vendors').where(matches)) {
          final purchases = orders.where((p) => p['vendor'] == v['id']);
          items.add(card(v['name'], [
            Text("${v['specialty']} · ${v['phone']} ${v['contact'] ?? ''}"),
            Text(
                "${active(v) ? 'Aktif' : v['active'] == true ? 'Kontrak berakhir' : 'Nonaktif'} ${v['contract_end'] ?? ''}"),
            Text(
                "${purchases.length} pesanan · ${purchases.where(ongoing).length} berjalan · ${purchases.where(lateOrder).length} terlambat"),
            if ((v['notes'] ?? '') != '') Text(v['notes']),
            if (owner) button('Ubah vendor', () => vendor(v))
          ]));
        }
        for (final q in rows('quotes').where(matches)) {
          items.add(card("Penawaran · ${q['title']}", [
            Text("${q['name']} · ${_rupiah.format(q['amount'])}"),
            Text(q['note']),
            Text(q['available'] == true
                ? 'Dapat dipilih saat membuat pesanan'
                : q['state'] == ''
                    ? 'Menunggu keputusan'
                    : q['state']),
            if (owner && q['state'] == '') legacy('approve_cost', q['id'])
          ]));
        }
      case 'Tiket':
        if (owner) actions.add(legacy('invoice'));
        for (final t in rows('tickets').where(matches)) {
          final used = (t['used'] as Map?) ?? {};
          items.add(card(t['title'], [
            if (used.isEmpty) const Text('Belum ada pemakaian.'),
            for (final item in used.entries)
              Text("${item.key} · ${item.value} dipakai"),
            if (owner)
              Wrap(spacing: 8, children: [
                if (canIssue) button('Pakai barang', () => move('use', t)),
                if (used.isNotEmpty)
                  button('Kembalikan barang', () => move('return', t))
              ])
          ]));
        }
      case 'Riwayat':
        for (final event in rows('events').where(matches)) {
          items.add(card(event['title'], [
            Text(event['summary']),
            for (final line in _bookRows(event['lines']))
              Text("${line['sku']} · ${line['qty']}"),
            if ((event['state'] ?? '') != '')
              Text(_purchaseState[event['state']] ?? event['state']),
            Text("${event['actor']} · ${_stamp(event['at'])}"),
            if (event['image'] == true)
              button('Lihat bukti', () => widget.photo(event['id']))
          ]));
        }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          "${parts.where((p) => p['low'] == true).length} stok rendah · ${orders.where(lateOrder).length} pesanan terlambat · ${orders.where(payable).length} perlu faktur"),
      Wrap(spacing: 6, children: [
        for (final tab in ['Stok', 'Pesanan', 'Vendor', 'Tiket', 'Riwayat'])
          ChoiceChip(
              label: Text(tab),
              selected: filter.tab == tab,
              onSelected: (_) => setState(() {
                    filter.tab = tab;
                    filter.alerts = false;
                    filter.search = '';
                  }))
      ]),
      TextFormField(
          key: ValueKey(filter.tab),
          initialValue: filter.search,
          decoration: InputDecoration(
              labelText: 'Cari di ${filter.tab}',
              prefixIcon: const Icon(Icons.search)),
          onChanged: (v) => setState(() => filter.search = v)),
      if (['Stok', 'Pesanan'].contains(filter.tab))
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(filter.tab == 'Stok'
                ? 'Hanya stok rendah'
                : 'Hanya yang terlambat'),
            value: filter.alerts,
            onChanged: (v) => setState(() => filter.alerts = v == true)),
      if (actions.isNotEmpty) Wrap(spacing: 6, children: actions),
      if (items.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text('Belum ada data yang sesuai.')),
      ...items
    ]);
  }
}

class _SupplyLines extends StatefulWidget {
  const _SupplyLines(this.limits, this.units, this.lines, this.order);
  final Map<String, int> limits;
  final Map<dynamic, String> units;
  final List<RowData> lines;
  final bool order;
  @override
  State<_SupplyLines> createState() => _SupplyLinesState();
}

class _SupplyLinesState extends State<_SupplyLines> {
  @override
  Widget build(BuildContext context) {
    final lines = widget.lines;
    final available =
        widget.limits.keys.where((sku) => !lines.any((l) => l['sku'] == sku));
    final total = lines.fold<int>(
        0, (n, l) => n + (l['price'] ?? 0) * (l['qty'] ?? 0) as int);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final l in lines)
        Card(
            key: ValueKey(l['sku']),
            child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text("${l['sku']} · ${widget.units[l['sku']]}")),
                    IconButton(
                        onPressed: () => setState(() => lines.remove(l)),
                        tooltip: 'Hapus baris',
                        icon: const Icon(Icons.close))
                  ]),
                  for (final key in ['qty', if (widget.order) 'price'])
                    TextFormField(
                        decoration: InputDecoration(
                            labelText: key == 'qty'
                                ? widget.order
                                    ? 'Jumlah'
                                    : "Jumlah (maks. ${widget.limits[l['sku']]})"
                                : 'Harga satuan (Rp)'),
                        keyboardType: TextInputType.number,
                        initialValue: "${l[key] ?? ''}",
                        onChanged: (raw) =>
                            setState(() => l[key] = int.tryParse(raw) ?? 0),
                        validator: (raw) {
                          final number = int.tryParse(raw ?? '');
                          return number == null ||
                                  number < 1 ||
                                  number >
                                      (key == 'qty'
                                          ? widget.limits[l['sku']]!
                                          : 999999999999)
                              ? 'Periksa jumlah atau harga.'
                              : null;
                        })
                ]))),
      if (lines.length < 20 && available.isNotEmpty)
        DropdownButton<String>(
            isExpanded: true,
            hint: const Text('Tambah baris barang'),
            items: [
              for (final sku in available)
                DropdownMenuItem(
                    value: sku,
                    child: Text("$sku · ${widget.units[sku]}",
                        overflow: TextOverflow.ellipsis))
            ],
            onChanged: (sku) {
              if (sku != null) {
                setState(() => lines.add({'sku': sku, 'qty': 1}));
              }
            }),
      if (widget.order) Text("Total ${_rupiah.format(total)}"),
      if (!widget.order)
        const Text('Mutasi stok tidak menambah pengeluaran kas.'),
    ]);
  }
}
