part of 'community_view.dart';

void openTariffSchedules(BuildContext context, Estate estate,
    {bool pendingOnly = false}) {
  if (estate.role != 'owner') return;
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _TariffSchedules(estate, pendingOnly)));
}

String _targetStatus(String code) => switch (code) {
      'ready' => 'Siap ditagih',
      'duplicate' => 'Sudah ditagih',
      'missing_payer' => 'Belum ada pembayar',
      _ => 'Periksa data'
    };

String _targetLabel(RowData v) => [v['houses'], v['name']]
    .whereType<String>()
    .where((s) => s.isNotEmpty)
    .join(' · ');
String _targetDescription(RowData v) =>
    v['state'] == 'missing_payer' && v['vacant'] == true
        ? 'Dikonfirmasi kosong'
        : _targetStatus(v['state']);
String _billingScope(RowData v) =>
    v['tariff_name'] ??
    (v['per_house'] == true ? 'Semua rumah' : 'Semua akun warga');
String _billingUnit(RowData v) => v['per_house'] == true ? 'rumah' : 'akun';
List<RowData> _missed(RowData v) =>
    (v['missed'] as List? ?? []).cast<RowData>();

class _TariffSchedules extends StatefulWidget {
  const _TariffSchedules(this.estate, this.pendingOnly);
  final Estate estate;
  final bool pendingOnly;
  @override
  State<_TariffSchedules> createState() => _TariffSchedulesState();
}

class _TariffSchedulesState extends State<_TariffSchedules> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  late String filter = widget.pendingOnly ? 'pending' : 'all';
  String search = '';
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (mounted &&
          ['access', 'dues', 'desk', 'members', 'houses', 'residents']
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

  Future<void> open(Widget page) async {
    final receipt = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    refresh();
    if (receipt != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(receipt)));
    }
  }

  Widget card(RowData v) {
    final active = v['active'] == true;
    final excluded = (v['excluded'] as List? ?? []).cast<RowData>();
    final detail = '$path/${segment(v["id"])}';
    final group = v['tariff_id'] != null;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v["title"]} · ${_billingScope(v)}',
                  style: Theme.of(context).textTheme.titleMedium),
              Text(
                  '${_rupiah.format(v["amount"])} per ${_billingUnit(v)} · ${active ? "Aktif" : "Dijeda"}'),
              if (active)
                Text(
                    'Terbit ${v["next_issue"]} · Jatuh tempo ${v["next_due"]}'),
              if ((v['last_month'] ?? '') != '')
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
              if (_missed(v).isNotEmpty) ...[
                const Divider(),
                Text('Periode terlewat',
                    style: Theme.of(context).textTheme.titleSmall),
                for (final gap in _missed(v))
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Tinjau ${gap["month"]}'),
                      subtitle: Text(
                          '${_rupiah.format(gap["amount"])} · Jatuh tempo ${gap["due_date"]}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => open(_MissedReview(detail, gap['month'])))
              ],
              Wrap(children: [
                TextButton(
                    onPressed: () => open(_EditTariff(path, v, false, group)),
                    child: const Text('Tinjau atau ubah')),
                TextButton(
                    onPressed: () => open(_EditTariff(path, v, true, group)),
                    child: Text(active ? 'Jeda' : 'Lanjutkan')),
                TextButton.icon(
                    onPressed: () => open(_DuesDecisionHistory(detail, v)),
                    icon: const Icon(Icons.history),
                    label: const Text('Riwayat keputusan'))
              ])
            ])));
  }

  Widget list(List<RowData> rows) {
    final count = rows.fold<int>(0, (n, v) => n + _missed(v).length);
    final matches = rows.where((v) {
      final ok = switch (filter) {
        'pending' => _missed(v).isNotEmpty,
        'active' => v['active'] == true,
        'paused' => v['active'] != true,
        _ => true
      };
      return ok &&
          [v["title"], _billingScope(v), ..._missed(v).map((g) => g["month"])]
              .join(' ')
              .toLowerCase()
              .contains(search);
    });
    final visible = [
      ...matches.where((v) => _missed(v).isNotEmpty),
      ...matches.where((v) => _missed(v).isEmpty)
    ];
    return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: visible.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) return card(visible[i - 1]);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.estate.name} · $count periode perlu ditinjau',
                    style: Theme.of(context).textTheme.titleMedium),
                const Text(
                    'Semua tanggal mengikuti WIB. Periksa pembayar sebelum menerbitkan tagihan susulan.'),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                      onPressed: () =>
                          open(_EditTariff(path, null, false, false)),
                      icon: const Icon(Icons.add),
                      label: const Text('Jadwal umum baru')),
                  OutlinedButton.icon(
                      onPressed: () =>
                          open(_EditTariff(path, null, false, true)),
                      icon: const Icon(Icons.add),
                      label: const Text('Jadwal kelompok baru'))
                ]),
                const SizedBox(height: 12),
                TextFormField(
                    initialValue: search,
                    decoration: const InputDecoration(
                        labelText: 'Nama, kelompok atau YYYY-MM',
                        prefixIcon: Icon(Icons.search)),
                    onChanged: (s) => setState(() => search = s.toLowerCase())),
                Wrap(spacing: 6, children: [
                  for (final entry in const {
                    'all': 'Semua',
                    'pending': 'Terlewat',
                    'active': 'Aktif',
                    'paused': 'Dijeda'
                  }.entries)
                    ChoiceChip(
                        label: Text(entry.value),
                        selected: filter == entry.key,
                        onSelected: (_) => setState(() => filter = entry.key))
                ]),
                if (visible.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(rows.isEmpty
                          ? 'Belum ada jadwal bulanan.'
                          : filter == 'pending' && count == 0
                              ? 'Semua periode sudah ditinjau.'
                              : 'Tidak ada jadwal yang cocok.'))
              ]);
        });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Jadwal iuran bulanan'), actions: [
        IconButton(
            onPressed: refresh,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: RemoteSection(future: load, retry: refresh, builder: list)));
}

class _EditTariff extends StatefulWidget {
  const _EditTariff(this.path, this.original, this.toggle, this.groupMode);
  final String path;
  final RowData? original;
  final bool toggle, groupMode;
  @override
  State<_EditTariff> createState() => _EditTariffState();
}

class _EditTariffState extends State<_EditTariff> {
  final api = Get.find<ResidentService>().client;
  late Future<List<RowData>> groups = widget.groupMode
      ? api.rows('${widget.path}/tariffs')
      : Future.value(<RowData>[]);
  late bool perHouse = original?['per_house'] ?? true;
  late String amount = original?['amount']?.toString() ?? '';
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
      if (widget.groupMode)
        'tariff_id': group
      else
        'amount': int.tryParse(amount) ?? 0,
      'per_house': perHouse,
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
      if (!widget.groupMode &&
          (!RegExp(r'^[0-9]{1,12}$').hasMatch(amount) ||
              (int.tryParse(amount) ?? 0) < 1)) {
        throw const ApiError(
            'Isi nominal rupiah bulat dari 1 sampai 999.999.999.999.');
      }
      if (widget.groupMode && group == null) {
        throw const ApiError('Pilih kelompok tarif.');
      }
      if (name.trim().runes.length > 120 ||
          name.trim().isEmpty ||
          !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(start.trim()) ||
          first < 1 ||
          first > 28 ||
          last < first ||
          last > 31) {
        throw const ApiError(
            'Isi nama (maksimal 120 karakter) dan bulan, lalu periksa tanggal terbit (1–28) dan jatuh tempo (sampai 31).');
      }
      if (preview == null) {
        final value = await api.post('${widget.path}/preview',
            {...body, if (original != null) 'schedule_id': original!['id']});
        if (value['version'] is! String ||
            value['schedule'] is! RowData ||
            value['targets'] is! List) {
          throw const ApiError(
              'Pratinjau belum lengkap. Perbarui server dan coba lagi.');
        }
        if (mounted) setState(() => preview = value);
      } else {
        final saved = await api.request(
            original == null ? 'POST' : 'PUT',
            original == null
                ? widget.path
                : '${widget.path}/${segment(original!["id"])}',
            {...body, 'version': preview!['version']});
        if (mounted) {
          Navigator.pop(
              context,
              preview!['immediate'] == true
                  ? 'Jadwal tersimpan. ${saved["issued"]} terbit · ${saved["skipped"]} dilewati.'
                  : active
                      ? 'Jadwal tersimpan.'
                      : 'Jadwal dijeda.');
        }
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
        if (!widget.groupMode) ...[
          DropdownButtonFormField<bool>(
              decoration: const InputDecoration(labelText: 'Sasaran tagihan'),
              initialValue: perHouse,
              isExpanded: true,
              items: const [
                DropdownMenuItem(value: true, child: Text('Per rumah')),
                DropdownMenuItem(value: false, child: Text('Per akun warga'))
              ],
              onChanged: busy || original != null
                  ? null
                  : (v) => setState(() => perHouse = v!)),
          Text(perHouse
              ? 'Satu tagihan untuk pembayar utama tiap rumah.'
              : 'Satu tagihan untuk setiap akun warga aktif.'),
          field('Nominal (Rp)', amount, (s) => amount = s, number: true)
        ] else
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
    return PopScope(
        canPop: !busy,
        child: Scaffold(
            appBar: AppBar(
                title: Text(result != null
                    ? 'Pratinjau tagihan'
                    : widget.groupMode
                        ? 'Jadwal kelompok'
                        : 'Jadwal umum')),
            body: SafeArea(
                child: FutureBuilder<List<RowData>>(
                    future: groups,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              Text(appError(snapshot.error!)),
                              TextButton(
                                  onPressed: () => setState(() => groups =
                                      api.rows('${widget.path}/tariffs')),
                                  child: const Text('Coba lagi'))
                            ]));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (widget.groupMode && snapshot.data!.isEmpty) {
                        return const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                                'Buat kelompok tarif dan tetapkan rumah melalui Layanan perumahan terlebih dahulu.'));
                      }
                      return ListView(
                          key: ValueKey(result != null),
                          padding: const EdgeInsets.all(16),
                          children: [
                            if (result == null)
                              form(snapshot.data!)
                            else ...[
                              Text('${s["title"]} · ${_billingScope(s)}',
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              Text(
                                  '${_rupiah.format(s["amount"])} per ${_billingUnit(s)}'),
                              if (!active)
                                const Text(
                                    'Jadwal dijeda. Tidak ada tagihan yang akan diterbitkan.')
                              else ...[
                                Text(
                                    'Terbit ${s["next_issue"]} · Jatuh tempo ${s["next_due"]}'),
                                Text(
                                    '${_rupiah.format(result["total"])} untuk ${result["ready"]} ${_billingUnit(s)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                Text(
                                    '${result["duplicates"]} sudah ditagih · ${result["missing"]} tanpa pembayar'),
                                Text(result["immediate"] == true
                                    ? 'Saat disimpan, tagihan yang siap langsung diterbitkan.'
                                    : 'Pembayar dan tagihan yang sudah ada diperiksa kembali pada tanggal terbit.'),
                                for (final v in targets)
                                  ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(_targetLabel(v)),
                                      subtitle: Text(_targetDescription(v))),
                                if (targets.isEmpty)
                                  Text(widget.groupMode
                                      ? 'Tetapkan rumah ke kelompok ini sebelum mengaktifkan jadwal.'
                                      : 'Belum ada sasaran. Periksa penghuni sebelum tanggal terbit.')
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
                                      color:
                                          Theme.of(context).colorScheme.error)),
                            FilledButton(
                                onPressed: busy ||
                                        (result != null &&
                                            active &&
                                            widget.groupMode &&
                                            targets.isEmpty)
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
                                            : widget.groupMode
                                                ? 'Simpan jadwal kelompok'
                                                : 'Simpan jadwal umum'))
                          ]);
                    }))));
  }
}
