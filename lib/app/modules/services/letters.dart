part of 'community_view.dart';

void openLetters(BuildContext context, Estate estate) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _Letters(estate)));
}

class _Letters extends StatefulWidget {
  const _Letters(this.estate);
  final Estate estate;
  @override
  State<_Letters> createState() => _LetterState();
}

class _LetterState extends State<_Letters> {
  final service = Get.find<ResidentService>();
  GoClient get api => service.client;
  Estate get estate => widget.estate;
  String get path => '${estatePath(estate.id)}/letters';
  late Future<List<RowData>> data = api.rows(path);
  late final StreamSubscription<Changes> sub;
  void refresh() => setState(() {
        data = api.rows(path);
      });
  @override
  void initState() {
    super.initState();
    sub = service.sync.updates.listen((e) {
      if (mounted &&
          (e.affects("letters", estate.id) || e.affects('access', estate.id))) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  static const labels = {
    'submitted': 'Diajukan',
    'reviewing': 'Diperiksa',
    'rejected': 'Ditolak',
    'issued': 'Terbit',
    'cancelled': 'Dibatalkan'
  };
  Future<void> apply() async {
    String id = estate.houses.first['id'], kind = 'Domisili';
    final ok = await editEntry(context,
        title: 'Ajukan surat',
        fields: const [EntryField('Keperluan', maxLength: 500, lines: 3)],
        extra: Column(children: [
          DropdownButtonFormField<String>(
              initialValue: id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Rumah'),
              items: [
                for (final v in estate.houses)
                  DropdownMenuItem(
                      value: v['id'] as String,
                      child:
                          Text('Blok ${v["block"]} No. ${v["house_number"]}'))
              ],
              onChanged: (v) => id = v!),
          DropdownButtonFormField<String>(
              initialValue: kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jenis surat'),
              items: [
                for (final v in [
                  'Domisili',
                  'Pengantar',
                  'Keterangan usaha',
                  'Keterangan tinggal'
                ])
                  DropdownMenuItem(value: v, child: Text(v))
              ],
              onChanged: (v) => kind = v!)
        ]), save: (v) async {
      await api.post(path, {'kind': kind, 'house_id': id, 'purpose': v[0]});
    });
    if (ok && mounted) {
      refresh();
    }
  }

  Future<void> decide(RowData v, String state, String label) async {
    final ok = await editEntry(context,
        title: label,
        submit: 'Konfirmasi',
        fields: [
          EntryField('Catatan atau alasan',
              optional: state != 'rejected', maxLength: 500)
        ],
        extra: Text(
            '${v["name"]} · ${v["address"]}\n${v["kind"]} · ${v["purpose"]}'),
        save: (values) async {
      await api.request('PUT', '$path/${segment(v["id"])}',
          {'state': state, 'revision': v['revision'], 'note': values.first});
    });
    if (ok && mounted) {
      refresh();
    }
  }

  Widget item(RowData v) {
    final mine = v['applicant'] == api.userId;
    final staff = estate.role == 'owner' || estate.duty == 'secretary';
    final pending = ['submitted', 'reviewing'].contains(v['state']);
    Widget act(String state, String label) => TextButton(
        onPressed: () => decide(v, state, label), child: Text(label));
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v["kind"]} · ${labels[v["state"]]} ${v["number"]}',
                  style: Theme.of(context).textTheme.titleMedium),
              Text('${v["name"]} · ${v["address"]}\n${v["purpose"]}'),
              ExpansionTile(title: const Text('Riwayat surat'), children: [
                for (final h in v['history'])
                  ListTile(
                      title: Text('${labels[h["action"]]} · ${h["actor"]}'),
                      subtitle: Text(
                          '${DateTime.fromMillisecondsSinceEpoch(h["at"] * 1000)} ${h["detail"]}'))
              ]),
              Wrap(children: [
                if (pending && mine) act('cancelled', 'Batalkan'),
                if (pending && staff && !mine) ...[
                  if (v['state'] == 'submitted')
                    act('reviewing', 'Periksa')
                  else
                    act('issued', 'Terbitkan PDF'),
                  act('rejected', 'Tolak')
                ],
                if (v['state'] == 'issued')
                  TextButton.icon(
                      onPressed: () => saveLetter(
                          context, api, '$path/${segment(v["id"])}/pdf', v),
                      icon: const Icon(Icons.download),
                      label: const Text('Unduh PDF'))
              ])
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Surat warga'), actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
        if (estate.role == 'resident' && estate.houses.isNotEmpty)
          FilledButton(onPressed: apply, child: const Text('Ajukan surat')),
        if (estate.role == 'resident' && estate.houses.isEmpty)
          const Text(
              'Hubungkan rumah ke akun melalui pengurus untuk mengajukan surat.'),
        FutureBuilder<List<RowData>>(
            future: data,
            builder: (context, s) {
              if (!api.signedIn) return const SizedBox.shrink();
              if (s.hasError) return Text(appError(s.error!));
              if (!s.hasData) return const LinearProgressIndicator();
              return s.data!.isEmpty
                  ? const Text('Belum ada permohonan.')
                  : Column(children: s.data!.map(item).toList());
            })
      ])));
}
