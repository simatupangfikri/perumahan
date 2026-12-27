part of 'community_view.dart';

void openTariffSchedules(BuildContext context, Estate estate) {
  if (estate.role != 'owner') return;
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _TariffSchedules(estate)));
}

String _targetStatus(String code) => switch (code) {
      'ready' => 'Siap ditagih',
      'duplicate' => 'Sudah ditagih',
      'missing_payer' => 'Belum ada pembayar',
      _ => 'Periksa data'
    };

class _TariffSchedules extends StatefulWidget {
  const _TariffSchedules(this.estate);
  final Estate estate;
  @override
  State<_TariffSchedules> createState() => _TariffSchedulesState();
}

class _TariffSchedulesState extends State<_TariffSchedules> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (mounted &&
          ['access', 'dues', 'desk']
              .any((topic) => e.affects(topic, widget.estate.id))) {
        refresh();
      }
    });
  }

  String get path =>
      '${estatePath(widget.estate.id)}/management/dues/schedules';
  late Future<List<RowData>> load = service.client.rows(path);
  void refresh() => setState(() {
        load = service.client.rows(path);
      });
  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> edit([RowData? original, bool toggle = false]) async {
    final done = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _EditTariff(path, original, toggle)));
    if (!mounted) return;
    refresh();
    if (done == true) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jadwal kelompok tersimpan.')));
    }
  }

  Widget card(RowData v) {
    final active = v['active'] == true;
    final excluded = (v['excluded'] as List? ?? []).cast<RowData>();
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v["title"]} · ${v["tariff_name"]}',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(
                  '${_rupiah.format(v["amount"])} per rumah · ${active ? "Aktif" : "Dijeda"}'),
              if (active)
                Text(
                    'Terbit ${v["next_issue"]} · Jatuh tempo ${v["next_due"]}'),
              if (v['last_month'] != '')
                Text(
                    '${v["last_month"]} · ${v["issued"]} terbit · ${v["skipped"]} dilewati'),
              if (excluded.isNotEmpty)
                ExpansionTile(
                    title: const Text('Rumah yang dilewati'),
                    tilePadding: EdgeInsets.zero,
                    children: [
                      for (final x in excluded)
                        ListTile(
                            title: Text(x['label']),
                            subtitle: Text(_targetStatus(x['reason'])))
                    ]),
              if ((v['missed'] as List? ?? []).isNotEmpty)
                const Text(
                    'Tinjau periode terlewat di menu Jadwal bulanan pada web.'),
              Wrap(children: [
                TextButton(
                    onPressed: () => edit(v),
                    child: const Text('Tinjau atau ubah')),
                TextButton(
                    onPressed: () => edit(v, true),
                    child: Text(active ? 'Jeda' : 'Lanjutkan'))
              ])
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Jadwal kelompok'), actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: FutureBuilder<List<RowData>>(
              future: load,
              builder: (context, s) {
                if (s.hasError) return Center(child: Text(appError(s.error!)));
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final groups = s.data!.where((r) => r['tariff_id'] != null);
                return ListView(padding: const EdgeInsets.all(16), children: [
                  const Text(
                      'Pembayar dan kelompok rumah diperiksa tiap periode. Semua tanggal mengikuti WIB.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                      onPressed: () => edit(),
                      icon: const Icon(Icons.add),
                      label: const Text('Jadwal kelompok baru')),
                  if (groups.isEmpty)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                            'Belum ada jadwal kelompok. Kelola tarif melalui Layanan perumahan.')),
                  for (final v in groups) card(v)
                ]);
              })));
}

class _EditTariff extends StatefulWidget {
  const _EditTariff(this.path, this.original, this.toggle);
  final String path;
  final RowData? original;
  final bool toggle;
  @override
  State<_EditTariff> createState() => _EditTariffState();
}

class _EditTariffState extends State<_EditTariff> {
  final api = Get.find<ResidentService>().client;
  late final groups = api.rows('${widget.path}/tariffs');
  RowData? get original => widget.original;
  late String? group = original?['tariff_id'];
  late String name = original?['title'] ?? '';
  late String issue = original?['issue_day']?.toString() ?? '1';
  late String due = original?['due_day']?.toString() ?? '10';
  late bool remind = original?['remind'] ?? false;
  late String start = original?['start_month'] ?? initialMonth();
  bool get active => widget.toggle
      ? (original?['active'] != true)
      : (original?['active'] ?? true);
  bool busy = false;
  String? problem;
  RowData? preview;
  String initialMonth() {
    final today = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateFormat('yyyy-MM').format(
        DateTime.utc(today.year, today.month + (today.day > 10 ? 1 : 0)));
  }

  Future<void> submit() async {
    if (busy) return;
    final first = int.tryParse(issue) ?? 0, last = int.tryParse(due) ?? 0;
    final body = <String, dynamic>{
      'title': name.trim(),
      'tariff_id': group,
      'per_house': true,
      'active': active,
      'remind': remind,
      'issue_day': first,
      'due_day': last,
      'start_month': start.trim(),
      if (original != null) 'revision': original!['revision']
    };
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      if (group == null ||
          name.trim().isEmpty ||
          !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(start.trim()) ||
          first < 1 ||
          first > 28 ||
          last < first ||
          last > 31) {
        throw const ApiError(
            'Pilih kelompok, isi nama dan bulan, lalu periksa tanggal terbit (1–28) dan jatuh tempo (sampai 31).');
      }
      if (preview == null) {
        final value = await api.post('${widget.path}/preview',
            {...body, if (original != null) 'schedule_id': original!['id']});
        if (mounted) setState(() => preview = value);
      } else {
        await api.request(
            original == null ? 'POST' : 'PUT',
            original == null
                ? widget.path
                : '${widget.path}/${segment(original!["id"])}',
            {...body, 'version': preview!['version']});
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          problem = appError(e);
          preview = null;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String label, String value, ValueChanged<String> update,
          {bool fixed = false, bool number = false}) =>
      Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextFormField(
              decoration: InputDecoration(labelText: label),
              initialValue: value,
              enabled: !busy && !widget.toggle && !fixed,
              onChanged: update,
              keyboardType:
                  number ? TextInputType.number : TextInputType.text));

  Widget form(List<RowData> items) => Column(children: [
        DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: group,
            decoration: const InputDecoration(labelText: 'Kelompok tarif'),
            items: [
              for (final v in items)
                DropdownMenuItem(
                    value: v['id'] as String,
                    child: Text(
                        '${v["name"]} · ${_rupiah.format(v["amount"])} · ${v["houses"]} rumah',
                        overflow: TextOverflow.ellipsis))
            ],
            onChanged: original == null && !busy
                ? (v) => setState(() => group = v)
                : null),
        field('Nama iuran', name, (v) => name = v, fixed: original != null),
        field('Bulan mulai (YYYY-MM)', start, (v) => start = v,
            fixed: original != null),
        field('Tanggal terbit', issue, (v) => issue = v, number: true),
        field('Jatuh tempo', due, (v) => due = v, number: true),
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kirim pengingat otomatis'),
            value: remind,
            onChanged: busy || widget.toggle
                ? null
                : (v) => setState(() => remind = v == true))
      ]);
  @override
  Widget build(BuildContext context) {
    final result = preview;
    final s = result?['schedule'];
    final targets = (result?['targets'] as List? ?? []).cast<RowData>();
    return Scaffold(
        appBar: AppBar(
            title:
                Text(result != null ? 'Pratinjau tagihan' : 'Jadwal kelompok')),
        body: SafeArea(
            child: FutureBuilder<List<RowData>>(
                future: groups,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text(appError(snapshot.error!)));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data!.isEmpty) {
                    return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                            'Buat kelompok tarif dan tetapkan rumah melalui Layanan perumahan terlebih dahulu.'));
                  }
                  return ListView(padding: const EdgeInsets.all(16), children: [
                    if (result == null)
                      form(snapshot.data!)
                    else ...[
                      Text('${s["title"]} · ${s["tariff_name"]}',
                          style: Theme.of(context).textTheme.titleLarge),
                      Text('${_rupiah.format(s["amount"])} per rumah'),
                      if (!active)
                        const Text(
                            'Jadwal dijeda. Tidak ada tagihan yang akan diterbitkan.')
                      else ...[
                        Text(
                            'Terbit ${s["next_issue"]} · Jatuh tempo ${s["next_due"]}'),
                        Text(
                            '${_rupiah.format(result["total"])} untuk ${result["ready"]} rumah',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            '${result["duplicates"]} sudah ditagih · ${result["missing"]} tanpa pembayar'),
                        const Text(
                            'Jika tanggal terbit hari ini, tagihan langsung terbit setelah disimpan.'),
                        for (final v in targets)
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('${v["houses"]} · ${v["name"]}'),
                              subtitle: Text(v['state'] == 'missing_payer' &&
                                      v['vacant'] == true
                                  ? 'Dikonfirmasi kosong'
                                  : _targetStatus(v['state']))),
                        if (targets.isEmpty)
                          const Text(
                              'Tetapkan rumah ke kelompok ini sebelum mengaktifkan jadwal.')
                      ],
                      TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() => preview = null),
                          child: const Text('Kembali ke pengaturan'))
                    ],
                    if (problem != null)
                      Text(problem!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    FilledButton(
                        onPressed: busy ||
                                (result != null && active && targets.isEmpty)
                            ? null
                            : submit,
                        child: Text(busy
                            ? 'Memproses…'
                            : result == null
                                ? 'Lihat pratinjau'
                                : widget.toggle
                                    ? (active
                                        ? 'Lanjutkan jadwal'
                                        : 'Jeda jadwal')
                                    : 'Simpan jadwal kelompok'))
                  ]);
                })));
  }
}
