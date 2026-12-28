import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../widgets/entry_form.dart';
import '../../../widgets/remote_section.dart';
import '../../data/resident_service.dart';
import '../../services/auth_service.dart';

void openCases(BuildContext context, Estate estate,
    {String source = '', String id = '', String filter = ''}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          CasesScreen(estate: estate, source: source, id: id, filter: filter)));
}

class CaseButton extends StatelessWidget {
  const CaseButton({super.key, required this.estate, this.source = ''});
  final Estate estate;
  final String source;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
      onPressed: () => openCases(context, estate, source: source),
      icon: const Icon(Icons.shield_outlined),
      label: Text(source.isEmpty ? 'Kasus keamanan' : 'Tautan kasus'));
}

const _states = {
  'open': 'Ditugaskan',
  'working': 'Ditangani',
  'review': 'Perlu verifikasi',
  'closed': 'Selesai'
};
const _priority = {'normal': 'Normal', 'high': 'Tinggi', 'critical': 'Kritis'};
const _actions = {
  'create': 'Buat kasus',
  'assign': 'Atur penugasan',
  'start': 'Mulai penanganan',
  'note': 'Tambah catatan',
  'submit': 'Ajukan hasil',
  'return': 'Kembalikan ke petugas',
  'close': 'Tutup kasus',
  'reopen': 'Buka kembali',
  'share': 'Bagikan perkembangan',
  'link': 'Tautkan sumber',
  'unlink': 'Lepas tautan'
};
const _events = {
  'create': 'Kasus dibuat',
  'assign': 'Penugasan diubah',
  'start': 'Penanganan dimulai',
  'submit': 'Hasil diajukan',
  'return': 'Dikembalikan',
  'note': 'Catatan',
  'close': 'Kasus ditutup',
  'reopen': 'Dibuka kembali',
  'share': 'Dibagikan ke pelapor',
  'link': 'Sumber ditautkan',
  'unlink': 'Tautan dilepas',
  'late': 'Eskalasi',
  'critical': 'Eskalasi kritis',
  'remind': 'Pengingat',
  'inactive': 'Petugas nonaktif'
};
const _offset = Duration(hours: 7);
DateTime _wib(int stamp) =>
    DateTime.fromMillisecondsSinceEpoch(stamp * 1000, isUtc: true).add(_offset);
String _date(int stamp) =>
    "${DateFormat('dd/MM/yyyy HH:mm').format(_wib(stamp))} WIB";
List<RowData> _rows(dynamic v) => (v as List).cast<RowData>();

class CasesScreen extends StatefulWidget {
  const CasesScreen(
      {super.key,
      required this.estate,
      this.source = '',
      this.id = '',
      this.filter = ''});
  final Estate estate;
  final String source, id, filter;
  @override
  State<CasesScreen> createState() => _CasesState();
}

class _CasesState extends State<CasesScreen> {
  final service = Get.find<ResidentService>();
  late final base = estatePath(widget.estate.id);
  late String id = widget.id, exact = widget.source, filter = widget.filter;
  late bool sources = exact.isNotEmpty;
  String query = '', kind = '';
  int page = 1;
  RowData? pending;
  final search = TextEditingController();
  late Future<RowData> data = load();
  late final StreamSubscription<Changes> sub;

  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (['shifts', 'members', 'reports', 'emergencies', 'access', 'cameras']
          .any((t) => e.affects(t, widget.estate.id))) {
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

  Future<RowData> load() async {
    final list = id == '' && !sources;
    final params = Uri(queryParameters: {
      'page': '$page',
      'q': query,
      'state': pending != null ? 'active' : filter
    }).query;
    final board =
        await service.client.get('$base/cases${list ? '?$params' : ''}');
    if (id.isNotEmpty) {
      board['detail'] = await service.client.get('$base/cases/$id');
    }
    if (sources && board['manager'] == true) {
      final q = Uri(queryParameters: {
        'page': '$page',
        'q': query,
        'kind': kind,
        'ref': exact
      }).query;
      board['pool'] = await service.client.get('$base/case-sources?$q');
    }
    return board;
  }

  void reload() {
    if (mounted) {
      setState(() {
        data = load();
      });
    }
  }

  void go({String selected = '', bool pick = false, RowData? link}) {
    id = selected;
    sources = pick;
    pending = link;
    exact = '';
    query = '';
    filter = '';
    kind = '';
    search.clear();
    page = 1;
    reload();
  }

  Future<void> action(String key, RowData board,
      {RowData? item, RowData? source}) async {
    final crew = _rows(board['crew']);
    final schedule = ['create', 'assign', 'return', 'reopen'].contains(key);
    final publish = key == 'share';
    String officer =
        crew.any((c) => c['key'] == item?['assignee']) ? item!['assignee'] : '';
    String priority = item?['priority'] ?? 'normal';
    var due =
        DateTime.now().toUtc().add(_offset).add(const Duration(hours: 24));
    String saved = '';
    final done = await editEntry(context,
        title: _actions[key]!,
        submit: publish ? 'Bagikan' : 'Simpan',
        extra: StatefulBuilder(
            builder: (ctx, update) =>
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (source != null)
                    Text("${source['label']} · ${source['location']}"),
                  if (item != null)
                    Text("#${item['number']} · ${item['title']}"),
                  if (publish)
                    Text(
                        "Akan dikirim ke ${item?['recipients']} pelapor aktif bersama status kasus. Jangan sertakan identitas, bukti atau catatan internal."),
                  if (!publish)
                    const Text(
                        "Judul dan catatan dapat dibaca pengelola, koordinator dan petugas yang ditugaskan."),
                  if (schedule) ...[
                    DropdownButton<String>(
                        isExpanded: true,
                        value: officer,
                        items: [
                          const DropdownMenuItem(
                              value: '', child: Text('Pilih penanggung jawab')),
                          for (final c in crew)
                            DropdownMenuItem<String>(
                                value: c['key'],
                                child: Text(c['label'],
                                    overflow: TextOverflow.ellipsis))
                        ],
                        onChanged: (v) => update(() => officer = v!)),
                    DropdownButton<String>(
                        value: priority,
                        isExpanded: true,
                        items: [
                          for (final p in _priority.entries)
                            DropdownMenuItem(
                                value: p.key,
                                child: Text('Prioritas · ${p.value}'))
                        ],
                        onChanged: (v) => update(() => priority = v!)),
                    TextButton.icon(
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                            "Tenggat · ${DateFormat('dd/MM/yyyy HH:mm').format(due)} WIB"),
                        onPressed: () async {
                          final now = DateTime.now().toUtc().add(_offset);
                          final date = await showDatePicker(
                              context: ctx,
                              initialDate: due,
                              firstDate: now,
                              lastDate: now.add(const Duration(days: 365)));
                          if (date == null || !ctx.mounted) return;
                          final time = await showTimePicker(
                              context: ctx,
                              initialTime: TimeOfDay.fromDateTime(due));
                          if (time != null && ctx.mounted) {
                            update(() => due = DateTime.utc(date.year,
                                date.month, date.day, time.hour, time.minute));
                          }
                        }),
                  ],
                ])),
        fields: [
          if (key == 'create') const EntryField('Judul kasus', maxLength: 140),
          EntryField(
              publish
                  ? 'Ringkasan untuk pelapor'
                  : key == 'submit'
                      ? 'Hasil penanganan'
                      : key == 'close'
                          ? 'Kesimpulan verifikasi'
                          : ['assign', 'return', 'reopen', 'unlink']
                                  .contains(key)
                              ? 'Alasan'
                              : 'Catatan internal',
              optional: ['link', 'start', 'create'].contains(key),
              lines: 3,
              maxLength: 1600),
        ], save: (fields) async {
      final result = await service.client.post('$base/cases', {
        'action': key,
        if (item != null) ...{'id': item['id'], 'version': item['version']},
        if (key == 'create') 'title': fields.first,
        if (source != null) 'ref': source['ref'],
        if (schedule) ...{
          'assignee': officer,
          'priority': priority,
          'due': due.subtract(_offset).millisecondsSinceEpoch ~/ 1000
        },
        'note': fields.last,
      });
      saved = result['id'];
    });
    if (mounted && done) go(selected: saved);
  }

  Future<void> evidence(RowData r) async {
    final ref = r['ref'] as String;
    final video = ref.startsWith('clip:');
    final value = ref.split(':').last;
    try {
      final bytes = (video
          ? await service.client.request('POST', '$base/recordings',
              {'action': 'open', 'version': r['version'], 'id': value})
          : await service.client
              .request('GET', '$base/patrols/$value/image')) as Uint8List;
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (video) {
        await const MethodChannel('perumahan/documents')
            .invokeMethod<void>('playClip', bytes);
      } else {
        await showDialog<void>(
            context: context,
            builder: (context) =>
                Dialog(child: InteractiveViewer(child: Image.memory(bytes))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
  }

  Widget command(String label, VoidCallback onTap) =>
      OutlinedButton(onPressed: onTap, child: Text(label));
  Widget panel(List<Widget> children) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children)));
  Widget caption(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium));
  Widget sourceCard(RowData b, RowData r, {RowData? item}) => panel([
        Text("${r['label']} · ${r['location']}",
            style: const TextStyle(fontWeight: FontWeight.bold)),
        Text("${_date(r['occurred'])} · ${r['status']}"),
        Wrap(spacing: 6, children: [
          if (r['version'] > 0 || r['photo'] == true)
            command(r['photo'] == true ? 'Foto patroli' : 'Putar klip',
                () => evidence(r)),
          if (sources)
            if (r['linked'] != '')
              command('Lihat kasus', () => go(selected: r['linked']))
            else if (item != null)
              command('Tautkan', () => action('link', b, item: item, source: r))
            else ...[
              command('Buat kasus', () => action('create', b, source: r)),
              command('Pilih kasus aktif', () => go(link: r))
            ]
          else if (item?['state'] != 'closed' &&
              _rows(item?['sources']).length > 1)
            command('Lepas tautan',
                () => action('unlink', b, item: item, source: r)),
        ])
      ]);
  List<Widget> summary(RowData r) => [
        caption(r['officer'] == null
            ? r['title']
            : "#${r['number']} · ${r['title']}"),
        Text("${_states[r['state']]} · ${_date(r['updated'])}"),
        if (r['officer'] != null) ...[
          Text("${r['officer']} · ${_priority[r['priority']]}"),
          if (r['state'] != 'closed') Text("Tenggat ${_date(r['due'])}"),
          if (r['state'] != 'closed' &&
              (r['inactive'] == true ||
                  r['level'] != null ||
                  r['due'] * 1000 <= DateTime.now().millisecondsSinceEpoch))
            Text(
                r['inactive'] == true
                    ? 'Perlu petugas pengganti'
                    : 'Perlu perhatian · lewat tenggat',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]
      ];
  List<Widget> detail(RowData b, RowData r) {
    final manager = r['manager'] == true;
    final state = r['state'];
    final active = state != 'closed';
    final actions = [
      if (r['mine'] == true && state == 'open') 'start',
      if (r['mine'] == true && state == 'working') 'submit',
      if (manager && state == 'review') ...['close', 'return'],
      if (active && r['staff'] == true) 'note',
      if (manager && active && state != 'review') 'assign',
      if (manager && !active) 'reopen',
      if (manager && r['recipients'] != null) 'share',
    ];
    return [
      panel([
        ...summary(r),
        Wrap(spacing: 6, children: [
          for (final k in actions)
            command(_actions[k]!, () => action(k, b, item: r)),
          if (manager && active)
            command('Tambah sumber', () => go(selected: id, pick: true)),
        ]),
        if (manager && r['recipients'] != null)
          const Text(
              'Bagikan perkembangan secara terpisah agar pelapor melihat status terbaru.'),
      ]),
      if (manager) ...[
        caption('Sumber dan bukti'),
        for (final s in _rows(r['sources'])) sourceCard(b, s, item: r)
      ],
      caption(r['staff'] == true
          ? 'Kronologi kasus'
          : 'Perkembangan dari pengelola'),
      for (final e in _rows(r['events']).reversed)
        panel([
          Text(
              "${_date(e['stamp'])} · ${_events[e['action']] ?? _states[e['action']] ?? ''}",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          if (e['actor'] != null) Text(e['actor']),
          if (e['note'] != '') Text(e['note']),
        ])
    ];
  }

  List<Widget> listing(RowData b) {
    final pool = sources && b['manager'] == true;
    final rows = pool ? b['pool'] as RowData : b;
    final item = b['detail'] as RowData?;
    final options = pool
        ? {
            '': 'Semua sumber',
            'sos': 'SOS',
            'patrol': 'Temuan patroli',
            'clip': 'Klip CCTV',
            if (b['owner'] == true) 'report': 'Laporan warga'
          }
        : {
            '': 'Semua status',
            'active': 'Aktif',
            if (b['staff'] == true) 'late': 'Perlu perhatian',
            ..._states
          };
    return [
      if (pool)
        caption(item == null
            ? 'Pilih sumber kasus'
            : "Tambah sumber ke #${item['number']}")
      else if (pending != null)
        caption("Pilih kasus aktif untuk ${pending!['label']}")
      else if (b['manager'] == true)
        FilledButton.icon(
            onPressed: () => go(pick: true),
            icon: const Icon(Icons.add),
            label: const Text('Buat atau tautkan kasus'))
      else
        Text(b['staff'] == true
            ? 'Kasus yang ditugaskan kepada Anda.'
            : 'Hanya perkembangan yang dibagikan kepada Anda.'),
      if (exact.isEmpty) ...[
        if (pending == null)
          DropdownButton<String>(
              value: options.containsKey(pool ? kind : filter)
                  ? (pool ? kind : filter)
                  : '',
              isExpanded: true,
              items: [
                for (final opt in options.entries)
                  DropdownMenuItem(value: opt.key, child: Text(opt.value))
              ],
              onChanged: (v) {
                if (pool) {
                  kind = v!;
                } else {
                  filter = v!;
                }
                page = 1;
                reload();
              }),
        TextField(
            controller: search,
            maxLength: 120,
            decoration: InputDecoration(
                counterText: '',
                hintText: pool ? 'Cari sumber atau lokasi' : 'Cari kasus',
                suffixIcon: IconButton(
                    onPressed: runSearch, icon: const Icon(Icons.search))),
            onSubmitted: (_) => runSearch()),
      ],
      if (_rows(rows['items']).isEmpty)
        const Padding(
            padding: EdgeInsets.all(22),
            child: Text('Belum ada data yang sesuai.')),
      for (final v in _rows(rows['items']))
        if (pool)
          sourceCard(b, v, item: item)
        else
          panel([
            ...summary(v),
            pending == null
                ? command('Buka kasus', () => go(selected: v['id']))
                : command('Tautkan ke kasus ini',
                    () => action('link', b, item: v, source: pending))
          ]),
      Wrap(spacing: 6, children: [
        if (page > 1)
          command('Sebelumnya', () {
            page--;
            reload();
          }),
        if (rows['more'] == true)
          command('Berikutnya', () {
            page++;
            reload();
          }),
      ]),
    ];
  }

  void runSearch() {
    page = 1;
    query = search.text.trim();
    reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Kasus keamanan'), actions: [
        IconButton(onPressed: reload, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
        Text(widget.estate.name),
        if (sources || id != '' || pending != null)
          Align(
              alignment: Alignment.centerLeft,
              child: command(
                  sources && id != '' ? 'Kembali ke kasus' : 'Daftar kasus',
                  () => go(selected: sources ? id : ''))),
        RemoteSection<RowData>(
            future: data,
            retry: reload,
            builder: (b) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: id.isNotEmpty && !sources
                    ? detail(b, b['detail'])
                    : listing(b)))
      ])));
}
