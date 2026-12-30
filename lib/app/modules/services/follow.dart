part of 'community_view.dart';

void openFollow(BuildContext context, Estate estate, {String? focus}) {
  if (!estate.canSeeDues) return;
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _Follow(estate, focus ?? '')));
}

const _caseKinds = {
  'difference': 'Selisih bank',
  'closing': 'Hambatan tutup buku',
  'manual': 'Tugas manual',
  'bill': 'Tagihan terbuka',
  'arrears': 'Tunggakan',
  'verify': 'Verifikasi pembayaran',
  'balance': 'Saldo warga',
  'house': 'Rumah tanpa pembayar'
};
const _caseStates = {
  'open': 'Terbuka',
  'working': 'Dikerjakan',
  'waiting': 'Menunggu',
  'done': 'Selesai'
};
const _caseActions = {
  'create': 'Buat tugas',
  'assign': 'Atur penugasan',
  'start': 'Kerjakan',
  'wait': 'Tandai menunggu',
  'comment': 'Tambah catatan',
  'finish': 'Selesaikan',
  'reopen': 'Buka kembali',
  'request': 'Ajukan pengembalian',
  'approve': 'Setujui pengembalian',
  'reject': 'Batalkan pengajuan',
  'pay': 'Catat pengembalian'
};
String _caseLabel(String action, RowData t) =>
    action == 'finish' && t['source'] == 'house'
        ? 'Konfirmasi rumah kosong'
        : _caseActions[action]!;
String _caseStaff(RowData b, String? id) {
  for (final u in b['staff']) {
    if (u['id'] == id) return u['name'];
  }
  return 'Pengurus sebelumnya';
}

String _caseStatus(RowData t) {
  if (t['state'] == 'done' && t['source'] == 'house' && t['present'] == true) {
    return 'Dikonfirmasi kosong';
  }
  if (t['escalated'] == true) return 'Dieskalasi';
  return _caseStates[t['state']]!;
}

class _Follow extends StatefulWidget {
  const _Follow(this.estate, this.focus);
  final Estate estate;
  final String focus;
  @override
  State<_Follow> createState() => _FollowState();
}

class _FollowState extends State<_Follow> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> sub;
  Estate get estate => widget.estate;
  bool get owner => estate.role == 'owner';
  bool get write => owner || estate.duty == 'treasurer';
  String get path => '${estatePath(estate.id)}/management/finance/follow';
  late Future<RowData> future = service.client.get(path);
  late String filter = switch (widget.focus) {
    'follow_late' => 'late',
    'follow_open' => 'ontime',
    _ => 'active'
  };
  late final String id =
      widget.focus.startsWith('follow:') ? widget.focus.substring(7) : '';
  String kind = '', person = '', term = '';
  final search = TextEditingController();
  final cursors = <int>[];
  late Future<List<RowData>> history = events();
  Future<List<RowData>> events() => service.client.rows(
      '$path/${segment(id)}/history${cursors.isEmpty ? "" : "?before=${cursors.last}"}');
  void reload() {
    if (!mounted) return;
    setState(() {
      future = service.client.get(path);
      if (id.isNotEmpty) {
        cursors.clear();
        history = events();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (['access', 'members', 'houses', 'finance', 'dues', 'desk']
          .any((v) => e.affects(v, estate.id))) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    search.dispose();
    super.dispose();
  }

  List<String> actions(RowData b, RowData t) {
    if (!write) return [];
    final canFinish =
        t['source'] == 'manual' || (t['source'] == 'house' && owner);
    if (t['state'] == 'done') {
      return canFinish && t['present'] == true ? ['reopen'] : [];
    }
    return [
      if (t['source'] == 'balance' && b['me'] != t['object']) ...[
        if (t['refund'] == null) 'request',
        if (t['refund'] == 'requested' && t['requested_by'] != b['me'])
          'approve',
        if (t['refund'] == 'approved') 'pay',
        if (t['refund'] == 'requested' ||
            (t['refund'] == 'approved' &&
                (owner || t['approved_by'] == b['me'])))
          'reject',
      ],
      if (t['state'] != 'working') 'start',
      if (t['state'] != 'waiting') 'wait',
      'comment',
      'assign',
      if (canFinish) 'finish'
    ];
  }

  Future<void> edit(RowData b, RowData t, String action) async {
    final assigning = ['create', 'assign', 'reopen'].contains(action);
    final today = b['today'] as String;
    final due = t['deadline'] as String? ?? today;
    final choices = <String, String>{
      for (final u in b['staff'])
        if (u['duty'] != 'auditor')
          u['id']:
              '${u["name"]} · ${u["duty"] == "owner" ? "Pemilik" : "Bendahara"}'
    };
    String actor = choices.containsKey(t['assignee']) ? t['assignee'] : b['me'];
    String priority = t['priority'] ?? 'normal';
    String? proof;
    final key = const Uuid().v4();
    final ok = await editEntry(context,
        title: _caseLabel(action, t),
        submit: action == 'create' ? 'Simpan tugas' : 'Konfirmasi',
        fields: [
          if (action == 'create')
            const EntryField('Judul tugas', maxLength: 120),
          if (assigning)
            EntryField('Tenggat tugas (WIB)',
                date: true,
                past: true,
                value: due.compareTo(today) < 0 ? today : due,
                validate: (v) => v.compareTo(today) < 0
                    ? 'Pilih hari ini atau setelahnya.'
                    : null),
          if (action == 'request')
            EntryField('Nominal pengembalian (Rp)',
                value: t['amount'].toString(), validate: (v) {
              final n = int.tryParse(v);
              return n == null || n < 1 || n > t['amount']
                  ? 'Periksa nominal dan saldo.'
                  : null;
            }),
          if (action == 'pay')
            const EntryField('Referensi transfer', maxLength: 80),
          const EntryField('Catatan tindak lanjut', maxLength: 500, lines: 3)
        ],
        extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (t['title'] != null)
            Text(t['title'],
                style: const TextStyle(fontWeight: FontWeight.bold)),
          if (assigning) ...[
            DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: actor,
                decoration:
                    const InputDecoration(labelText: 'Penanggung jawab'),
                items: [
                  for (final u in choices.entries)
                    DropdownMenuItem(
                        value: u.key,
                        child: Text(u.value, overflow: TextOverflow.ellipsis))
                ],
                onChanged: (v) {
                  if (v != null) actor = v;
                }),
            DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: priority,
                decoration: const InputDecoration(labelText: 'Prioritas'),
                items: const [
                  DropdownMenuItem(value: 'normal', child: Text('Normal')),
                  DropdownMenuItem(value: 'high', child: Text('Tinggi'))
                ],
                onChanged: (v) {
                  if (v != null) priority = v;
                }),
          ],
          if (action == 'request')
            const Text(
                'Saldo akan dicadangkan sampai dibatalkan atau dibayarkan. Perlu persetujuan pengurus lain.'),
          if (['approve', 'reject', 'pay'].contains(action))
            Text(
                'Pengajuan ${_rupiah.format(t["held"])} oleh ${_caseStaff(b, t["requested_by"])}. ${action == "reject" ? "Saldo akan tersedia kembali." : "Transfer dilakukan di luar aplikasi."}'),
          if (action == 'pay')
            const Text(
                'Catat setelah transfer berhasil. Saldo warga dan kas akan berkurang.'),
          if (['comment', 'finish', 'pay'].contains(action))
            TransferPicker(
                update: (v) => proof = v,
                label: action == 'pay' ? 'bukti transfer' : 'bukti (opsional)'),
        ]), save: (fields) async {
      if (action == 'pay' && proof == null) {
        throw const ApiError('Lampirkan bukti transfer.');
      }
      await service.client.post(path, {
        'action': action,
        'version': t['version'] ?? 0,
        'note': fields.last,
        if (action == 'create') ...{
          'request_id': key,
          'title': fields.first
        } else ...{
          'id': t['id'],
          'stamp': t['stamp']
        },
        if (assigning) ...{
          'assignee': actor,
          'priority': priority,
          'deadline': fields[fields.length - 2]
        },
        if (action == 'request') 'amount': int.parse(fields.first),
        if (action == 'pay') 'reference': fields.first,
        if (proof != null) 'proof': proof,
      });
    });
    if (!ok || !mounted) return;
    if (action == 'create') {
      filter = 'active';
      term = '';
      person = '';
      kind = '';
      search.clear();
    }
    reload();
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tindak lanjut tersimpan.')));
  }

  Future<void> showProof(int seq) async {
    try {
      final bytes = await service.client
          .request('GET', '$path/proof/$seq/image') as Uint8List;
      if (mounted && context.isCurrentRoute) {
        await showDialog<void>(
            context: context,
            builder: (_) =>
                Dialog(child: InteractiveViewer(child: Image.memory(bytes))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
  }

  Widget chooser(String label, String value, Map<String, String> options,
          ValueChanged<String> update) =>
      DropdownButtonFormField<String>(
          key: ValueKey('$label:$value'),
          isExpanded: true,
          initialValue: options.containsKey(value) ? value : '',
          decoration: InputDecoration(labelText: label),
          items: [
            for (final v in options.entries)
              DropdownMenuItem(
                  value: v.key,
                  child: Text(v.value, overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) {
            if (v != null) setState(() => update(v));
          });
  Widget queue(RowData b, List<RowData> rows) {
    final active = rows.where((t) => t['state'] != 'done');
    bool late(RowData t) =>
        t['state'] != 'done' &&
        (t['deadline'] as String).compareTo(b['today']) < 0;
    int amount(String k) => active
        .where((t) => t['kind'] == k)
        .fold<int>(0, (v, t) => v + (t['amount'] as int));
    final members = <String, String>{
      '': 'Semua pengurus',
      for (final u in b['staff'])
        if (u['duty'] != 'auditor') u['id']: u['name']
    };
    final filtered = rows.where((t) {
      if (kind.isNotEmpty && t['kind'] != kind) return false;
      if (person.isNotEmpty &&
          members.containsKey(person) &&
          t['assignee'] != person) {
        return false;
      }
      if (!'${t["title"]} ${_caseStaff(b, t["assignee"])} ${t["last"] ?? ""}'
          .toLowerCase()
          .contains(term)) {
        return false;
      }
      return switch (filter) {
        'active' => t['state'] != 'done',
        'late' => late(t),
        'ontime' => t['state'] != 'done' && !late(t),
        'escalated' => t['escalated'] == true,
        'refund' => t['refund'] != null,
        'all' => true,
        _ => t['state'] == filter
      };
    }).toList();
    return ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: filtered.length + 1,
        itemBuilder: (ctx, index) {
          if (index == 0) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                      icon: const Icon(Icons.event_note),
                      onPressed: () => openDesk(context, estate, 'meeting'),
                      label: const Text('Tindak lanjut keputusan rapat')),
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    '${active.length} aktif · ${rows.length - active.length} selesai · ${active.where(late).length} terlambat',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Text(
                                    'Tunggakan · ${_rupiah.format(amount("arrears"))}'),
                                Text(
                                    'Verifikasi · ${_rupiah.format(amount("verify"))}'),
                                Text(
                                    'Saldo warga · ${_rupiah.format(amount("balance"))}'),
                                Text(
                                    'Dicadangkan · ${_rupiah.format(active.fold<int>(0, (v, t) => v + (t["held"] as int)))}'),
                                const SizedBox(height: 8),
                                const Text(
                                    'Pengingat sehari sebelum dan saat tenggat (WIB). Tugas terlambat diteruskan ke pemilik.'),
                              ]))),
                  if (write)
                    FilledButton.icon(
                        onPressed: () => edit(b, {}, 'create'),
                        icon: const Icon(Icons.add),
                        label: const Text('Buat tugas')),
                  TextField(
                      controller: search,
                      decoration: const InputDecoration(
                          labelText: 'Cari tugas',
                          prefixIcon: Icon(Icons.search)),
                      onChanged: (v) =>
                          setState(() => term = v.trim().toLowerCase())),
                  chooser('Jenis tugas', kind,
                      {'': 'Semua jenis', ..._caseKinds}, (v) => kind = v),
                  chooser(
                      'Status tugas',
                      filter,
                      {
                        'active': 'Semua tugas aktif',
                        'late': 'Lewat tenggat',
                        'ontime': 'Dalam tenggat',
                        'escalated': 'Dieskalasi',
                        'refund': 'Proses pengembalian',
                        ..._caseStates,
                        'all': 'Semua status'
                      },
                      (v) => filter = v),
                  chooser(
                      'Penanggung jawab', person, members, (v) => person = v),
                  const SizedBox(height: 12),
                  Text(filtered.isEmpty
                      ? 'Tidak ada tugas dalam pilihan ini.'
                      : '${filtered.length} tugas')
                ]);
          }
          final t = filtered[index - 1];
          return Card(
              child: ListTile(
                  title: Text(t['title']),
                  subtitle: Text([
                    '${_caseKinds[t["kind"]]} · ${_caseStatus(t)}',
                    if (t['amount'] > 0) _rupiah.format(t['amount']),
                    '${_caseStaff(b, t["assignee"])} · ${t["deadline"]}${t["priority"] == "high" ? " · Tinggi" : ""}',
                    if (t['refund'] != null)
                      t['refund'] == 'approved'
                          ? 'Siap dicatat'
                          : 'Perlu persetujuan',
                  ].join('\n')),
                  trailing: Icon(late(t) ? Icons.alarm : Icons.chevron_right,
                      color: late(t) ? Colors.red.shade800 : null),
                  onTap: () =>
                      openFollow(context, estate, focus: 'follow:${t["id"]}')));
        });
  }

  Widget timeline() => RemoteSection<List<RowData>>(
      future: history,
      retry: reload,
      builder: (entries) =>
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (entries.isEmpty) const Text('Belum ada catatan tersimpan.'),
            for (final v in entries)
              Card(
                  child: ListTile(
                      title: Text(v['event']),
                      subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${v["actor"]} · ${DateFormat("dd/MM/yyyy HH:mm").format(DateTime.fromMillisecondsSinceEpoch(v["at"] * 1000, isUtc: true).add(const Duration(hours: 7)))} WIB'),
                            if (v['note'] != '') Text(v['note']),
                            Text(
                                '${_caseStates[v["state"]]} · ${v["assignee"]} · ${v["deadline"]} · ${v["priority"] == "high" ? "Tinggi" : "Normal"}'),
                            if (v['amount'] > 0)
                              Text(_rupiah.format(v['amount'])),
                            if (v['proof'] == true)
                              TextButton(
                                  onPressed: () => showProof(v['id']),
                                  child: const Text('Lihat bukti'))
                          ]))),
            Wrap(children: [
              if (cursors.isNotEmpty)
                TextButton(
                    onPressed: () => setState(() {
                          cursors.removeLast();
                          history = events();
                        }),
                    child: const Text('Lebih baru')),
              if (entries.length == 20)
                TextButton(
                    onPressed: () => setState(() {
                          cursors.add(entries.last['id']);
                          history = events();
                        }),
                    child: const Text('Lebih lama'))
            ])
          ]));
  Widget details(RowData b, RowData t) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        Text('${_caseKinds[t["kind"]]} · ${_caseStatus(t)}'),
        Text(t['title'], style: Theme.of(context).textTheme.titleLarge),
        Text(
            '${_caseStaff(b, t["assignee"])} · ${t["priority"] == "high" ? "Tinggi" : "Normal"} · Tenggat ${t["deadline"]} WIB'),
        if (t['amount'] > 0) Text(_rupiah.format(t['amount'])),
        if (t['source'] == 'book' && t['original_day'] != null)
          OutlinedButton(
              onPressed: () => openBook(context, estate,
                  initial: t['original_day'].substring(0, 7),
                  bank: t['object'].startsWith('book:bank:')
                      ? t['object'].substring(10)
                      : null),
              child: Text(
                  'Buka rekonsiliasi ${t["original_day"].substring(0, 7)}'))
        else if (t['original_day'] != '')
          Text('Jatuh tempo tagihan ${t["original_day"]}'),
        if (t['plan'] != null) Text('Rencana saat serah terima · ${t["plan"]}'),
        if (t['refund'] != null)
          Text(
              '${_rupiah.format(t["held"])} dicadangkan atas pengajuan ${_caseStaff(b, t["requested_by"])}. ${t["approved_by"] == null ? "Menunggu persetujuan pengurus lain." : "Disetujui oleh ${_caseStaff(b, t["approved_by"])}."}'),
        if (t['source'] == 'balance' &&
            t['state'] != 'done' &&
            t['refund'] == null &&
            _transferRows(b['staff'])
                    .where(
                        (u) => u['id'] != t['object'] && u['duty'] != 'auditor')
                    .length <
                2)
          const Text(
              'Pengembalian memerlukan dua pengurus berbeda di luar penerima. Periksa penugasan bendahara.'),
        if (t['source'] == 'due')
          OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => _ManagementList(
                          estate: estate, topic: 'dues', record: t['object']))),
              child: const Text('Lihat tagihan')),
        if (t['receipt'] != null)
          TextButton(
              onPressed: () => saveReceipt(context, service.client, estate.id,
                  {'id': t['object'], 'receipt_no': t['receipt']}),
              child: const Text('Simpan kuitansi PDF')),
        if (owner && t['source'] == 'house')
          OutlinedButton(
              onPressed: () => openHandovers(context, estate),
              child: const Text('Kelola penghuni')),
        if (owner && t['source'] == 'balance')
          OutlinedButton(
              onPressed: () => openDesk(context, estate, 'balance'),
              child: const Text('Kelola saldo dan cicilan')),
        Wrap(spacing: 8, children: [
          for (final a in actions(b, t))
            OutlinedButton(
                onPressed: () => edit(b, t, a), child: Text(_caseLabel(a, t)))
        ]),
        const Divider(),
        const Text('Riwayat tindak lanjut',
            style: TextStyle(fontWeight: FontWeight.bold)),
        timeline()
      ]);
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(id.isEmpty ? 'Pusat tindak lanjut' : 'Rincian tugas'),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: reload)
          ]),
      body: SafeArea(
          child: RemoteSection<RowData>(
              future: future,
              retry: reload,
              builder: (b) {
                final rows = _transferRows(b['rows']);
                if (id.isEmpty) return queue(b, rows);
                for (final t in rows) {
                  if (t['id'] == id) return details(b, t);
                }
                return const Center(child: Text('Tugas tidak ditemukan.'));
              })));
}
