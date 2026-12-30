part of 'community_view.dart';

void openDesk(BuildContext context, Estate estate, [String? section]) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          _Desk(estate, section?.isNotEmpty == true ? section! : 'parcel')));
}

class _Desk extends StatefulWidget {
  const _Desk(this.estate, this.section);
  final Estate estate;
  final String section;
  @override
  State<_Desk> createState() => _DeskState();
}

class _DeskState extends State<_Desk> {
  final service = Get.find<ResidentService>();
  GoClient get api => service.client;
  String get path => '${estatePath(widget.estate.id)}/desk';
  late String section = widget.section.startsWith('utility')
      ? 'utility'
      : widget.section.startsWith('stock')
          ? 'stock'
          : widget.section.startsWith('meeting')
              ? 'meeting'
              : widget.section;
  late final water = _WaterFilter(widget.section);
  late final stock = _SupplyFilter(widget.section);
  late final tasks = _DecisionFilter(widget.section);
  Future<RowData> load() async {
    final query = api.get('$path?section=${segment(section)}&compact=1');
    if (section != 'utility') return query;
    final parts = await Future.wait([
      query,
      api.get(water.month.isEmpty
          ? '$path/water'
          : '$path/water?month=${segment(water.month)}')
    ]);
    return {...parts.first, 'water': parts.last};
  }

  late Future<RowData> board = load();
  late final StreamSubscription<Changes> sub;
  void reload() => setState(() {
        board = load();
      });
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (mounted &&
          (e.affects('desk', widget.estate.id) ||
              e.affects('finance', widget.estate.id) ||
              (section == 'utility' &&
                  ['dues', 'houses', 'members']
                      .any((topic) => e.affects(topic, widget.estate.id))) ||
              (section == 'stock' &&
                  e.affects('maintenance', widget.estate.id)) ||
              (section == 'facility' &&
                  ['slots', 'reservations', 'facilities']
                      .any((topic) => e.affects(topic, widget.estate.id))) ||
              e.affects('access', widget.estate.id))) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> submit(RowData form, [String? preset]) async {
    final all = (form['fields'] as List).cast<RowData>();
    final entries =
        all.where((f) => !['select', 'image'].contains(f['type'])).toList();
    final selected = <String, String>{if (preset != null) 'ref': preset};
    String? photo, token, message;
    final ok = await editEntry(context,
        title: form['title'],
        fields: [
          for (final v in entries)
            EntryField(v['label'],
                maxLength: v['key'] == 'reference' ? 80 : 500,
                date: v['type'] == 'date',
                past: true,
                password: v['type'] == 'password',
                lines: v['key'] == 'note' ? 3 : 1,
                validate: v['type'] == 'number'
                    ? (text) => int.tryParse(text) == null
                        ? 'Gunakan angka bulat.'
                        : null
                    : null)
        ],
        extra: Column(children: [
          if (form['key'] == 'deposit')
            const Text(
                'Penerimaan akan tercatat di kas. Lampirkan bukti transaksi dan gunakan referensi unik.'),
          if (form['key'] == 'refund_deposit')
            const Text(
                'Kembalikan sebagian atau seluruh sisa saldo. Bila perlu persetujuan, dana dicadangkan sampai pengurus lain memeriksa pengajuan di Rekonsiliasi.'),
          if (form['key'] == 'deduct_deposit')
            const Text(
                'Potongan mengurangi saldo tanpa menambah kas lagi. Pemesan dapat melihat alasan dan bukti.'),
          if (form['key'] == 'confirm_wait')
            const Text(
                'Fasilitas dengan persetujuan manual tetap memerlukan persetujuan pengelola.'),
          if (form['key'] == 'minutes')
            const Text(
                'Keputusan tercantum di notulen warga. Saat disimpan, tugas pertama otomatis dikirim kepada pengurus yang dipilih.'),
          for (final v in all)
            if (v['type'] == 'select')
              DropdownButtonFormField<String>(
                  initialValue: selected[v['key']],
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: v['label'],
                      helperText: v['options'] == null
                          ? 'Belum ada pilihan yang memenuhi syarat.'
                          : null),
                  items: [
                    for (final option in v['options'] ?? [])
                      DropdownMenuItem<String>(
                          value: option['key'],
                          child: Text(
                              (option['label'] as String)
                                  .replaceAll('\n', ' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis))
                  ],
                  itemHeight: null,
                  validator: (val) => val == null ? 'Pilih salah satu.' : null,
                  onChanged: (val) {
                    if (val != null) selected[v['key']] = val;
                  })
            else if (v['type'] == 'image')
              TransferPicker(
                  update: (value) => photo = value, label: 'foto lampiran')
        ]), save: (values) async {
      if (photo == null && all.any((v) => v['type'] == 'image')) {
        throw const ApiError('Lampirkan foto terlebih dahulu.');
      }
      final res = await api.post(path, {
        'section': section,
        'action': form['key'],
        'fields': {
          ...selected,
          for (final (i, v) in entries.indexed) v['key']: values[i]
        },
        if (photo != null) 'proof': photo
      });
      token = res['invitation_token'] as String?;
      message = res['message'] as String?;
    });
    if (!mounted || !ok || !context.isCurrentRoute) return;
    reload();
    if (token != null) {
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Salin kode undangan pribadi'),
                  content: SelectableText(token!),
                  actions: [
                    TextButton(
                        onPressed: () => ctx.popIfCurrent(),
                        child: const Text('Tutup'))
                  ]));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message ?? 'Tersimpan.')));
    }
  }

  Future<void> image(String id) async {
    try {
      final data =
          await api.request('GET', '$path/${segment(id)}/image') as Uint8List;
      if (mounted && context.isCurrentRoute) {
        await showDialog<void>(
            context: context,
            builder: (_) =>
                Dialog(child: InteractiveViewer(child: Image.memory(data))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Layanan perumahan'), actions: [
        IconButton(onPressed: reload, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: FutureBuilder<RowData>(
              future: board,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (s.hasError) return Center(child: Text(appError(s.error!)));
                final data = s.data!;
                final items = data['water'] != null || data['supply'] != null
                    ? <RowData>[]
                    : (data['items'] as List).cast<RowData>();
                return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + (data['paged'] == true ? 2 : 1),
                    itemBuilder: (ctx, i) {
                      if (i == 0) {
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.estate.name),
                              DropdownButton<String>(
                                  value: section,
                                  isExpanded: true,
                                  items: [
                                    for (final v in data['sections'])
                                      DropdownMenuItem<String>(
                                          value: v['key'],
                                          child: Text(v['label']))
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      section = val;
                                      reload();
                                    }
                                  }),
                              if (section == 'transfer')
                                const Text(
                                    'Kedua pihak membutuhkan autentikator aktif. Usulan berlaku 24 jam. Akses pemilik lama dinonaktifkan dan undangan tertunda dibatalkan setelah diterima.'),
                              if (section == 'balance' &&
                                  widget.estate.role == 'owner')
                                OutlinedButton.icon(
                                    onPressed: () => openTariffSchedules(
                                        context, widget.estate),
                                    icon: const Icon(
                                        Icons.calendar_month_outlined),
                                    label: const Text('Jadwal iuran bulanan')),
                              if (section == 'balance')
                                const Text(
                                    'Catat hanya selisih lebih yang sudah diverifikasi. Pelunasan dari saldo tidak menambah kas.'),
                              if (section == 'meeting')
                                const Text(
                                    'Satu suara per rumah sampai rapat ditutup atau tanggal rapat berlalu (WIB).'),
                              if (section == 'parcel')
                                const Text(
                                    'Berikan kode hanya saat paket diserahkan.'),
                              if (section == 'facility')
                                const Text(
                                    'Deposit dicatat terpisah dari kas.'),
                              if (data['water'] != null)
                                _Water(
                                    data['water'], water, path, image, reload)
                              else if (data['supply'] != null)
                                _Supply(
                                    data, stock, path, submit, image, reload)
                              else
                                Wrap(spacing: 8, children: [
                                  for (final form in data['forms'])
                                    OutlinedButton(
                                        onPressed: () => submit(form),
                                        child: Text(form['title']))
                                ]),
                              if (section == 'facility')
                                _FacilityLedger(data, submit, image, reload),
                              if (section == 'meeting')
                                _Decisions(
                                    data, tasks, '$path/decisions', reload),
                              if (data['paged'] != true &&
                                  items.isEmpty &&
                                  data['supply'] == null &&
                                  data['water'] == null)
                                const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text('Belum ada catatan.'))
                            ]);
                      }
                      if (i > items.length) {
                        final sections = <String, String>{
                          for (final opt in data['sections'])
                            opt['key']: opt['label']
                        };
                        return ArchiveHistory(
                            key: ValueKey(section),
                            api: api,
                            estate: widget.estate.id,
                            kind: 'desk',
                            section: section,
                            sections: sections,
                            render: (v) => record(ctx, v, sections));
                      }
                      return record(ctx, items[i - 1], {});
                    });
              })));
  Widget record(BuildContext ctx, RowData v, Map<String, String> sections) {
    final time = DateTime.fromMillisecondsSinceEpoch((v['at'] as int) * 1000,
            isUtc: true)
        .add(const Duration(hours: 7));
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v['title'], style: Theme.of(ctx).textTheme.titleMedium),
              if (v['state'] != '')
                Text(v['state'] == 'cancelled' ? 'Dibatalkan' : v['state']),
              if (sections.containsKey(v['section']))
                Text([sections[v['section']], v['house']]
                    .whereType<String>()
                    .join(' · ')),
              SelectableText(v['summary']),
              if (v['at'] > 0)
                Text(
                    '${v["actor"]} · ${DateFormat("dd/MM/yyyy HH:mm").format(time)} WIB'),
              if (v['image'] == true)
                TextButton(
                    onPressed: () => image(v['id']),
                    child: const Text('Lihat lampiran'))
            ])));
  }
}
