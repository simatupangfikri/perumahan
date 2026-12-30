import 'dart:async';
import 'storage.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../../widgets/archive_history.dart';
import '../../../../widgets/entry_form.dart';
import '../../../../widgets/remote_section.dart';
import '../../../data/resident_service.dart';
import '../../gate/cases.dart';

bool canReviewVideo(Estate estate) =>
    estate.role == 'owner' ||
    (estate.role == 'security' && estate.duty == 'coordinator');

void openRecordings(BuildContext context, Estate estate, [String source = '']) {
  if (!canReviewVideo(estate)) return;
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _VideoScreen(estate, source)));
}

class VideoButton extends StatelessWidget {
  const VideoButton({super.key, required this.estate, this.source = ''});
  final Estate estate;
  final String source;
  @override
  Widget build(BuildContext context) {
    if (!canReviewVideo(estate)) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
        onPressed: () => openRecordings(context, estate, source),
        icon: const Icon(Icons.video_library_outlined),
        label: Text(source == '' ? 'Rekaman & arsip' : 'Rekaman CCTV'));
  }
}

const _actions = {
  'open': 'Putar arsip',
  'archive': 'Arsipkan klip',
  'import': 'Impor MP4',
  'link': 'Ubah tautan',
  'close': 'Selesaikan',
  'reopen': 'Buka kembali',
  'search': 'Pencarian',
  'play': 'Putar dari Frigate',
  'remove': 'Hapus klip'
};
List<RowData> _rows(dynamic v) => (v as List).cast<RowData>();
DateTime _wib(int value) =>
    DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true)
        .add(const Duration(hours: 7));
String _time(int seconds) =>
    DateFormat('dd/MM/yyyy HH:mm:ss').format(_wib(seconds));
String _range(RowData r) => "${_time(r['start'])} – ${_time(r['end'])} WIB";
String _label(RowData r) =>
    "${r['label']} · ${r['location']} · ${_time(r['at'])}";

class _VideoScreen extends StatefulWidget {
  const _VideoScreen(this.estate, this.source);
  final Estate estate;
  final String source;
  @override
  State<_VideoScreen> createState() => _VideoState();
}

class _VideoState extends State<_VideoScreen> {
  final service = Get.find<ResidentService>();
  late final path = '${estatePath(widget.estate.id)}/recordings';
  late final StreamSubscription<Changes> sub;
  late Future<RowData> board = load();
  late String source = widget.source;
  final purpose = TextEditingController();

  String camera = '', tab = 'Cari rekaman';
  bool busy = false;
  int? from;
  int minutes = 10;
  List<RowData>? clips;
  String message = '';
  Future<RowData> load() => service.client
      .get('$path?compact=1&source=${Uri.encodeQueryComponent(source)}');
  void reload() {
    if (mounted) {
      setState(() {
        board = load();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (['cameras', 'reports', 'emergencies', 'shifts', 'members', 'access']
          .any((t) => e.affects(t, widget.estate.id))) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();

    purpose.dispose();
    super.dispose();
  }

  void reset() {
    clips = null;
    message = '';
  }

  void setTab(String v) {
    setState(() {
      tab = v;

      message = '';
    });
  }

  Future<void> run(RowData body) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      message = '';
      if (body['action'] == 'search') {
        clips = null;
      }
    });
    try {
      final reply = await service.client.request('POST', path, body);
      if (!mounted) {
        return;
      }
      if (reply is Uint8List) {
        if (ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        await const MethodChannel('perumahan/documents')
            .invokeMethod<void>('playClip', reply);
        reload();
      } else {
        clips = _rows(reply);
      }
    } on ApiError catch (e) {
      message = e.message;
    } on PlatformException {
      message = 'Pemutar tidak dapat membuka klip.';
    } catch (_) {
      message = 'Periksa koneksi atau dukungan pemutar video.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> updateEvent(
      String action, RowData v, List<RowData> sources, String cameraId) async {
    final archive = action == 'archive';
    sources = [...sources];
    String target = archive ? source : v['source'];
    final ok = await editEntry(context,
        title: _actions[action]!,
        submit: 'Simpan',
        fields: [
          if (archive) const EntryField('Judul kejadian', maxLength: 150),
          EntryField(
              archive
                  ? 'Catatan kejadian'
                  : action == 'close'
                      ? 'Hasil tindak lanjut'
                      : 'Alasan tindakan',
              lines: 3,
              maxLength: 500)
        ],
        extra:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!archive) Text(v['title']),
          Text(_range(v)),
          if (action == 'close') const Text('Status laporan asal tetap sama.'),
          if (action == 'link' || archive)
            StatefulBuilder(
                builder: (ctx, change) => Column(children: [
                      DropdownButtonFormField<String>(
                          key: ValueKey(target),
                          initialValue: target,
                          isExpanded: true,
                          decoration: const InputDecoration(
                              labelText: 'Tautan kejadian'),
                          items: [
                            const DropdownMenuItem(
                                value: '', child: Text('Kejadian mandiri')),
                            if (target.isNotEmpty &&
                                !sources.any((s) => s['id'] == target))
                              DropdownMenuItem(
                                  value: target,
                                  child: Text(
                                      v['source_label'] ?? 'Rujukan lama',
                                      overflow: TextOverflow.ellipsis)),
                            for (final s in sources)
                              DropdownMenuItem(
                                  value: s['id'],
                                  child: Text(_label(s),
                                      overflow: TextOverflow.ellipsis))
                          ],
                          onChanged: (v) => change(() => target = v ?? '')),
                      TextButton(
                          onPressed: () async {
                            final s = await findSource();
                            if (ctx.mounted && s != null) {
                              change(() {
                                target = s['id'];
                                if (!sources.any((r) => r['id'] == target)) {
                                  sources.add(s);
                                }
                              });
                            }
                          },
                          child: const Text('Telusuri semua rujukan'))
                    ]))
        ]), save: (values) async {
      await service.client.post(path, {
        'action': action,
        'note': values.last,
        if (archive) ...{
          'camera': cameraId,
          'start': v['start'],
          'end': v['end'],
          'title': values.first
        } else ...{
          'id': v['id'],
          'version': v['version']
        },
        if (archive || action == 'link') 'source': target
      });
    });
    if (ok && mounted) {
      setTab('Arsip kejadian');
      source = target;
      reset();
      reload();
    }
  }

  Future<RowData?> findSource() =>
      Navigator.of(context).push<RowData>(MaterialPageRoute(
          builder: (ctx) => Scaffold(
              appBar: AppBar(title: const Text('Rujukan keamanan')),
              body: SafeArea(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ArchiveHistory(
                          api: service.client,
                          estate: widget.estate.id,
                          kind: 'sources',
                          render: (s) => ListTile(
                              title: Text(_label(s)),
                              onTap: () => ctx.popIfCurrent(s))))))));
  Future<void> chooseStart(int start, int now) async {
    final initial = _wib(start);
    final day = await showDatePicker(
        context: context,
        firstDate: DateTime(1970),
        lastDate: _wib(now),
        initialDate: initial);
    if (day == null || !mounted || !context.isCurrentRoute) {
      return;
    }
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time != null && mounted) {
      setState(() {
        from =
            DateTime.utc(day.year, day.month, day.day, time.hour, time.minute)
                    .subtract(const Duration(hours: 7))
                    .millisecondsSinceEpoch ~/
                1000;
        reset();
      });
    }
  }

  Widget select(String label, String value, Map<String, String> options,
      ValueChanged<String> change) {
    return DropdownButtonFormField<String>(
        key: ValueKey('$label:$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final v in options.entries)
            DropdownMenuItem(
                value: v.key,
                child: Text(v.value, overflow: TextOverflow.ellipsis))
        ],
        onChanged: busy
            ? null
            : (v) {
                if (v != null) {
                  setState(() => change(v));
                }
              });
  }

  Widget button(String title, VoidCallback press) =>
      OutlinedButton(onPressed: busy ? null : press, child: Text(title));
  Widget card(List<Widget> body) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: body)));

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Rekaman CCTV'), actions: [
        IconButton(onPressed: reload, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RemoteSection(
                  future: board, retry: reload, builder: panel))));

  Widget panel(RowData data) {
    final owner = data['owner'] == true;
    final sources = _rows(data['sources']);
    final lookup = <String, String>{
      '': 'Semua kejadian',
      for (final s in sources) s['id']: _label(s)
    };
    final contextSource = sources.where((v) => v['id'] == source).firstOrNull;
    final cameras = _rows(data['cameras']).where((v) => v['nvr'] == true);
    final cameraId = cameras.any((v) => v['id'] == camera)
        ? camera
        : cameras.firstOrNull?['id'] as String? ?? '';
    final now = data['now'] as int;
    final start = from ??
        (contextSource == null
            ? now - 600
            : (contextSource['at'] as int) - 300);
    final end = (start + minutes * 60).clamp(0, now);
    final notes = purpose.text.trim().isNotEmpty
        ? purpose.text.trim()
        : contextSource == null
            ? ''
            : "Pemeriksaan ${contextSource['label']}";
    final search = {'source': source, 'camera': cameraId, 'note': notes};
    final incident = tab == 'Arsip kejadian';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (owner)
        OutlinedButton.icon(
            onPressed: () => openStorage(context, widget.estate),
            icon: const Icon(Icons.storage_outlined),
            label: const Text('Penyimpanan dan retensi')),
      Text(widget.estate.name, style: Theme.of(context).textTheme.titleMedium),
      const Text('Waktu Indonesia Barat · Akses dicatat'),
      select(
          'Rujukan keamanan', lookup.containsKey(source) ? source : '', lookup,
          (id) {
        source = id;
        from = null;
        purpose.clear();
        minutes = 10;
        reset();
      }),
      button('Telusuri semua rujukan', () async {
        final s = await findSource();
        if (s != null && mounted) {
          source = s['id'];
          from = null;
          minutes = 10;
          purpose.clear();
          reset();
          reload();
        }
      }),
      if (contextSource != null) Text(_label(contextSource)),
      if (!lookup.containsKey(source))
        const Text('Rujukan tidak tersedia. Pilih rujukan lain.'),
      const SizedBox(height: 12),
      Wrap(spacing: 6, children: [
        for (final t in [
          'Cari rekaman',
          'Arsip kejadian',
          if (owner) 'Riwayat akses'
        ])
          ChoiceChip(
              label: Text(t),
              selected: tab == t,
              onSelected: busy ? null : (_) => setTab(t))
      ]),
      if (busy) const LinearProgressIndicator(),
      if (message.isNotEmpty)
        Text(message,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (tab == 'Cari rekaman') ...[
        if (cameras.isEmpty)
          const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Text(
                  'Belum ada kamera Frigate aktif. Periksa arsip atau impor klip MP4 dari web.'))
        else ...[
          select('Kamera sumber', cameraId, {
            for (final v in cameras) v['id']: "${v['name']} · ${v['location']}"
          }, (id) {
            camera = id;
            reset();
          }),
          button('Mulai ${_time(start)} WIB', () => chooseStart(start, now)),
          select('Rentang pencarian', '$minutes', {
            for (final n in [1, 5, 10, 30, 60]) '$n': '$n menit'
          }, (s) {
            minutes = int.parse(s);
            reset();
          }),
          Text('Sampai ${_time(end)} WIB'),
          TextField(
              controller: purpose,
              enabled: !busy,
              maxLength: 500,
              onChanged: (_) => setState(reset),
              decoration: InputDecoration(
                  labelText: 'Tujuan pemeriksaan',
                  hintText:
                      contextSource == null ? null : 'Pemeriksaan laporan')),
          FilledButton.icon(
              onPressed: busy
                  ? null
                  : () {
                      if (notes.isEmpty || end <= start) {
                        setState(() {
                          message =
                              'Isi tujuan dan pilih waktu yang sudah lewat.';
                        });
                        return;
                      }
                      run({
                        ...search,
                        'action': 'search',
                        'start': start,
                        'end': end
                      });
                    },
              icon: const Icon(Icons.search),
              label: const Text('Cari di Frigate')),
          if (clips?.isEmpty == true)
            const Text('Tidak ada rekaman untuk waktu ini.'),
          for (final c in clips ?? <RowData>[])
            card([
              Text(_range(c)),
              Wrap(spacing: 6, children: [
                button(
                    'Putar',
                    () => run({
                          ...search,
                          'action': 'play',
                          'start': c['start'],
                          'end': c['end']
                        })),
                button('Arsipkan klip',
                    () => updateEvent('archive', c, sources, cameraId))
              ])
            ])
        ]
      ] else ...[
        if (incident || owner)
          ArchiveHistory(
              key: ValueKey('$tab-$source'),
              api: service.client,
              estate: widget.estate.id,
              kind: incident ? 'incidents' : 'audit',
              source: source,
              cameras: {
                for (final c in _rows(data['cameras'])) c['id']: c['name']
              },
              actions: _actions,
              render: (r) => incident
                  ? card([
                      Text(r['title'],
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(_state(r)),
                      Text(r['name']),
                      Text(_range(r)),
                      Text(r['source'] == ''
                          ? 'Kejadian mandiri'
                          : r['source_label'] ??
                              lookup[r['source']] ??
                              'Rujukan lama'),
                      Text(
                          "${r['author']} · ${r['origin'] == 'import' ? 'Impor MP4' : 'Frigate'}"),
                      Text(r['note']),
                      if (r['result'] != '') Text("Hasil · ${r['result']}"),
                      if (r['removed'] == 0)
                        CaseButton(
                            estate: widget.estate, source: "clip:${r['id']}"),
                      if (r['removed'] == 0)
                        Wrap(spacing: 6, children: [
                          button(
                              'Putar arsip',
                              () => run({
                                    'action': 'open',
                                    'id': r['id'],
                                    'version': r['version']
                                  })),
                          for (final action in [
                            if (r['closed'] == 0) ...[
                              if (owner || r['source'] == '') 'link',
                              'close'
                            ] else if (owner)
                              'reopen'
                          ])
                            button(_actions[action]!,
                                () => updateEvent(action, r, sources, cameraId))
                        ])
                    ])
                  : card([
                      Text("${_actions[r['action']]} · ${r['actor']}"),
                      Text("${_time(r['at'])} WIB · ${r['name']}"),
                      Text(_range(r)),
                      Text(r['note']),
                      if (r['source'] != '')
                        Text(r['source_label'] ??
                            lookup[r['source']] ??
                            'Rujukan lama')
                    ]))
      ]
    ]);
  }

  String _state(RowData r) => r['removed'] != 0
      ? 'Klip dihapus'
      : r['closed'] != 0
          ? 'Selesai'
          : 'Perlu tindak lanjut';
}
