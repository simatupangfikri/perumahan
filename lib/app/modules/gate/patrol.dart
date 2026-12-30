part of 'gate_view.dart';

const _runStates = {
  'scheduled': 'Terjadwal',
  'active': 'Bertugas',
  'waiting': 'Belum absen',
  'ended': 'Berakhir',
  'complete': 'Lengkap',
  'cancelled': 'Dibatalkan'
};

class _PatrolPage extends StatefulWidget {
  const _PatrolPage(this.estate);
  final Estate estate;
  @override
  State<_PatrolPage> createState() => _PatrolPageState();
}

class _PatrolPageState extends State<_PatrolPage> {
  late final service = Get.find<ResidentService>();
  late final api = GateService(service, widget.estate.id);
  late final StreamSubscription<Changes> sub;
  late final Timer clock;
  late Future<RowData> board = api.patrols();
  String filter = 'Semua', term = '';
  void reload() {
    if (!mounted) return;
    final updated = api.patrols();
    setState(() {
      board = updated;
    });
  }

  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (e.affects('shifts', widget.estate.id) || e.affects('access')) {
        reload();
      }
    });
    clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) reload();
    });
  }

  @override
  void dispose() {
    sub.cancel();
    clock.cancel();
    super.dispose();
  }

  Future<void> submit(Future<bool> form) async {
    if (await form && mounted) {
      reload();
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan patroli disimpan.')));
    }
  }

  Future<void> evidence(RowData v, {bool qr = false}) async {
    try {
      final content = qr
          ? patrolMatrix((await api.pointCode(v['id']))['code'])
          : InteractiveViewer(
              child: Image.memory(await api.patrolPhoto(v['id'])));
      if (!mounted || !context.isCurrentRoute) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(v['name']),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    content,
                    if (qr)
                      Text(
                          "QR versi ${v['version']} · Cetak di web untuk dipasang di lokasi.")
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => ctx.popIfCurrent(),
                        child: const Text('Tutup'))
                  ]));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
  }

  Widget button(String label, VoidCallback act) =>
      OutlinedButton(onPressed: act, child: Text(label));
  Widget action(String label, String key, RowData v) =>
      button(label, () => submit(_patrolAction(context, api, key, v)));
  void shifts() => openGate(context, widget.estate, 'shifts');
  Widget routeCard(RowData r) => Card(
          child: ExpansionTile(
              title: Text(r['name']),
              subtitle: Text(r['retired']
                  ? 'Diarsipkan'
                  : "${r['points'].length} titik · ${r['points'].last['minutes']} menit"),
              childrenPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            for (final p in _rowsOf(r['points'])) ...[
              Text("${p['name']} · menit ${p['minutes']}"),
              Wrap(spacing: 6, children: [
                button('QR titik', () => evidence(p, qr: true)),
                action('Ganti QR', 'rotate', p)
              ])
            ],
            if (!r['retired']) action('Arsipkan rute', 'archive', r)
          ]));
  Widget checkCard(RowData c, RowData r, int now) {
    final int at = c['scanned'], due = c['due'];
    final state = at > 0
        ? (c['condition'] == 'incident' ? 'Temuan' : 'Aman') +
            (at > due ? ' · terlambat' : '')
        : r['status'] == 'cancelled'
            ? 'Dibatalkan'
            : due < now || r['status'] == 'ended'
                ? 'Terlewat'
                : c['can_scan']
                    ? 'Siap dipindai'
                    : 'Menunggu';
    return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: c['attention']
                ? Theme.of(context).colorScheme.errorContainer
                : Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text("${c['name']} · $state",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text("Batas ${_patrolTime(due)}"),
          if (at > 0) Text("Pindai ${_patrolTime(at)}\n${c['note']}"),
          if (c['reminded'] > 0)
            Text("Pengingat ${_patrolTime(c['reminded'])}"),
          if (c['missed'] > 0)
            Text("Terlambat dilaporkan ${_patrolTime(c['missed'])}"),
          if (c['escalated'] > 0)
            Text("Eskalasi ${_patrolTime(c['escalated'])}"),
          if (c['reviewed'] > 0)
            Text(
                "Ditinjau ${c['reviewer']} · ${_patrolTime(c['reviewed'])}\n${c['review']}"),
          if (c['can_scan']) action('Periksa titik', 'scan', c),
          if (at > 0) button('Lihat bukti', () => evidence(c)),
          if (c['condition'] == 'incident' && canReviewVideo(widget.estate))
            VideoButton(estate: widget.estate, source: "patrol:${c['id']}"),
          if (c['condition'] == 'incident' && canReviewVideo(widget.estate))
            CaseButton(estate: widget.estate, source: "patrol:${c['id']}"),
          if (c['can_review']) action('Tindak lanjuti', 'review', c)
        ]));
  }

  Widget runCard(RowData r, int now) {
    final records = _rowsOf(r['checks']);
    final count = records.where((c) => c['scanned'] > 0).length;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text("${r['name']} · ${r['guard']}",
                      style: Theme.of(context).textTheme.titleMedium),
                  Text("${r['post']} · ${_runStates[r['status']]}"),
                  Text(
                      "${_patrolTime(r['start'])} – ${_patrolTime(r['deadline'])}"),
                  if (r['checked_in'] != '')
                    Text("Masuk ${_time(r['checked_in'])}"),
                  if (r['checked_out'] != '')
                    Text("Keluar ${_time(r['checked_out'])}"),
                  if (r['reason'] != '') Text(r['reason']),
                  if (r['mine'] && r['status'] == 'waiting')
                    button('Absen masuk di jadwal piket', shifts),
                  Text("$count dari ${records.length} titik"),
                  LinearProgressIndicator(value: count / records.length),
                  for (final c in records) checkCard(c, r, now),
                  if (r['can_cancel']) action('Batalkan putaran', 'cancel', r)
                ])));
  }

  Widget body(RowData data) {
    final bool manager = data['manager'];
    final runs = _rowsOf(data['runs']), routes = _rowsOf(data['routes']);
    final active = routes.where((r) => !r['retired']).toList();
    final available = _rowsOf(data['shifts'])
        .where((s) =>
            ['scheduled', 'ready', 'working'].contains(s['status']) &&
            DateTime.parse(s['ends_at']).millisecondsSinceEpoch >
                data['now'] * 1000)
        .toList();
    final pending = available.where((s) =>
        !runs.any((r) => r['shift'] == s['id'] && r['status'] != 'cancelled'));
    bool flagged(RowData r) => _rowsOf(r['checks']).any((c) => c['attention']);
    bool live(RowData r) => ['active', 'waiting'].contains(r['status']);
    final shown = runs
        .where((r) =>
            (filter == 'Semua' ||
                (filter == 'Perlu ditinjau'
                    ? flagged(r)
                    : filter == 'Berjalan'
                        ? live(r)
                        : filter == _runStates[r['status']])) &&
            [
              r['name'],
              r['guard'],
              r['post'],
              ..._rowsOf(r['checks']).map((c) => c['name'])
            ].join(' ').toLowerCase().contains(term.toLowerCase().trim()))
        .toList();
    return ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: shown.length + 1,
        itemBuilder: (ctx, i) {
          if (i > 0) return runCard(shown[i - 1], data['now']);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.estate.name,
                    style: Theme.of(context).textTheme.titleLarge),
                Text(
                    "${runs.where(live).length} berjalan · ${runs.where(flagged).length} perlu ditinjau"),
                Text("Diperbarui ${_patrolTime(data['now'])}"),
                if (manager) ...[
                  Wrap(spacing: 8, children: [
                    button('Buat rute', () => submit(_newRoute(context, api))),
                    if (active.isNotEmpty && available.isNotEmpty)
                      button(
                          'Jadwalkan patroli',
                          () => submit(
                              _assignRoute(context, api, active, available))),
                    button('Jadwal piket', shifts)
                  ]),
                  if (pending.isNotEmpty)
                    ExpansionTile(
                        title: Text("${pending.length} piket tanpa rute"),
                        children: [
                          for (final s in pending)
                            ListTile(
                                title: Text("${s['guard']} · ${s['post']}"),
                                subtitle: Text(_time(s['starts_at'])))
                        ]),
                  if (routes.isEmpty)
                    const Text('Buat rute dan pasang QR di setiap titik.'),
                  for (final r in routes) routeCard(r)
                ] else
                  const Text(
                      'Mulai piket sebelum memindai. Gunakan SOS untuk keadaan darurat.'),
                TextField(
                    decoration: const InputDecoration(
                        labelText: 'Petugas, rute, pos atau titik',
                        prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => setState(() => term = v)),
                Wrap(spacing: 6, children: [
                  for (final name in [
                    'Semua',
                    'Berjalan',
                    'Perlu ditinjau',
                    'Terjadwal',
                    'Lengkap',
                    'Berakhir',
                    'Dibatalkan'
                  ])
                    ChoiceChip(
                        label: Text(name),
                        selected: filter == name,
                        onSelected: (_) => setState(() => filter = name))
                ]),
                if (shown.isEmpty) const Text('Belum ada putaran yang sesuai.')
              ]);
        });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Patroli'), actions: [
        IconButton(
            icon: const Icon(Icons.sos),
            tooltip: 'Darurat',
            onPressed: () => sendEmergency(context, widget.estate)),
        IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: reload)
      ]),
      body: SafeArea(
          child: FutureBuilder<RowData>(
              future: board,
              builder: (ctx, s) {
                if (s.hasError) return Center(child: Text(appError(s.error!)));
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return body(s.data!);
              })));
}
