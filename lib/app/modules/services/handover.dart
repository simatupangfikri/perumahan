part of 'community_view.dart';

void openHandovers(BuildContext context, Estate estate) {
  if (estate.role != 'owner') {
    return;
  }
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _HandoverDirectory(estate)));
}

const _transferActions = {
  'deactivate': 'Nonaktifkan akses',
  'move': 'Pindah rumah',
  'unlink': 'Lepas rumah'
};
String _unitName(RowData h) => 'Blok ${h["block"]} No. ${h["house_number"]}';
List<RowData> _transferRows(dynamic v) => (v as List? ?? []).cast<RowData>();

class _HandoverDirectory extends StatefulWidget {
  const _HandoverDirectory(this.estate);
  final Estate estate;
  @override
  State<_HandoverDirectory> createState() => _HandoverDirectoryState();
}

class _HandoverDirectoryState extends State<_HandoverDirectory> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  String get base => estatePath(widget.estate.id);
  String get path => '$base/management/members';
  String term = '';
  int offset = 0;
  bool inactive = false;
  Future<RowData> load() => service.client.get(
      '$path?role=resident&status=${inactive ? "inactive" : "active"}&offset=$offset&q=${Uri.encodeQueryComponent(term)}');
  late Future<RowData> data = load();
  void refresh([int? start]) => setState(() {
        offset = start ?? offset;
        data = load();
      });
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((v) {
      if (mounted &&
          ['dues', 'access', 'houses', 'members', 'desk', 'finance']
              .any((key) => v.affects(key, widget.estate.id))) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> start(String member, String action, [String? from]) async {
    final params = {'action': action, if (from != null) 'from': from};
    if (action == 'move') {
      final house = await Navigator.of(context).push<String>(
          MaterialPageRoute(builder: (_) => _MoveDestination(base, member)));
      if (house == null || !mounted || !context.isCurrentRoute) {
        return;
      }
      params['to'] = house;
    }
    final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => _HandoverReview(member, params)));
    if (mounted && ok == true) {
      refresh(0);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Serah terima tersimpan.')));
    }
  }

  Widget resident(RowData row) {
    final member = '$path/${segment(row["id"])}';
    final homes = _transferRows(row['houses']);
    return Card(
        child: ExpansionTile(
            key: ValueKey(row['id']),
            title: Text(row['profiles']['full_name']),
            subtitle: Text(
                '${row["email"]}\n${row["pending"]} belum lunas · ${_rupiah.format(row["outstanding"])}'),
            childrenPadding: const EdgeInsets.all(12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Text('Saldo saat ini · ${_rupiah.format(row["balance"] ?? 0)}'),
          if ((row['balance'] ?? 0) > 0 || row['pending'] > 0)
            Wrap(children: [
              TextButton(
                  onPressed: () => openDesk(context, widget.estate, 'balance'),
                  child: const Text('Kelola saldo dan cicilan')),
              if (row['pending'] > 0)
                TextButton(
                    onPressed: () => openPaymentList(context, widget.estate),
                    child: const Text('Periksa pembayaran'))
            ]),
          for (final h in homes) ...[
            Text(_unitName(h), style: Theme.of(context).textTheme.titleMedium),
            Text(
                'Pembayar · ${h["payer_name"] == "" ? "Belum ada" : h["payer_name"]}'),
            if (!inactive)
              Wrap(children: [
                TextButton(
                    onPressed: () => start(member, 'move', h['id']),
                    child: const Text('Pindah rumah')),
                if (homes.length > 1)
                  TextButton(
                      onPressed: () => start(member, 'unlink', h['id']),
                      child: const Text('Lepas rumah'))
              ])
          ],
          TextButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => _HandoverArchive(member))),
              child: const Text('Riwayat serah terima')),
          if (!inactive)
            OutlinedButton(
                onPressed: () => start(member, 'deactivate'),
                child: const Text('Nonaktifkan akses'))
        ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Serah terima penghuni'), actions: [
        IconButton(onPressed: () => refresh(), icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: Column(children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                    labelText: 'Cari nama, email atau rumah',
                    prefixIcon: Icon(Icons.search)),
                onSubmitted: (v) {
                  term = v.trim();
                  refresh(0);
                })),
        SwitchListTile(
            value: inactive,
            title: const Text('Penghuni nonaktif'),
            onChanged: (v) {
              inactive = v;
              refresh(0);
            }),
        Expanded(
            child: FutureBuilder<RowData>(
                future: data,
                builder: (context, s) {
                  if (s.hasError) {
                    return Text(appError(s.error!));
                  }
                  if (s.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final rows = _transferRows(s.data!['rows']);
                  return ListView(
                      padding: const EdgeInsets.all(12),
                      key: ValueKey((term, inactive, offset)),
                      children: [
                        if (rows.isEmpty)
                          const Text('Tidak ada penghuni yang cocok.'),
                        for (final row in rows) resident(row),
                        Wrap(children: [
                          if (offset > 0)
                            TextButton(
                                onPressed: () => refresh(offset - 25),
                                child: const Text('Sebelumnya')),
                          if (offset + rows.length < s.data!['total'])
                            TextButton(
                                onPressed: () => refresh(offset + 25),
                                child: const Text('Berikutnya'))
                        ])
                      ]);
                }))
      ])));
}

class _MoveDestination extends StatefulWidget {
  const _MoveDestination(this.base, this.member);
  final String base, member;
  @override
  State<_MoveDestination> createState() => _MoveDestinationState();
}

class _MoveDestinationState extends State<_MoveDestination> {
  final client = Get.find<ResidentService>().client;
  String term = '';
  int offset = 0;
  late Future<List<RowData>> data = load();
  Future<List<RowData>> load() async {
    final linked = _transferRows((await client.get(widget.member))['houses'])
        .map((h) => h['id'])
        .toSet();
    final houses = await client.rows(
        '${widget.base}/houses?offset=$offset&q=${Uri.encodeQueryComponent(term)}');
    return [
      for (final h in houses) {...h, 'linked': linked.contains(h['id'])}
    ];
  }

  void page(int value) => setState(() {
        offset = value;
        data = load();
      });
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Rumah tujuan')),
      body: SafeArea(
          child: Column(children: [
        Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
                decoration: const InputDecoration(
                    labelText: 'Cari blok atau nomor rumah'),
                textInputAction: TextInputAction.search,
                onSubmitted: (v) {
                  term = v.trim();
                  page(0);
                })),
        Expanded(
            child: FutureBuilder<List<RowData>>(
                future: data,
                builder: (context, s) {
                  if (s.hasError) {
                    return Text(appError(s.error!));
                  }
                  if (s.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final list = s.data!;
                  return ListView(key: ValueKey((offset, term)), children: [
                    if (list.isEmpty)
                      const ListTile(title: Text('Rumah tidak ditemukan.')),
                    for (final h in list)
                      ListTile(
                          title: Text(_unitName(h)),
                          subtitle: Text(h['linked']
                              ? 'Sudah terhubung'
                              : '${h["residents"]} penghuni aktif'),
                          enabled: !h['linked'],
                          onTap: () => context.popIfCurrent(h['id'])),
                    Wrap(children: [
                      if (offset > 0)
                        TextButton(
                            onPressed: () => page(offset - 100),
                            child: const Text('Sebelumnya')),
                      if (list.length == 100)
                        TextButton(
                            onPressed: () => page(offset + 100),
                            child: const Text('Berikutnya'))
                    ])
                  ]);
                }))
      ])));
}

class _HandoverReview extends StatefulWidget {
  const _HandoverReview(this.member, this.params);
  final String member;
  final Map<String, String> params;
  @override
  State<_HandoverReview> createState() => _HandoverReviewState();
}

class _HandoverReviewState extends State<_HandoverReview> {
  Future<RowData> load() => Get.find<ResidentService>().client.get(
      '${widget.member}/handover?${Uri(queryParameters: widget.params).query}');
  late Future<RowData> data = load();
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(_transferActions[widget.params['action']]!)),
      body: SafeArea(
          child: FutureBuilder<RowData>(
              future: data,
              builder: (context, s) {
                if (s.hasError) {
                  return TextButton(
                      onPressed: () => setState(() {
                            data = load();
                          }),
                      child: Text('${appError(s.error!)} · Coba lagi'));
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _HandoverPlan(s.data!, review: widget);
              })));
}

class _HandoverPlan extends StatefulWidget {
  const _HandoverPlan(this.plan, {this.review});
  final RowData plan;
  final _HandoverReview? review;
  @override
  State<_HandoverPlan> createState() => _HandoverPlanState();
}

class _HandoverPlanState extends State<_HandoverPlan> {
  final picked = <String>{};
  final replacements = <String, String>{};
  final reason = TextEditingController();
  final follow = TextEditingController();
  bool confirmed = false, busy = false;
  String? error;
  @override
  void dispose() {
    reason.dispose();
    follow.dispose();
    super.dispose();
  }

  void edit(VoidCallback apply) => setState(() {
        apply();
        confirmed = false;
        error = null;
      });
  Future<void> save(bool needsFollow) async {
    if (busy) {
      return;
    }
    final review = widget.review!;
    final p = widget.plan;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Get.find<ResidentService>().client.request('PUT', review.member, {
        ...review.params,
        'revision': p['revision'],
        'handover_version': p['version'],
        'reason': reason.text.trim(),
        'follow_up': needsFollow ? follow.text.trim() : '',
        'redeem_ids': picked.toList(),
        'replacements': replacements
      });
      if (mounted) {
        context.popIfCurrent(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = appError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final archive = widget.review == null;
    final deactivate = p['action'] == 'deactivate';
    final dues = _transferRows(p['dues']);
    final homes = _transferRows(p['homes']);
    final spent = archive
        ? p['spent'] as int
        : dues
            .where((d) => picked.contains(d['id']))
            .fold<int>(0, (v, d) => v + (d['amount'] as int));
    final credit = p['balance'] - spent;
    final reserved = p['reserved'] as int? ?? 0;
    final remaining = p['remaining'] - (archive ? 0 : spent);
    final needsFollow = credit != 0 || remaining != 0;
    final valid = confirmed &&
        reason.text.trim().isNotEmpty &&
        (!needsFollow || follow.text.trim().isNotEmpty) &&
        homes.every((h) =>
            _transferRows(h['choices']).isEmpty ||
            replacements.containsKey(h['id']));
    Widget heading(String s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(s, style: Theme.of(context).textTheme.titleMedium));
    Widget money(String s, int amount) =>
        Text('$s · ${_rupiah.format(amount)}');
    final content =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading(p['resident']),
      Text(archive
          ? 'Kondisi saat serah terima'
          : 'Tagihan lama dari semua rumah tetap pada akun ini.'),
      for (final h in homes)
        Card(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading(
                          '${h["destination"] ? "Rumah tujuan" : "Rumah asal"} · ${h["label"]}'),
                      if (h['term'] != null) Text('Masa huni · ${h["term"]}'),
                      Text(
                          'Pembayar sebelumnya · ${h["before"] == "" ? "Belum ada" : h["before"]}'),
                      if (!archive && _transferRows(h['choices']).isNotEmpty)
                        DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                                labelText: 'Pembayar pengganti'),
                            isExpanded: true,
                            items: [
                              for (final v in _transferRows(h['choices']))
                                DropdownMenuItem(
                                    value: v['id'] as String,
                                    child: Text(
                                        _payerLabel(
                                            v, _transferRows(h['choices'])),
                                        overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                edit(() {
                                  replacements[h['id']] = v;
                                });
                              }
                            })
                      else if (h['after'] == '')
                        Text(
                            'Tanpa pembayar aktif. Iuran rumah berikutnya akan dilewati.',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))
                      else
                        Text('Pembayar berikutnya · ${h["after"]}')
                    ]))),
      if (deactivate) ...[
        heading('Dampak penonaktifan'),
        const Text(
            'Akses perumahan berhenti. Alamat dan riwayat tetap tersimpan. Penghuni tidak bisa mengonfirmasi iuran selama nonaktif.'),
        for (final effect in _transferRows(p['effects']))
          Text('${effect["label"]} · ${effect["count"]}')
      ],
      heading('Kewajiban penghuni'),
      money('Saldo warga', p['balance']),
      if (reserved > 0) money('Dicadangkan untuk pengembalian', reserved),
      money('Tunggakan', p['overdue']),
      money('Menunggu verifikasi', p['pending']),
      money('Belum lewat jatuh tempo', p['upcoming']),
      if (dues.isEmpty)
        const Text('Tidak ada tagihan terbuka.')
      else if (!archive)
        const Text(
            'Centang untuk melunasi tagihan dari saldo. Tagihan yang menunggu verifikasi tidak dapat dipilih.'),
      for (final d in dues)
        if (archive)
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: money(d['title'], d['amount']),
              subtitle: Text(_dueLine(d)))
        else
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: money(d['title'], d['amount']),
              subtitle: Text(_dueLine(d)),
              value: picked.contains(d['id']),
              onChanged: d['status'] == 'pending' ||
                      (!picked.contains(d['id']) &&
                          (d['amount'] > credit - reserved ||
                              picked.length >= 100))
                  ? null
                  : (v) => edit(() {
                        if (v == true) {
                          picked.add(d['id']);
                        } else {
                          picked.remove(d['id']);
                        }
                      })),
      const Divider(),
      money('Saldo digunakan', spent),
      money('Sisa saldo', credit),
      money('Sisa tagihan', remaining),
      if (archive) ...[
        if (p['follow_up'] != null) Text('Tindak lanjut · ${p["follow_up"]}')
      ] else ...[
        TextField(
            controller: reason,
            decoration: InputDecoration(
                labelText:
                    deactivate ? 'Alasan penonaktifan' : 'Alasan serah terima'),
            maxLength: 240,
            onChanged: (_) => edit(() {})),
        if (needsFollow)
          TextField(
              controller: follow,
              decoration:
                  const InputDecoration(labelText: 'Rencana tindak lanjut'),
              maxLines: 2,
              maxLength: 500,
              onChanged: (_) => edit(() {})),
        CheckboxListTile(
            value: confirmed,
            onChanged: (v) => setState(() {
                  confirmed = v == true;
                }),
            title: Text(
                'Saya menyetujui pembayar dan dampak perubahan${spent == 0 ? "" : " serta pemakaian saldo ${_rupiah.format(spent)}"}.'),
            contentPadding: EdgeInsets.zero),
        if (error != null)
          Text(error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        FilledButton(
            onPressed: valid && !busy ? () => save(needsFollow) : null,
            child: Text(busy ? 'Menyimpan…' : 'Konfirmasi serah terima'))
      ]
    ]);
    if (archive) {
      return content;
    }
    return PopScope(
        canPop: !busy,
        child: AbsorbPointer(
            absorbing: busy,
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(16), child: content)));
  }

  String _payerLabel(RowData v, List<RowData> choices) {
    final id = v['id'] as String;
    if (!choices.any((o) => o['name'] == v['name'] && o['id'] != id)) {
      return v['name'];
    }
    return '${v["name"]} · ${id.length > 6 ? id.substring(id.length - 6) : id}';
  }

  String _dueLine(RowData d) => [
        if (d['unit'] != '') d['unit'],
        d['day'],
        if (d['redeemed'] == true)
          'Lunas dari saldo'
        else
          switch (d['status']) {
            'pending' => 'Menunggu verifikasi',
            'overdue' => 'Menunggak',
            _ => 'Belum lewat jatuh tempo'
          }
      ].join(' · ');
}

class _HandoverArchive extends StatefulWidget {
  const _HandoverArchive(this.member);
  final String member;
  @override
  State<_HandoverArchive> createState() => _HandoverArchiveState();
}

class _HandoverArchiveState extends State<_HandoverArchive> {
  final pages = [0];
  Future<RowData> load() => Get.find<ResidentService>().client.get(
      '${widget.member}/handovers${pages.last == 0 ? "" : "?before=${pages.last}"}');
  late Future<RowData> data = load();
  void page(int? next) => setState(() {
        if (next == null) {
          pages.removeLast();
        } else {
          pages.add(next);
        }
        data = load();
      });
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Riwayat serah terima'), actions: [
        IconButton(
            onPressed: () => setState(() {
                  data = load();
                }),
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: FutureBuilder<RowData>(
              future: data,
              builder: (context, s) {
                if (s.hasError) {
                  return Text(appError(s.error!));
                }
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = _transferRows(s.data!['rows']);
                final next = s.data!['next'] as int;
                return ListView(key: ValueKey(pages.last), children: [
                  if (rows.isEmpty)
                    const ListTile(
                        title: Text('Belum ada riwayat serah terima.')),
                  for (final r in rows)
                    ExpansionTile(
                        key: ValueKey(r['id']),
                        title: Text(_transferActions[r['action']]!),
                        subtitle: Text(
                            '${r["actor"]} · ${DateFormat("dd/MM/yyyy HH:mm").format(DateTime.parse(r["happened"]).toUtc().add(const Duration(hours: 7)))} WIB'),
                        childrenPadding: const EdgeInsets.all(16),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r['reason'] == ''
                              ? 'Tanpa catatan'
                              : r['reason']),
                          if (r['snapshot'] != null)
                            _HandoverPlan(r['snapshot'])
                          else
                            Text(
                                '${r["from"]} ${r["to"]} · Arsip lama tanpa rincian kewajiban.')
                        ]),
                  Wrap(children: [
                    if (pages.length > 1)
                      TextButton(
                          onPressed: () => page(null),
                          child: const Text('Lebih baru')),
                    if (next > 0)
                      TextButton(
                          onPressed: () => page(next),
                          child: const Text('Lebih lama'))
                  ])
                ]);
              })));
}
