part of 'gate_view.dart';

List<RowData> _rowsOf(dynamic data) => (data as List? ?? []).cast<RowData>();
String _patrolTime(int seconds) =>
    _time(DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true)
        .toIso8601String());

Future<bool> _newRoute(BuildContext context, GateService api) {
  final points = <RowData>[
    {'name': '', 'minutes': 10}
  ];
  return editEntry(context,
      title: 'Buat rute',
      fields: const [EntryField('Nama rute', maxLength: 100)],
      extra: StatefulBuilder(
          builder: (ctx, refresh) => Column(children: [
                const Text(
                    'Urutkan titik berdasarkan batas menit sejak awal putaran. Contoh, titik pertama 10 menit dan kedua 25 menit.'),
                for (final (i, p) in points.indexed)
                  Card(
                      key: ObjectKey(p),
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(children: [
                            TextFormField(
                                decoration: InputDecoration(
                                    labelText: 'Titik ${i + 1}'),
                                maxLength: 100,
                                initialValue: p['name'],
                                onChanged: (v) => p['name'] = v.trim(),
                                validator: (v) => (v ?? '').trim().isEmpty
                                    ? 'Isi nama titik.'
                                    : null),
                            TextFormField(
                                decoration: const InputDecoration(
                                    labelText: 'Tenggat (menit)'),
                                keyboardType: TextInputType.number,
                                initialValue: "${p['minutes']}",
                                onChanged: (v) =>
                                    p['minutes'] = int.tryParse(v) ?? 0,
                                validator: (v) {
                                  final n = int.tryParse(v ?? '');
                                  return n == null ||
                                          n <= 0 ||
                                          n > 1440 ||
                                          (i > 0 &&
                                              n <= points[i - 1]['minutes'])
                                      ? 'Urutkan tenggat dari 1 sampai 1440.'
                                      : null;
                                }),
                            if (points.length > 1)
                              TextButton(
                                  onPressed: () =>
                                      refresh(() => points.remove(p)),
                                  child: const Text('Hapus titik'))
                          ]))),
                if (points.length < 24)
                  OutlinedButton.icon(
                      onPressed: () => refresh(() => points.add({
                            'name': '',
                            'minutes': points.last['minutes'] + 10
                          })),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah titik'))
              ])), save: (v) async {
    await api.create(
        'patrols', {'action': 'route', 'name': v.first, 'points': points});
  });
}

Future<bool> _assignRoute(BuildContext context, GateService api,
    List<RowData> routes, List<RowData> shifts) {
  String? route, shift;
  Widget choice(String label, List<RowData> data, String Function(RowData) text,
      ValueChanged<String?> changed) {
    return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: DropdownButtonFormField<String>(
            isExpanded: true,
            itemHeight: null,
            decoration: InputDecoration(labelText: label),
            items: [
              for (final v in data)
                DropdownMenuItem(
                    value: v['id'] as String,
                    child: Text(text(v),
                        maxLines: 4, overflow: TextOverflow.ellipsis))
            ],
            onChanged: changed,
            validator: (v) =>
                v == null ? 'Pilih ${label.toLowerCase()}.' : null));
  }

  return editEntry(context,
      title: 'Jadwalkan patroli',
      fields: [
        EntryField('Mulai menit ke', value: '0', validate: (v) {
          final n = int.tryParse(v);
          return n == null || n < 0 || n > 1439
              ? 'Gunakan 0 sampai 1439.'
              : null;
        })
      ],
      extra: Column(children: [
        const Text(
            'Isi 0 untuk mulai bersama piket. Waktu putaran berikutnya dihitung dari awal piket.'),
        choice(
            'Rute patroli',
            routes,
            (r) => "${r['name']} · ${r['points'].last['minutes']} menit",
            (v) => route = v),
        choice(
            'Piket petugas',
            shifts,
            (s) =>
                "${s['guard']} · ${s['post']}\n${_time(s['starts_at'])} – ${_time(s['ends_at'])}",
            (v) => shift = v),
      ]), save: (v) async {
    await api.create('patrols', {
      'action': 'assign',
      'route': route,
      'shift': shift,
      'offset': int.parse(v.first)
    });
  });
}

Future<bool> _patrolAction(
    BuildContext context, GateService api, String action, RowData target) {
  const labels = {
    'archive': 'Arsipkan rute',
    'rotate': 'Ganti QR',
    'cancel': 'Batalkan putaran',
    'review': 'Tindak lanjuti',
    'scan': 'Periksa titik'
  };
  final scan = action == 'scan', review = action == 'review';
  String? code, condition, photo;
  return editEntry(context,
      title: labels[action]!,
      submit: scan ? 'Kirim pemeriksaan' : 'Konfirmasi',
      fields: [
        if (scan || review || action == 'cancel')
          EntryField(
              scan
                  ? 'Catatan petugas'
                  : review
                      ? 'Hasil tindak lanjut'
                      : 'Alasan pembatalan',
              maxLength: 500,
              lines: 3),
      ],
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(target['name'], style: Theme.of(context).textTheme.titleMedium),
        if (action == 'archive')
          const Text(
              'Rute tidak tersedia lagi untuk penugasan baru. Jadwal yang sudah dibuat tetap berlaku.'),
        if (action == 'rotate')
          const Text(
              'QR lama langsung dinonaktifkan. Pasang QR baru agar petugas dapat memindai.'),
        if (review)
          Text(
              "${target['note']}\nPemeriksaan yang sudah ditinjau tidak dapat dipindai ulang."),
        if (scan) ...[
          DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kondisi'),
              items: const [
                DropdownMenuItem(value: 'safe', child: Text('Aman')),
                DropdownMenuItem(value: 'incident', child: Text('Ada temuan'))
              ],
              onChanged: (v) => condition = v,
              validator: (v) => v == null ? 'Pilih kondisi.' : null),
          _PatrolCapture(qr: true, update: (v) => code = v),
          _PatrolCapture(qr: false, update: (v) => photo = v),
          const Text(
              'Foto harus menunjukkan kondisi lokasi. Hindari wajah dan data pribadi. Temuan diteruskan ke pengelola dan koordinator. Untuk keadaan darurat gunakan SOS.'),
        ]
      ]), save: (v) async {
    if (scan && (code == null || photo == null)) {
      throw const ApiError('Pindai QR titik dan lampirkan foto lokasi.');
    }
    await api.create('patrols', {
      'action': action,
      'id': target['id'],
      if (v.isNotEmpty) 'note': v.first,
      if (review) 'seen': target['scanned'],
      if (action == 'rotate') 'version': target['version'],
      if (scan) ...{'code': code, 'condition': condition, 'proof': photo}
    });
  });
}

class _PatrolCapture extends StatefulWidget {
  const _PatrolCapture({required this.qr, required this.update});
  final bool qr;
  final ValueChanged<String?> update;
  @override
  State<_PatrolCapture> createState() => _PatrolCaptureState();
}

class _PatrolCaptureState extends State<_PatrolCapture> {
  bool busy = false, ready = false;
  Uint8List? preview;
  String? error;
  Future<void> take() async {
    if (busy) return;
    widget.update(null);
    setState(() {
      busy = true;
      ready = false;
      error = null;
      preview = null;
    });
    try {
      final shot = await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 84,
          requestFullMetadata: false);
      if (!mounted || shot == null) return;
      final bytes = await shot.readAsBytes();
      if (!mounted) return;
      if (widget.qr) {
        final code = await compute(decodePatrolCode, bytes);
        if (!mounted) return;
        if (code == null) {
          throw const ApiError(
              'QR titik patroli tidak terbaca. Ambil foto lebih dekat.');
        }
        widget.update(code);
      } else {
        if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024) {
          throw const ApiError('Ambil ulang foto maksimal 2 MB.');
        }
        preview = bytes;
        widget.update(base64Encode(bytes));
      }
      ready = true;
    } catch (e) {
      error = e is ApiError
          ? e.message
          : 'Kamera tidak tersedia. Periksa izin kamera.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OutlinedButton.icon(
            onPressed: busy ? null : take,
            icon: Icon(ready
                ? Icons.check_circle_outline
                : widget.qr
                    ? Icons.qr_code_scanner
                    : Icons.camera_alt_outlined),
            label: Text(busy
                ? 'Memproses…'
                : widget.qr
                    ? ready
                        ? 'QR terbaca · Pindai ulang'
                        : 'Pindai QR titik'
                    : ready
                        ? 'Ambil ulang foto'
                        : 'Foto kondisi lokasi')),
        if (error != null)
          Text(error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (preview != null) Image.memory(preview!, height: 135)
      ]);
}
