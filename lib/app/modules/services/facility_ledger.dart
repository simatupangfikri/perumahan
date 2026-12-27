part of 'community_view.dart';

String _facilityWhen(dynamic at) {
  final stamp = at is int
      ? DateTime.fromMillisecondsSinceEpoch(at * 1000, isUtc: true)
      : DateTime.parse(at as String).toUtc();
  return '${DateFormat("dd/MM/yyyy HH:mm:ss").format(stamp.add(const Duration(hours: 7)))} WIB';
}

class _FacilityLedger extends StatefulWidget {
  const _FacilityLedger(this.data, this.submit, this.image, this.reload);
  final RowData data;
  final Future<void> Function(RowData, String) submit;
  final Future<void> Function(String) image;
  final VoidCallback reload;
  @override
  State<_FacilityLedger> createState() => _FacilityLedgerState();
}

class _FacilityLedgerState extends State<_FacilityLedger> {
  String term = '', filter = 'all';
  int limit = 10;
  Timer? expiry;
  List<RowData> get turns => _bookRows(widget.data['turns']);
  @override
  void initState() {
    super.initState();
    final now = widget.data['server_time'];
    final deadlines = turns
        .map((v) => v['until'] as int)
        .where((v) => v > 0)
        .toList()
      ..sort();
    if (now is int && deadlines.isNotEmpty) {
      expiry = Timer(
          Duration(seconds: (deadlines.first - now).clamp(1, 1800).toInt() + 1),
          widget.reload);
    }
  }

  @override
  void dispose() {
    expiry?.cancel();
    super.dispose();
  }

  Widget action(String key, String title, String id) {
    for (final f in _bookRows(widget.data['forms'])) {
      if (f['key'] == key &&
          _bookRows(f['fields']).any((v) =>
              v['key'] == 'ref' &&
              _bookRows(v['options']).any((o) => o['key'] == id))) {
        return OutlinedButton(
            onPressed: () => widget.submit(f, id), child: Text(title));
      }
    }
    return const SizedBox.shrink();
  }

  Widget turnCard(RowData turn) {
    final offered = turn['until'] > 0;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${turn["facility"]} · ${turn["name"]}',
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(_facilityWhen(turn['starts_at'])),
                  Text(
                      offered
                          ? 'Konfirmasi sebelum ${_facilityWhen(turn["until"])}'
                          : 'Urutan ${turn["position"]}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  if (turn['mine'] == true)
                    Wrap(spacing: 6, children: [
                      if (offered)
                        action('confirm_wait', 'Ambil giliran', turn['id']),
                      action('leave_wait', 'Keluar antrean', turn['id'])
                    ])
                ])));
  }

  Widget event(RowData e) {
    final kind = e['kind'] == 'deposit'
        ? 'Penerimaan'
        : e['kind'] == 'deduct_deposit'
            ? 'Potongan'
            : 'Pengembalian';
    final state = switch (e['state']) {
      'pending' => 'Menunggu persetujuan',
      'rejected' => 'Ditolak, saldo tersedia kembali',
      _ => e['cash'] == true
          ? 'Tercatat di kas'
          : e['kind'] == 'deduct_deposit'
              ? 'Dipotong dari dana yang sudah diterima'
              : 'Catatan lama'
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(),
      Text('$kind · ${_rupiah.format(e["amount"])}',
          style: const TextStyle(fontWeight: FontWeight.bold)),
      Text('${e["actor"]} · ${_facilityWhen(e["at"])}'),
      Text(e['reference']),
      if ((e['note'] ?? '') != '') Text(e['note']),
      Text(state),
      if (e['image'] == true)
        TextButton(
            onPressed: () => widget.image(e['id']),
            child: const Text('Lihat bukti')),
    ]);
  }

  Widget depositCard(RowData d) {
    final history = _bookRows(d['history']);
    final state = d['held'] > 0
        ? 'Menunggu persetujuan'
        : d['balance'] > 0
            ? 'Ada saldo'
            : 'Selesai';
    return Card(
        child: ExpansionTile(
            key: PageStorageKey('deposit-${d["id"]}'),
            title: Text('${d["facility"]} · ${d["name"]}'),
            subtitle: Text(
                '${_facilityWhen(d["starts_at"])}\n$state · ${_rupiah.format(d["balance"])}'),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          if (d['status'] == 'cancelled') const Text('Reservasi dibatalkan'),
          for (final pair in const {
            'received': 'Diterima',
            'returned': 'Dikembalikan',
            'deducted': 'Dipotong',
            'balance': 'Saldo',
            'held': 'Dicadangkan',
            'available': 'Tersedia'
          }.entries)
            Text('${pair.value} · ${_rupiah.format(d[pair.key])}'),
          if (d['legacy'] == true)
            const Text('Penerimaan lama. Kas tidak dicatat ulang.'),
          if (d['available'] > 0)
            Wrap(spacing: 6, children: [
              action('refund_deposit', 'Kembalikan saldo', d['id']),
              action('deduct_deposit', 'Potong saldo', d['id'])
            ]),
          Text('Riwayat dan bukti (${history.length})',
              style: Theme.of(context).textTheme.titleMedium),
          for (final e in history) event(e)
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final rows = _bookRows(widget.data['deposits']);
    final visible = rows.where((d) {
      final matches = switch (filter) {
        'open' => d['balance'] > 0,
        'held' => d['held'] > 0,
        'closed' => d['balance'] == 0,
        _ => true
      };
      return matches &&
          [
            d['facility'],
            d['name'],
            d['reservation'],
            ..._bookRows(d['history']).map((e) => e['reference'])
          ].join(' ').toLowerCase().contains(term.trim().toLowerCase());
    }).toList();
    int sum(String key) => rows.fold<int>(0, (s, v) => s + (v[key] as int));
    final heading = Theme.of(context).textTheme.titleMedium;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(),
      Text('Daftar tunggu', style: heading),
      const Text(
          'Konfirmasi sesuai urutan pendaftaran dalam 30 menit atau sebelum jadwal dimulai, mana yang lebih dulu.'),
      if (turns.isEmpty) const Text('Belum ada antrean.'),
      for (final t in turns) turnCard(t),
      const Divider(),
      Text('Deposit per reservasi', style: heading),
      if (rows.isEmpty)
        const Text('Belum ada deposit yang diterima.')
      else ...[
        Text('Saldo deposit · ${_rupiah.format(sum("balance"))}'),
        Text('Dicadangkan · ${_rupiah.format(sum("held"))}'),
        TextField(
            decoration: const InputDecoration(
                labelText: 'Cari deposit', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() {
                  term = v;
                  limit = 10;
                })),
        DropdownButton<String>(
            isExpanded: true,
            value: filter,
            items: [
              for (final opt in const {
                'all': 'Semua deposit',
                'open': 'Ada saldo',
                'held': 'Menunggu persetujuan',
                'closed': 'Selesai'
              }.entries)
                DropdownMenuItem(value: opt.key, child: Text(opt.value))
            ],
            onChanged: (v) => setState(() {
                  filter = v ?? 'all';
                  limit = 10;
                })),
        if (visible.isEmpty) const Text('Tidak ada deposit yang sesuai.'),
        for (final d in visible.take(limit)) depositCard(d),
        if (visible.length > limit)
          TextButton(
              onPressed: () => setState(() {
                    limit += 10;
                  }),
              child: const Text('Tampilkan lagi'))
      ],
      const Divider(),
      Text('Riwayat layanan', style: heading),
    ]);
  }
}
