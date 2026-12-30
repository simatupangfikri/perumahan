import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../../widgets/entry_form.dart';
import '../../../../widgets/remote_section.dart';
import '../../../data/resident_service.dart';
import '../../../services/auth_service.dart';

void openStorage(BuildContext context, Estate estate) {
  if (estate.role != 'owner') {
    return;
  }
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StorageView(estate: estate)));
}

String _size(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  final power = bytes >= 1073741824
      ? 3
      : bytes >= 1048576
          ? 2
          : 1;
  return "${(bytes / (1 << (10 * power))).toStringAsFixed(2)} ${[
    'B',
    'KiB',
    'MiB',
    'GiB'
  ][power]}";
}

String _time(int stamp) => stamp == 0
    ? 'Belum ada'
    : "${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(stamp * 1000, isUtc: true).add(const Duration(hours: 7)))} WIB";
const _filters = {
  '': 'Semua klip',
  'ready': 'Siap dibersihkan',
  'soon': 'Dalam 7 hari',
  'protected': 'Dilindungi',
  'held': 'Ditahan manual'
};
const _protection = {
  'case': 'Kasus aktif',
  'source': 'Sumber belum selesai',
  'hold': 'Ditahan manual',
  'open': 'Kejadian belum ditutup'
};
const _actions = {
  'hold': 'Tahan bukti',
  'release': 'Lepas penahanan',
  'clean': 'Bersihkan klip',
  'policy': 'Atur masa simpan',
  'auto': 'Pembersihan otomatis',
  'remove': 'Hapus dari arsip'
};
const _pressure = {
  'critical': 'Disk kritis',
  'warning': 'Ruang disk menipis',
  'ok': 'Ruang disk cukup',
  'unknown': 'Disk belum terbaca'
};
List<RowData> _rows(dynamic value) => (value as List).cast<RowData>();

class StorageView extends StatefulWidget {
  const StorageView({super.key, required this.estate});
  final Estate estate;
  @override
  State<StorageView> createState() => _StorageState();
}

class _StorageState extends State<StorageView> {
  final service = Get.find<ResidentService>();
  final search = TextEditingController();
  late final base = estatePath(widget.estate.id);
  late final path = '$base/storage';
  String state = '', term = '';
  int page = 1;
  late final StreamSubscription<Changes> sub;
  late Future<RowData> board = load();
  Future<RowData> load() => service.client.get('$path?${Uri(queryParameters: {
            'state': state,
            'q': term,
            'page': '$page'
          }).query}');
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((event) {
      if (['cameras', 'shifts', 'reports', 'emergencies', 'members', 'access']
          .any((topic) => event.affects(topic, widget.estate.id))) {
        reload();
      }
    });
  }

  void reload() {
    if (mounted) {
      setState(() {
        board = load();
      });
    }
  }

  @override
  void dispose() {
    sub.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> watch(RowData clip) async {
    try {
      final data = await service.client.request('POST', '$base/recordings',
          {'action': 'open', 'id': clip['id'], 'version': clip['version']});
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        await const MethodChannel('perumahan/documents')
            .invokeMethod<void>('playClip', data as Uint8List);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    }
  }

  Future<void> change(RowData b, String action,
      [List<RowData> picks = const []]) async {
    final policy = action == 'policy';
    final clean = action == 'clean';
    bool auto = b['auto'];
    final bytes =
        picks.fold<int>(0, (sum, item) => sum + (item['bytes'] as int));
    final title = _actions[action]!;
    final ok = await editEntryWithContext(context,
        title: title,
        submit: policy
            ? 'Tinjau kebijakan'
            : clean
                ? 'Hapus permanen'
                : 'Simpan',
        fields: [
          if (policy)
            EntryField('Masa simpan (hari)', value: b['days'].toString(),
                validate: (s) {
              final n = int.tryParse(s) ?? 0;
              return n < 1 || n > 3650 ? 'Pilih 1–3650 hari.' : null;
            }),
          const EntryField('Alasan tindakan', lines: 2, maxLength: 500),
          if (clean)
            EntryField('Ketik HAPUS',
                validate: (s) =>
                    s == 'HAPUS' ? null : 'Ketik HAPUS untuk mengonfirmasi.'),
        ],
        extra:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (policy)
            StatefulBuilder(
                builder: (ctx, update) => SwitchListTile(
                    title: const Text('Bersihkan otomatis setiap hari'),
                    subtitle: const Text(
                        'Pemeriksaan pertama 24 jam setelah diaktifkan.'),
                    value: auto,
                    onChanged: (v) => update(() => auto = v))),
          if (clean)
            Text(
                "${picks.length} klip · ${_size(bytes)}. Video tidak dapat dikembalikan dari aplikasi. Metadata dan audit tetap disimpan."),
          if (action == 'release')
            const Text(
                'Setelah dilepas, klip yang memenuhi syarat dapat dihapus pada jadwal berikutnya.'),
          for (final item in picks)
            Text(
                "${item['title']} · ${item['name']} · ${_time(item['start'])}"),
        ]), save: (form, values) async {
      final cmd = <String, dynamic>{
        'action': action,
        'revision': b['revision'],
        'note': values[policy ? 1 : 0]
      };
      if (policy) {
        final days = int.parse(values.first);
        final preview = await service.client.get('$path?days=$days');
        if (!form.mounted || !form.isCurrentRoute) {
          throw const ApiError('Buka ulang pratinjau retensi.');
        }
        final approved = await showDialog<bool>(
            context: form,
            builder: (ctx) => AlertDialog(
                    title: const Text('Pratinjau retensi'),
                    content: SingleChildScrollView(
                        child: Text(
                            "Masa simpan $days hari. Saat ini ${preview['projected']} klip mencapai batas, sebanyak ${_size(preview['projectedBytes'])}.\n\n${auto ? 'Video yang memenuhi syarat akan dihapus permanen setiap hari mulai 24 jam lagi.' : 'Pembersihan otomatis nonaktif.'} Bukti terlindungi dilewati.")),
                    actions: [
                      TextButton(
                          onPressed: () => ctx.popIfCurrent(false),
                          child: const Text('Kembali')),
                      FilledButton(
                          onPressed: () => ctx.popIfCurrent(true),
                          child: Text(auto ? 'Aktifkan otomatis' : 'Terapkan'))
                    ]));
        if (approved != true || !form.mounted || !form.isCurrentRoute) {
          throw const ApiError(
              'Kebijakan belum diubah. Periksa kembali pilihan Anda.');
        }
        cmd.addAll(
            {'days': days, 'auto': auto, if (auto) 'confirm': 'OTOMATIS'});
      } else {
        cmd['picks'] = [
          for (final v in picks) {'id': v['id'], 'version': v['version']}
        ];
        if (clean) {
          cmd['confirm'] = 'HAPUS';
        }
      }
      await service.client.post(path, cmd);
    });
    if (mounted && ok) {
      page = 1;
      reload();
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan retensi tersimpan.')));
    }
  }

  Widget card(List<Widget> body) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: body)));
  Widget title(String text) =>
      Text(text, style: Theme.of(context).textTheme.titleMedium);
  Widget button(String label, VoidCallback press) =>
      OutlinedButton(onPressed: press, child: Text(label));
  void find() {
    term = search.text.trim();
    page = 1;
    reload();
  }

  bool ready(RowData b, RowData v) =>
      v['protection'] == '' && v['expires'] <= b['now'];
  Widget clip(RowData b, RowData v) {
    final held = v['reason'] != '';
    return card([
      title(v['title']),
      Text("${v['name']} · ${_size(v['bytes'])}"),
      Text(_time(v['start'])),
      Text(
          _protection[v['protection']] ??
              (ready(b, v)
                  ? 'Siap dibersihkan'
                  : "Batas simpan ${_time(v['expires'])}"),
          style: const TextStyle(fontWeight: FontWeight.bold)),
      if (held) Text("Ditahan · ${v['reason']}"),
      Wrap(spacing: 6, children: [
        button('Putar klip', () => watch(v)),
        if (held)
          button('Lepas penahanan', () => change(b, 'release', [v]))
        else
          button('Tahan bukti', () => change(b, 'hold', [v])),
        if (ready(b, v))
          button('Bersihkan klip', () => change(b, 'clean', [v])),
      ]),
    ]);
  }

  Widget panel(RowData b) {
    final items = _rows(b['items']);
    final selected = items.where((r) => ready(b, r)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      card([
        title("${b['count']} klip · ${_size(b['bytes'])}"),
        Text(_pressure[b['pressure']] ?? '',
            style: TextStyle(
                color: ['critical', 'warning'].contains(b['pressure'])
                    ? Theme.of(context).colorScheme.error
                    : null)),
        Text("${b['protected']} dilindungi · ${b['holds']} ditahan manual"),
        Text("${b['ready']} siap dibersihkan · ${_size(b['reclaimable'])}"),
        Text("${b['soon']} mencapai batas dalam 7 hari"),
        const Divider(),
        title("Retensi ${b['days']} hari"),
        Text(b['auto']
            ? "Otomatis berikutnya · ${_time(b['next'])}"
            : 'Pembersihan otomatis nonaktif'),
        Text("Terakhir dijalankan · ${_time(b['last'])}"),
        const Text(
            "Retensi dihitung sejak kejadian dan sumber terkait selesai. SQLite memakai ulang ruang kosong. Salinan cadangan dikelola terpisah."),
        button('Atur masa simpan', () => change(b, 'policy')),
      ]),
      TextField(
          controller: search,
          maxLength: 120,
          onSubmitted: (_) => find(),
          decoration: InputDecoration(
              counterText: '',
              hintText: 'Cari judul atau kamera',
              suffixIcon:
                  IconButton(icon: const Icon(Icons.search), onPressed: find))),
      DropdownButton<String>(
          isExpanded: true,
          value: state,
          items: [
            for (final e in _filters.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: (v) {
            state = v!;
            page = 1;
            reload();
          }),
      if (state == 'ready' && selected.isNotEmpty)
        button('Tinjau halaman ini (${selected.length})',
            () => change(b, 'clean', selected)),
      if (items.isEmpty)
        const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Tidak ada klip yang sesuai.')),
      for (final v in items) clip(b, v),
      Wrap(spacing: 6, children: [
        if (page > 1)
          button('Sebelumnya', () {
            page--;
            reload();
          }),
        if (b['more'] == true)
          button('Berikutnya', () {
            page++;
            reload();
          }),
      ]),
      ExpansionTile(title: const Text('Riwayat retensi'), children: [
        if (_rows(b['log']).isEmpty) const Text('Belum ada tindakan.'),
        for (final v in _rows(b['log']))
          ListTile(
              title: Text("${_actions[v['action']]} · ${v['actor']}"),
              subtitle: Text(
                  "${_time(v['stamp'])}\n${v['title']} ${v['note']}${v['bytes'] > 0 ? ' · ${_size(v['bytes'])}' : ''}")),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Penyimpanan'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: reload)
      ]),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(14), children: [
        title(widget.estate.name),
        RemoteSection<RowData>(future: board, retry: reload, builder: panel)
      ])));
}
