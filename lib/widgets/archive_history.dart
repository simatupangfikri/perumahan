import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app/data/resident_service.dart';
import '../app/services/auth_service.dart';

class ArchiveHistory extends StatefulWidget {
  const ArchiveHistory(
      {super.key,
      required this.api,
      required this.estate,
      required this.kind,
      required this.render,
      this.section = '',
      this.source = '',
      this.sections = const {},
      this.cameras = const {},
      this.actions = const {}});
  final GoClient api;
  final String estate, kind, section, source;
  final Map<String, String> sections, cameras, actions;
  final Widget Function(RowData) render;
  @override
  State<ArchiveHistory> createState() => _ArchiveHistoryState();
}

class _ArchiveHistoryState extends State<ArchiveHistory>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  bool get desk => widget.kind == 'desk';
  bool get incident => widget.kind == 'incidents';
  bool get audit => widget.kind == 'audit';
  String get path => '${estatePath(widget.estate)}/history';
  late final storage = widget.api.signedIn
      ? 'history_${widget.api.scope}_${widget.estate}_${widget.kind}_${widget.section}_${widget.source}'
      : null;
  Map<String, String> get defaults => {
        'q': '',
        'from': '',
        'to': '',
        'limit': '20',
        if (desk) ...{'section': widget.section, 'house': ''},
        if (desk || incident) 'status': '',
        if (incident || audit) 'camera': '',
        if (audit) 'action': '',
        if (widget.kind != 'sources') 'actor': ''
      };
  late Map<String, String> active = defaults, draft = {...active};
  final cursor = <String>[];
  final start = GlobalKey();
  Future<RowData>? page;
  bool exporting = false;
  int revision = 0;
  bool get changed => active.keys.any((k) => draft[k] != active[k]);
  bool get invalid =>
      draft['to']!.isNotEmpty && draft['from']!.compareTo(draft['to']!) > 0;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    if (storage != null) {
      try {
        final saved =
            jsonDecode(await widget.api.vault.read(storage!) ?? 'null');
        if (saved is Map &&
            defaults.keys.every((k) => saved[k] is String) &&
            ['10', '20', '50', '100'].contains(saved['limit'])) {
          active = {for (final k in defaults.keys) k: saved[k] as String};
          draft = {...active};
        }
      } catch (_) {}
    }
    if (mounted) refresh();
  }

  String params({bool export = false}) => Uri(queryParameters: {
        'kind': widget.kind,
        if (widget.source != '') 'source': widget.source,
        for (final entry in active.entries)
          if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
        if (!export && cursor.isNotEmpty) 'cursor': cursor.last
      }).query;
  Map<String, String> statuses = {}, historical = {};
  int generation = 0;
  Future<RowData> load(int current) async {
    final result = await widget.api.get('$path?${params()}');
    Map<String, String> options(String key) => {
          for (final entry in (result[key] as List? ?? const []))
            entry['key']: entry['label']
        };
    if (mounted && current == generation) {
      setState(() {
        statuses = options('statuses');
        historical = options('cameras');
      });
    }
    return result;
  }

  void refresh() {
    setState(() {
      historical = {};
      statuses = {};
      page = load(++generation);
    });
  }

  Future<void> apply({bool clear = false}) async {
    if (clear) {
      draft = defaults;
      revision++;
    }
    active = {...draft};
    cursor.clear();
    refresh();
    if (storage != null) {
      try {
        await widget.api.vault
            .write(storage!, clear ? null : jsonEncode(active));
      } catch (_) {}
    }
  }

  void turn(String? next) {
    if (next == null) {
      cursor.clear();
    } else if (next.isEmpty) {
      cursor.removeLast();
    } else {
      cursor.add(next);
    }
    refresh();
    if (start.currentContext != null) {
      Scrollable.ensureVisible(start.currentContext!);
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> save() async {
    setState(() => exporting = true);
    try {
      final bytes = await widget.api
          .request('GET', '$path.xlsx?${params(export: true)}') as Uint8List;
      if (!mounted) return;
      final ok = await const MethodChannel('perumahan/documents')
          .invokeMethod<bool>('saveHistory', {
        'bytes': bytes,
        'number': DateTime.now().millisecondsSinceEpoch
      });
      if (ok == true) notice('Excel tersimpan.');
    } on PlatformException {
      notice('Berkas Excel tidak dapat disimpan.');
    } catch (e) {
      notice(appError(e));
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  void change(String key, String value) => setState(() {
        draft[key] = value;
        if (key == 'section') {
          draft['status'] = '';
          revision++;
        }
      });
  Widget field(String key, String title, {String? example}) => TextFormField(
      key: ValueKey('$revision-$key'),
      initialValue: draft[key],
      onChanged: (v) => change(key, v),
      decoration:
          InputDecoration(labelText: title, hintText: example, counterText: ''),
      maxLength: 200);
  Widget select(String key, String title, Map<String, String> options) =>
      DropdownButtonFormField<String>(
          key: ValueKey('$revision-$key'),
          isExpanded: true,
          initialValue: draft[key],
          decoration: InputDecoration(labelText: title),
          items: [
            for (final option in {
              ...options,
              if (!options.containsKey(draft[key])) draft[key]!: 'Pilihan lama'
            }.entries)
              DropdownMenuItem(
                  value: option.key,
                  child: Text(option.value, overflow: TextOverflow.ellipsis))
          ],
          onChanged: (v) => change(key, v ?? ''));
  Widget date(String k, String label) => OutlinedButton(
      onPressed: () async {
        final value = await showDatePicker(
            context: context,
            firstDate: DateTime(1900),
            lastDate: DateTime(9999, 12, 31),
            initialDate: DateTime.tryParse(draft[k]!) ??
                DateTime.now().toUtc().add(const Duration(hours: 7)));
        if (mounted && value != null) {
          change(k, DateFormat('yyyy-MM-dd').format(value));
        }
      },
      child: Text('$label · ${draft[k] == '' ? 'Semua' : draft[k]}'));
  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (page == null) return const LinearProgressIndicator();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 18),
      Text(
          desk
              ? 'Riwayat layanan'
              : audit
                  ? 'Riwayat akses pengelola'
                  : incident
                      ? 'Arsip CCTV'
                      : 'Daftar rujukan',
          key: start,
          style: Theme.of(context).textTheme.titleMedium),
      field('q', 'Kata kunci', example: 'Judul, nama, atau catatan'),
      ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Filter pencarian'),
          initiallyExpanded:
              active.keys.any((k) => active[k] != defaults[k] && k != 'q'),
          maintainState: true,
          children: [
            if (desk)
              select('section', 'Bagian riwayat',
                  {'': 'Semua layanan', ...widget.sections}),
            if (desk) field('house', 'Rumah', example: 'Blok / nomor'),
            if (desk)
              select('status', 'Status layanan',
                  {'': 'Semua status', ...statuses}),
            if (draft.containsKey('actor'))
              field('actor', audit ? 'Pelaku tindakan' : 'Nama pencatat'),
            if (incident || audit)
              select('camera', 'Kamera arsip',
                  {'': 'Semua kamera', ...historical, ...widget.cameras}),
            if (incident)
              select('status', 'Status kejadian', {
                '': 'Semua status',
                'new': 'Perlu tindak lanjut',
                'closed': 'Selesai',
                'removed': 'Klip dihapus'
              }),
            if (audit)
              select('action', 'Jenis tindakan',
                  {'': 'Semua tindakan', ...widget.actions}),
            date('from', 'Dari (WIB)'),
            date('to', 'Sampai (WIB)'),
            select('limit', 'Baris per halaman', {
              for (final n in [10, 20, 50, 100]) '$n': '$n'
            })
          ]),
      if (invalid)
        const Text('Tanggal akhir harus sama atau setelah tanggal awal.'),
      Wrap(spacing: 6, children: [
        FilledButton(
            onPressed: invalid ? null : () => apply(),
            child: const Text('Terapkan filter')),
        TextButton(
            onPressed: () => apply(clear: true),
            child: const Text('Hapus filter')),
        if (cursor.isNotEmpty)
          TextButton(
              onPressed: () => turn(null), child: const Text('Kembali ke awal'))
      ]),
      FutureBuilder<RowData>(
          future: page,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (s.hasError) {
              return Column(children: [
                Text(appError(s.error!)),
                TextButton(onPressed: refresh, child: const Text('Coba lagi'))
              ]);
            }
            final data = s.data!;
            final rows = (data['items'] as List).cast<RowData>();
            final next = data['next'] as String;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      "${data['total']} hasil · Halaman ${cursor.length + 1}${incident ? ' · ${data["pending"]} perlu ditindaklanjuti' : ''}"),
                  OutlinedButton.icon(
                      onPressed: exporting || changed || data['total'] == 0
                          ? null
                          : save,
                      icon: const Icon(Icons.file_download_outlined),
                      label: Text(
                          exporting ? 'Menyiapkan Excel…' : 'Ekspor Excel')),
                  Text(
                      changed
                          ? 'Terapkan perubahan untuk memperbarui hasil dan ekspor.'
                          : 'Excel mencakup semua halaman sesuai filter aktif.',
                      style: Theme.of(context).textTheme.bodySmall),
                  if (rows.isEmpty)
                    const Text('Tidak ada catatan yang sesuai di halaman ini.'),
                  for (final r in rows) widget.render(r),
                  Wrap(spacing: 6, children: [
                    if (cursor.isNotEmpty)
                      OutlinedButton(
                          onPressed: changed ? null : () => turn(''),
                          child: const Text('Sebelumnya')),
                    if (next.isNotEmpty)
                      OutlinedButton(
                          onPressed: changed ? null : () => turn(next),
                          child: const Text('Berikutnya'))
                  ])
                ]);
          })
    ]);
  }
}
