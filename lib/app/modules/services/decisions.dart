part of 'community_view.dart';

class _DecisionFilter {
  _DecisionFilter(String focus)
      : pinned = focus.startsWith('meeting:') ? focus.substring(8) : '',
        mode = focus == 'meeting_late'
            ? 'late'
            : focus == 'meeting_open'
                ? 'active'
                : 'all';
  String pinned, mode, term = '';
  int limit = 10;
}

class _Decisions extends StatefulWidget {
  const _Decisions(this.board, this.filter, this.path, this.reload);
  final RowData board;
  final _DecisionFilter filter;
  final String path;
  final VoidCallback reload;
  @override
  State<_Decisions> createState() => _DecisionsState();
}

class _DecisionsState extends State<_Decisions> {
  final api = Get.find<ResidentService>().client;
  String get today => widget.board['today'] ?? '';
  bool get editor => widget.board['editor'] == true;
  bool lateTask(RowData d) =>
      d['state'] != 'done' && (d['deadline'] as String).compareTo(today) < 0;
  List<RowData> get staff {
    for (final form in _bookRows(widget.board['forms'])) {
      if (form['key'] != 'minutes') continue;
      for (final field in _bookRows(form['fields'])) {
        if (field['key'] == 'assignee') return _bookRows(field['options']);
      }
    }
    return [];
  }

  Future<void> change(RowData task, String action, String label) async {
    final assigning = ['create', 'assign', 'reopen'].contains(action);
    final publish = action == 'finish';
    final due = task['deadline'] as String;
    final options = staff;
    String? actor = options.any((v) => v['key'] == task['assignee'])
        ? task['assignee']
        : null;
    String priority = task['priority'];
    String? proof;
    // Keep the original version even if the board refreshes beneath the dialog.
    final savePath = widget.path;
    final today = this.today;
    final ok = await editEntry(context,
        title: label,
        submit: publish ? 'Terbitkan di notulen' : 'Simpan',
        fields: [
          if (action == 'create')
            const EntryField('Tugas tambahan untuk notulen',
                maxLength: 500, lines: 2),
          if (assigning)
            EntryField('Tenggat tugas (WIB)',
                date: true,
                past: true,
                value: due.compareTo(today) < 0 ? today : due,
                validate: (v) => v.compareTo(today) < 0
                    ? 'Pilih hari ini atau setelahnya.'
                    : null),
          EntryField(
              publish
                  ? 'Hasil untuk warga'
                  : action == 'report'
                      ? 'Laporan pekerjaan'
                      : 'Catatan internal',
              maxLength: 500,
              lines: 3)
        ],
        extra: Column(children: [
          if (assigning) ...[
            DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: actor,
                decoration:
                    const InputDecoration(labelText: 'Penanggung jawab'),
                items: [
                  for (final person in options)
                    DropdownMenuItem<String>(
                        value: person['key'],
                        child: Text(person['label'],
                            overflow: TextOverflow.ellipsis))
                ],
                validator: (v) => v == null ? 'Pilih pengurus aktif.' : null,
                onChanged: (v) => actor = v),
            DropdownButtonFormField<String>(
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'Prioritas'),
                items: const [
                  DropdownMenuItem(value: 'normal', child: Text('Normal')),
                  DropdownMenuItem(value: 'high', child: Text('Tinggi'))
                ],
                onChanged: (v) => priority = v ?? priority),
          ],
          if (publish)
            const Text(
                'Hasil akan terlihat oleh warga. Jangan sertakan data pribadi atau rincian keuangan. Foto tetap internal.'),
          if (action == 'report')
            const Text('Laporan dan foto hanya untuk pemeriksaan internal.'),
          if (action == 'reopen')
            const Text(
                'Hasil akan ditarik dari notulen dan tetap ada di riwayat internal.'),
          if (['report', 'comment', 'finish'].contains(action))
            TransferPicker(
                update: (v) => proof = v, label: 'bukti internal (opsional)')
        ]), save: (fields) async {
      await api.post(savePath, {
        'action': action,
        'note': fields.last,
        if (action == 'create') ...{
          'version': 0,
          'minutes': task['minutes'],
          'title': fields.first
        } else ...{
          'version': task['version'],
          'id': task['id']
        },
        if (assigning) ...{
          'assignee': actor,
          'priority': priority,
          'deadline': fields[fields.length - 2]
        },
        if (proof != null) 'proof': proof,
      });
    });
    if (ok && mounted) widget.reload();
  }

  Widget taskCard(RowData d) {
    final mine = d['mine'] == true,
        done = d['state'] == 'done',
        review = d['review'] == true;
    final internal = editor || mine;
    const states = {
      'open': 'Terbuka',
      'working': 'Dikerjakan',
      'waiting': 'Menunggu',
      'done': 'Selesai'
    };
    final status = review ? 'Menunggu pemeriksaan' : states[d['state']];
    final path = '${widget.path}/${segment(d["id"])}';
    Widget command(String action, String text) => OutlinedButton(
        onPressed: () => change(d, action, text), child: Text(text));
    return Card(
        child: ExpansionTile(
            key: PageStorageKey('decision-${d["id"]}'),
            initiallyExpanded: widget.filter.pinned == d['id'],
            title: Text(d['title']),
            subtitle: Text([
              '${d["name"]} · ${d["deadline"]} WIB',
              [
                status,
                if (mine) 'Tugas saya',
                if (d['priority'] == 'high') 'Prioritas tinggi',
                if (lateTask(d)) 'Terlambat',
                if (d['escalated'] == true) 'Dieskalasi'
              ].join(' · ')
            ].join('\n')),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Text('${d["agenda"]} · ${d["day"]}'),
          if (done && d['result'] != null) ...[
            SelectableText(d['result']),
            Text(
                'Diterbitkan oleh ${d["publisher"]} · ${_stamp(d["published"])}')
          ],
          if (internal && d['draft'] != null)
            SelectableText('Laporan internal\n${d["draft"]}'),
          if (internal)
            Wrap(spacing: 6, children: [
              if (!done) ...[
                if (!review) ...[
                  if (d['state'] != 'working') command('start', 'Kerjakan'),
                  if (d['state'] != 'waiting')
                    command('wait', 'Tandai menunggu'),
                  if (mine) command('report', 'Ajukan hasil'),
                  if (editor) command('assign', 'Atur penugasan')
                ],
                if (editor && review) command('return', 'Minta perbaikan'),
                command('comment', 'Tambah catatan'),
                if (editor) command('finish', 'Terbitkan hasil')
              ],
              if (editor && done) command('reopen', 'Buka kembali'),
              if (editor) command('create', 'Tambah tugas'),
              TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => _DecisionHistory(path))),
                  child: const Text('Riwayat tugas'))
            ])
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filter;
    final rows = _bookRows(widget.board['decisions']);
    final active = rows.where((d) => d['state'] != 'done');
    final visible = rows.where((d) {
      if (f.pinned.isNotEmpty && f.pinned != d['id']) return false;
      if (![d['agenda'], d['title'], d['name'], d['result']]
          .join(' ')
          .toLowerCase()
          .contains(f.term.trim().toLowerCase())) {
        return false;
      }
      return switch (f.mode) {
        'mine' => d['mine'] == true,
        'active' => d['state'] != 'done',
        'late' => lateTask(d),
        'review' => d['review'] == true,
        'done' => d['state'] == 'done',
        _ => true
      };
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(),
      Text('Tindak lanjut keputusan',
          style: Theme.of(context).textTheme.titleMedium),
      Text(
          '${active.length} aktif · ${active.where((d) => d["review"] == true).length} perlu diperiksa · ${active.where(lateTask).length} terlambat'),
      if (f.pinned.isNotEmpty)
        TextButton(
            onPressed: () => setState(() {
                  f.pinned = '';
                }),
            child: const Text('Lihat semua tugas rapat'))
      else if (rows.isNotEmpty) ...[
        TextFormField(
            initialValue: f.term,
            decoration: const InputDecoration(
                labelText: 'Cari tugas rapat', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() {
                  f.term = v;
                  f.limit = 10;
                })),
        DropdownButton<String>(
            isExpanded: true,
            value: f.mode,
            items: [
              for (final entry in const {
                'all': 'Semua tugas',
                'active': 'Aktif',
                'mine': 'Tugas saya',
                'review': 'Menunggu pemeriksaan',
                'late': 'Terlambat',
                'done': 'Selesai'
              }.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value))
            ],
            onChanged: (v) => setState(() {
                  f.mode = v ?? 'all';
                  f.limit = 10;
                }))
      ],
      if (visible.isEmpty)
        Text(rows.isEmpty
            ? 'Belum ada tugas rapat.'
            : 'Tidak ada tugas yang sesuai.'),
      for (final d in visible.take(f.limit)) taskCard(d),
      if (visible.length > f.limit)
        TextButton(
            onPressed: () => setState(() {
                  f.limit += 10;
                }),
            child: const Text('Tampilkan lebih banyak')),
      const Divider(),
      Text('Agenda dan notulen', style: Theme.of(context).textTheme.titleMedium)
    ]);
  }
}

class _DecisionHistory extends StatefulWidget {
  const _DecisionHistory(this.path);
  final String path;
  @override
  State<_DecisionHistory> createState() => _DecisionHistoryState();
}

class _DecisionHistoryState extends State<_DecisionHistory> {
  final api = Get.find<ResidentService>().client;
  final pages = [0];
  Future<List<RowData>> load() => api.rows(
      '${widget.path}/history${pages.last == 0 ? "" : "?before=${pages.last}"}');
  late Future<List<RowData>> data = load();
  void reload() => setState(() {
        data = load();
      });
  Future<void> image(int seq) async {
    try {
      final photo = await api.request('GET', '${widget.path}/image?event=$seq')
          as Uint8List;
      if (mounted && context.isCurrentRoute) {
        await showDialog<void>(
            context: context,
            builder: (_) =>
                Dialog(child: InteractiveViewer(child: Image.memory(photo))));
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
      appBar: AppBar(title: const Text('Riwayat tugas rapat')),
      body: SafeArea(
          child: RemoteSection<List<RowData>>(
              future: data,
              retry: reload,
              builder: (rows) =>
                  ListView(padding: const EdgeInsets.all(16), children: [
                    for (final e in rows)
                      Card(
                          child: ListTile(
                              title: Text(e['event']),
                              subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${e["actor"]} · ${_stamp(e["at"])}'),
                                    Text(
                                        '${e["assignee"]} · ${e["deadline"]} WIB'),
                                    SelectableText(e['note'] ?? ''),
                                    if (e['proof'] == true)
                                      TextButton(
                                          onPressed: () => image(e['id']),
                                          child: const Text(
                                              'Lihat bukti internal'))
                                  ]))),
                    if (pages.length > 1)
                      TextButton(
                          onPressed: () {
                            pages.removeLast();
                            reload();
                          },
                          child: const Text('Lebih baru')),
                    if (rows.length == 20)
                      TextButton(
                          onPressed: () {
                            pages.add(rows.last['id']);
                            reload();
                          },
                          child: const Text('Lebih lama'))
                  ]))));
}
