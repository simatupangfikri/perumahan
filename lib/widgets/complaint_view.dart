import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/data/complaint_service.dart';
import '../app/data/resident_service.dart';
import 'entry_form.dart';
import 'finance_view.dart';
import 'remote_section.dart';
import 'route_guard.dart';

String _time(int seconds) =>
    DateFormat("dd/MM/yyyy HH.mm 'WIB'").format(
      DateTime.fromMillisecondsSinceEpoch(
        seconds * 1000,
        isUtc: true,
      ).add(const Duration(hours: 7)),
    );

bool matchesReport(RowData row, String filter) => switch (filter) {
  'Semua' => true,
  'Dieskalasikan' => row['status'] != 'Selesai' && (row['escalated'] ?? 0) > 0,
  'Diajukan ulang' => (row['cycle'] ?? 1) > 1,
  'Belum dinilai' => row['status'] == 'Selesai' && (row['stars'] ?? 0) == 0,
  _ => row['status'] == filter,
};

class ReportDeadline extends StatelessWidget {
  const ReportDeadline({super.key, required this.row});
  final RowData row;
  @override
  Widget build(BuildContext context) {
    final lateReport = (row['escalated'] ?? 0) > 0;
    return Text(
      "${lateReport ? 'Dieskalasikan · ' : ''}Tenggat laporan · ${_time(row['deadline'])}",
      style: TextStyle(
        color: lateReport ? Theme.of(context).colorScheme.error : null,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class ReportSummary extends StatelessWidget {
  const ReportSummary({super.key, required this.row});
  final RowData row;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (row['status'] != 'Selesai') ReportDeadline(row: row),
        Text(
          [
            "Penanganan ke-${row['cycle']}",
            if ((row['photos'] ?? 0) > 0) "${row['photos']} foto",
            if ((row['stars'] ?? 0) > 0)
              "★ ${row['stars']}/5"
            else if (row['status'] == 'Selesai')
              'Belum dinilai',
            'Lihat detail',
          ].join(' · '),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _ServicePage<T> extends StatefulWidget {
  const _ServicePage({
    required this.api,
    required this.title,
    required this.load,
    required this.content,
  });
  final ComplaintService api;
  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(BuildContext, T, VoidCallback) content;
  @override
  State<_ServicePage<T>> createState() => _ServicePageState<T>();
}

class _ServicePageState<T> extends State<_ServicePage<T>> {
  late Future<T> data = widget.load();
  late final StreamSubscription<Changes> sub;
  @override
  void initState() {
    super.initState();
    final api = widget.api;
    sub = api.service.sync.updates.listen((e) {
      if (e.affects('reports', api.estate) ||
          e.affects('access') ||
          e.affects('maintenance', api.estate)) {
        reload();
      }
    });
  }

  void reload() {
    if (!mounted) return;
    setState(() {
      data = widget.load();
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          onPressed: reload,
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: RemoteSection<T>(
        future: data,
        retry: reload,
        builder: (value) => ListView(
          padding: const EdgeInsets.all(16),
          children: widget.content(context, value, reload),
        ),
      ),
    ),
  );
}

const _stages = {
  'report': 'Foto laporan',
  'before': 'Sebelum perbaikan',
  'after': 'Sesudah perbaikan',
};

class _Photo extends StatefulWidget {
  const _Photo(this.api, this.photo);
  final ComplaintService api;
  final RowData photo;
  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late Future<Uint8List> data = widget.api.photo(widget.photo['id']);
  @override
  Widget build(BuildContext context) {
    final caption = _stages[widget.photo['stage']]!;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "$caption · ${_time(widget.photo['posted'])}",
            style: Theme.of(context).textTheme.labelMedium,
          ),
          RemoteSection<Uint8List>(
            future: data,
            retry: () {
              setState(() {
                data = widget.api.photo(widget.photo['id']);
              });
            },
            builder: (bytes) => InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => Dialog.fullscreen(
                  child: Scaffold(
                    appBar: AppBar(
                      title: Text(caption),
                      leading: CloseButton(onPressed: () => ctx.popIfCurrent()),
                    ),
                    body: Center(
                      child: InteractiveViewer(
                        maxScale: 6,
                        child: Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          semanticLabel: caption,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              child: Image.memory(
                bytes,
                semanticLabel: 'Perbesar $caption',
                height: 178,
                width: double.infinity,
                cacheWidth: 720,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void openTicketPhotos(
  BuildContext context,
  ResidentService service,
  String estate,
  RowData ticket,
) {
  final api = ComplaintService(service, estate);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _ServicePage<List<RowData>>(
        api: api,
        title: "Foto tiket #${ticket['number']}",
        load: () => api.ticketPhotos(ticket['id']),
        content: (_, photos, reload) => [
          Text(ticket['title']),
          if (photos.isEmpty) const Text('Belum ada foto.'),
          for (final photo in photos) _Photo(api, photo),
        ],
      ),
    ),
  );
}

Future<bool> _rate(
  BuildContext context,
  ComplaintService api,
  String id,
  int cycle,
) {
  int stars = 0;
  return editEntry(
    context,
    title: 'Penilaian layanan',
    submit: 'Kirim penilaian',
    fields: const [
      EntryField(
        'Ulasan (opsional)',
        optional: true,
        lines: 3,
        maxLength: 1000,
      ),
    ],
    extra: StatefulBuilder(
      builder: (context, update) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nilai hasil penanganan ke-$cycle'),
          Wrap(
            children: [
              for (int n = 1; n <= 5; n++)
                IconButton(
                  tooltip: '$n bintang',
                  icon: Icon(
                    stars >= n ? Icons.star : Icons.star_border,
                    color: Colors.orange.shade800,
                  ),
                  onPressed: () => update(() => stars = n),
                ),
            ],
          ),
          const Text('1 sangat tidak puas · 5 sangat puas'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Anda dapat menilai satu kali per penanganan. Pengelola dapat membaca ulasan Anda.',
            ),
          ),
        ],
      ),
    ),
    save: (v) async {
      if (stars == 0) throw const ApiError('Pilih jumlah bintang.');
      await api.rate(id, cycle, stars, v.first);
    },
  );
}

Future<bool> _reopen(
  BuildContext context,
  ComplaintService api,
  String id,
  int cycle,
) {
  String? photo;
  return editEntry(
    context,
    title: 'Ajukan ulang laporan',
    submit: 'Kirim pengajuan ulang',
    fields: const [
      EntryField('Alasan pengajuan ulang', lines: 4, maxLength: 1000),
    ],
    extra: Column(
      children: [
        TransferPicker(label: 'foto kondisi terbaru', update: (v) => photo = v),
        const Text(
          'Penanganan baru mendapat tenggat baru. Riwayat sebelumnya tetap tersimpan.',
        ),
      ],
    ),
    save: (v) => api.reopen(id, cycle, v.first, photo: photo),
  );
}

Future<bool> _advance(
  BuildContext context,
  ComplaintService api,
  String id,
  int cycle,
  bool start,
) {
  String? photo;
  return editEntry(
    context,
    title: start ? 'Mulai proses' : 'Tandai selesai',
    submit: 'Konfirmasi',
    fields: [
      if (!start)
        const EntryField(
          'Hasil penanganan',
          lines: 4,
          optional: true,
          maxLength: 600,
        ),
    ],
    extra: Column(
      children: [
        TransferPicker(
          label: start ? 'foto sebelum perbaikan' : 'foto sesudah perbaikan',
          update: (v) => photo = v,
        ),
        const Text('Pelapor dapat melihat foto dan hasil penanganan.'),
      ],
    ),
    save: (v) => api.advance(
      id,
      cycle,
      start ? 'Diproses' : 'Selesai',
      result: start ? null : v.first,
      photo: photo,
    ),
  );
}

Future<void> openReport(
  BuildContext context,
  ResidentService service,
  String estate,
  RowData row, {
  bool owner = false,
}) async {
  final api = ComplaintService(service, estate);
  final String id = row['id'];
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _ServicePage<RowData>(
        api: api,
        title: 'Detail laporan',
        load: () => api.history(id),
        content: (ctx, data, reload) {
          final cycles = (data['cycles'] as List).cast<RowData>();
          final photos = (data['photos'] as List).cast<RowData>();
          final latest = cycles.first;
          final int cycle = latest['cycle'];
          final status = data['status'];
          final done = status == 'Selesai';
          Future<void> perform(Future<bool> form) async {
            if (await form) reload();
          }

          return [
            Text(row['title'], style: Theme.of(ctx).textTheme.titleLarge),
            Text("${row['category']} · ${row['location']} · $status"),
            if (owner) Text("Pelapor · ${row['reporter']}"),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(row['description']),
            ),
            if (!done) ReportDeadline(row: latest),
            if (done && !owner)
              Wrap(
                spacing: 8,
                children: [
                  if (latest['stars'] == 0)
                    FilledButton.icon(
                      onPressed: () => perform(_rate(ctx, api, id, cycle)),
                      icon: const Icon(Icons.star_outline),
                      label: const Text('Beri penilaian'),
                    ),
                  OutlinedButton(
                    onPressed: () => perform(_reopen(ctx, api, id, cycle)),
                    child: const Text('Ajukan ulang'),
                  ),
                ],
              ),
            if (!done && owner && latest['ticket'] == 0)
              FilledButton(
                onPressed: () => perform(
                  _advance(ctx, api, id, cycle, status == 'Menunggu'),
                ),
                child: Text(
                  status == 'Menunggu' ? 'Mulai proses' : 'Tandai selesai',
                ),
              ),
            if (!done && owner && latest['ticket'] != 0)
              Text("Lanjutkan di Operasional · Tiket #${latest['ticket']}"),
            for (final c in cycles)
              Card(
                margin: const EdgeInsets.only(top: 16),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Penanganan ke-${c['cycle']}",
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      if (c['ticket'] != 0) Text("Tiket #${c['ticket']}"),
                      Text("Diajukan ${_time(c['opened'])}"),
                      if (c['reason'] != '')
                        Text("Alasan pengajuan ulang · ${c['reason']}"),
                      if (done || c['cycle'] != cycle)
                        Text("Tenggat ${_time(c['deadline'])}"),
                      if (c['escalated'] > 0)
                        Text("Dieskalasikan ${_time(c['escalated'])}"),
                      if (c['finished'] > 0)
                        Text(
                          "Selesai ${_time(c['finished'])} · ${c['finished'] <= c['deadline'] ? 'Tepat waktu' : 'Melewati tenggat'}",
                        ),
                      if (c['result'] != '') Text("Hasil · ${c['result']}"),
                      if (c['stars'] > 0) ...[
                        const Divider(),
                        Text(
                          "★ ${c['stars']}/5 · ${_time(c['rated'])}",
                          style: Theme.of(ctx).textTheme.titleSmall,
                        ),
                        if (c['review'] != '') Text(c['review']),
                      ],
                      for (final photo in photos.where(
                        (p) => p['cycle'] == c['cycle'],
                      ))
                        _Photo(api, photo),
                    ],
                  ),
                ),
              ),
          ];
        },
      ),
    ),
  );
}

Future<bool> _setTarget(
  BuildContext context,
  ComplaintService api,
  RowData target,
) {
  return editEntry(
    context,
    title: "Tenggat ${target['category']}",
    submit: 'Simpan tenggat',
    fields: [
      EntryField(
        'Batas penyelesaian (jam)',
        value: target['hours'].toString(),
        validate: (raw) {
          final n = int.tryParse(raw);
          return n == null || n < 1 || n > 720 ? 'Masukkan 1–720 jam.' : null;
        },
      ),
    ],
    extra: const Text(
      'Berlaku untuk laporan baru dan pengajuan ulang. Tenggat yang sedang berjalan tetap sama.',
    ),
    save: (values) => api.saveTarget(target, int.parse(values.first)),
  );
}

String _score(RowData r) => r['ratings'] == 0
    ? 'Belum dinilai'
    : "★ ${NumberFormat('0.##', 'id_ID').format(r['average'])}/5 · ${r['ratings']} penilaian";

class QualityButton extends StatelessWidget {
  const QualityButton({super.key, required this.service, required this.estate});
  final ResidentService service;
  final String estate;

  void open(BuildContext context) {
    final api = ComplaintService(service, estate);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ServicePage<RowData>(
          title: 'Evaluasi layanan',
          api: api,
          load: api.quality,
          content: (ctx, data, reload) {
            final targets = (data['targets'] as List).cast<RowData>();
            final providers = (data['providers'] as List).cast<RowData>();
            final style = Theme.of(ctx).textTheme.titleMedium;
            return [
              Text('Tenggat per kategori', style: style),
              const Text(
                'Waktu dihitung sejak laporan diterima server. Saat tenggat terlewati, pengelola, pelapor dan teknisi yang ditugaskan diberi tahu satu kali.',
              ),
              for (final t in targets)
                Card(
                  child: ListTile(
                    title: Text("${t['category']} · ${t['hours']} jam"),
                    subtitle: Text(
                      "${t['active']} aktif · ${t['escalated']} dieskalasikan\n${t['completed']} selesai · ${t['reopened']} diajukan ulang\n${t['measured'] == 0 ? 'Belum ada data waktu' : 'Tepat waktu ${t['on_time']}/${t['measured']}'}\n${_score(t)}",
                    ),
                    trailing: IconButton(
                      tooltip: "Ubah tenggat ${t['category']}",
                      icon: const Icon(Icons.edit_calendar_outlined),
                      onPressed: () async {
                        if (await _setTarget(ctx, api, t)) reload();
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text('Kinerja teknisi dan vendor', style: style),
              const Text(
                'Semua periode. Ketepatan waktu mengikuti tenggat tiket. Pekerjaan bersama dihitung untuk setiap penyedia.',
              ),
              if (providers.isEmpty)
                const Text('Belum ada teknisi atau vendor.'),
              for (final p in providers)
                Card(
                  child: ListTile(
                    title: Text(
                      "${p['kind'] == 'vendor' ? 'Vendor' : 'Teknisi'} · ${p['name']}",
                    ),
                    subtitle: Text(
                      "${p['active']} aktif · ${p['completed']} selesai\n${p['on_time']} tepat waktu · ${p['reopened']} diajukan ulang\n${_score(p)}",
                    ),
                  ),
                ),
            ];
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => open(context),
    icon: const Icon(Icons.insights_outlined),
    label: const Text('Evaluasi layanan'),
  );
}
