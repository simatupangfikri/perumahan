part of 'community_view.dart';

String? _waterNumber(String value, {int minimum = 0}) {
  final n = int.tryParse(value);
  return n == null || n < minimum || n > 999999999999
      ? 'Isi bilangan bulat minimal $minimum.'
      : null;
}

String _waterMonth(String month) =>
    DateFormat('MM/yyyy').format(DateTime.parse('$month-01'));
Widget _waterPrice(RowData v) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (v['carry'] > 0) Text("Termasuk ${v['carry']} m³ dari meter lama."),
      for (final l in _bookRows(v['lines']))
        Text(
            "${l['units']} m³ × ${_rupiah.format(l['rate'])} = ${_rupiah.format(l['amount'])}"),
      Text("Total ${v['units']} m³ · ${_rupiah.format(v['total'])}",
          style: const TextStyle(fontWeight: FontWeight.bold)),
      if (v['spike'] == true)
        const Text(
            'Lonjakan lebih dari dua kali pemakaian sebelumnya. Periksa foto dan angka meter.',
            style: TextStyle(fontWeight: FontWeight.bold)),
      if (v['total'] == 0)
        const Text('Verifikasi tanpa tagihan untuk pemakaian nihil.')
    ]);

Future<bool> _setWaterTariff(BuildContext context, String path, RowData data) {
  final api = Get.find<ResidentService>().client;
  final tariff = data['tariff'];
  final tiers = <RowData>[
    for (final v in _bookRows(tariff['tiers'])) {...v}
  ];
  if (tiers.isEmpty) {
    tiers.add({'upto': 0, 'rate': 0});
  }
  return editEntry(context,
      title: 'Atur tarif air',
      submit: 'Simpan tarif',
      fields: const [EntryField('Dasar penetapan', maxLength: 500, lines: 2)],
      extra: StatefulBuilder(
          builder: (ctx, update) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                    "Mulai ${_waterMonth(data['month'])}. Isi satu tingkat untuk tarif tetap. Hanya selisih di atas batas yang dikenai tarif berikutnya."),
                for (final (i, t) in tiers.indexed)
                  Card(
                      key: ObjectKey(t),
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('Tingkat ${i + 1}'),
                                if (i == tiers.length - 1)
                                  const Text('Tanpa batas atas')
                                else
                                  TextFormField(
                                      key: const ValueKey('limit'),
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                          labelText: 'Hingga (m³)'),
                                      initialValue:
                                          t['upto'] == 0 ? '' : "${t['upto']}",
                                      validator: (v) =>
                                          _waterNumber(v ?? '', minimum: 1),
                                      onChanged: (v) =>
                                          t['upto'] = int.tryParse(v) ?? 0),
                                TextFormField(
                                    key: const ValueKey('rate'),
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                        labelText: 'Harga per m³ (Rp)'),
                                    initialValue:
                                        t['rate'] == 0 ? '' : "${t['rate']}",
                                    validator: (v) =>
                                        _waterNumber(v ?? '', minimum: 1),
                                    onChanged: (v) =>
                                        t['rate'] = int.tryParse(v) ?? 0)
                              ]))),
                Wrap(spacing: 8, children: [
                  if (tiers.length < 10)
                    OutlinedButton(
                        onPressed: () =>
                            update(() => tiers.add({'upto': 0, 'rate': 0})),
                        child: const Text('Tambah tingkat')),
                  if (tiers.length > 1)
                    TextButton(
                        onPressed: () => update(() {
                              tiers.removeLast();
                              tiers.last['upto'] = 0;
                            }),
                        child: const Text('Hapus terakhir'))
                ])
              ])), save: (v) async {
    await api.post('$path/water', {
      'action': 'tariff',
      'version': tariff['id'],
      'month': data['month'],
      'tiers': tiers,
      'note': v.first
    });
  });
}

Future<bool> _readWater(
    BuildContext context, String path, RowData data, RowData h, bool replace) {
  final api = Get.find<ResidentService>().client;
  final String month = data['month'], today = data['today'];
  final time = DateTime.parse('$month-01');
  final day = today.startsWith(month)
      ? today
      : DateTime(time.year, time.month + 1, 0)
          .toIso8601String()
          .substring(0, 10);
  final flat = data['tariff']['id'] == '';
  final serial = h['serial'] != '', fixed = h['version'] != '';
  String? proof;
  return editEntryWithContext(context,
      title: replace ? 'Ganti meter' : 'Catat meter air',
      submit: replace ? 'Simpan penggantian' : 'Pratinjau biaya',
      fields: [
        EntryField(replace ? 'Tanggal penggantian' : 'Tanggal baca',
            value: day,
            date: true,
            past: true,
            validate: (v) => !v.startsWith(month) ||
                    v.compareTo(today) > 0 ||
                    v.compareTo(h['last_day']) < 0
                ? 'Pilih tanggal yang sesuai periode dan riwayat.'
                : null),
        if (!serial)
          EntryField(replace ? 'Nomor meter lama' : 'Nomor meter',
              maxLength: 80),
        if (!fixed)
          const EntryField('Angka awal (m³)',
              value: '0', validate: _waterNumber),
        EntryField(replace ? 'Angka akhir lama (m³)' : 'Angka akhir (m³)',
            validate: _waterNumber),
        if (replace) ...[
          const EntryField('Nomor meter baru', maxLength: 80),
          const EntryField('Angka awal baru (m³)',
              value: '0', validate: _waterNumber),
          const EntryField('Alasan penggantian', maxLength: 500, lines: 2)
        ] else if (flat)
          EntryField('Tarif tetap per m³ (Rp)',
              validate: (v) => _waterNumber(v, minimum: 1))
      ],
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text("${h['label']} · ${h['name']}"),
        if (serial) Text("Meter ${h['serial']}"),
        if (fixed) Text("Angka awal ${h['previous']} m³"),
        if (h['carry'] > 0) Text("Akumulasi meter lama ${h['carry']} m³"),
        if (replace)
          const Text(
              'Sertakan kedua meter dalam satu foto. Selisih meter lama masuk bacaan berikutnya.'),
        TransferPicker(
            mandatory: true, label: 'foto meter', update: (v) => proof = v)
      ]), save: (form, values) async {
    if (proof == null) throw const ApiError('Lampirkan foto meter.');
    var i = 1;
    final number = serial ? h['serial'] : values[i++];
    final prev = fixed ? h['previous'] : int.parse(values[i++]);
    final current = int.parse(values[i++]);
    final body = <String, dynamic>{
      'day': values.first,
      'house': h['id'],
      'payer': h['payer'],
      'version': h['version'],
      'previous': prev,
      'current': current
    };
    if (replace) {
      await api.post('$path/water', {
        ...body,
        'action': 'replace',
        'old': number,
        'serial': values[i],
        'initial': int.parse(values[i + 1]),
        'note': values.last,
        'proof': proof
      });
      return;
    }
    body['serial'] = number;
    if (flat) body['rate'] = int.parse(values.last);
    final result =
        await api.post('$path/water', {...body, 'action': 'preview'});
    if (!form.mounted || !form.isCurrentRoute) {
      throw const ApiError('Buka ulang pratinjau meter air.');
    }
    final confirmed = await showDialog<bool>(
        context: form,
        builder: (ctx) => AlertDialog(
                title: const Text('Pratinjau biaya'),
                content: SingleChildScrollView(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      Text("${h['label']} · ${h['name']}"),
                      Text('$number · $prev → $current m³'),
                      _waterPrice(result)
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => ctx.popIfCurrent(false),
                      child: const Text('Periksa lagi')),
                  FilledButton(
                      onPressed: () => ctx.popIfCurrent(true),
                      child: const Text('Simpan bacaan'))
                ]));
    if (confirmed != true || !form.mounted || !form.isCurrentRoute) {
      throw const ApiError('Pratinjau belum disetujui. Periksa angka meter.');
    }
    await api.post('$path/water', {
      ...body,
      'action': 'read',
      'confirm': result['token'],
      'proof': proof
    });
  });
}

Future<bool> _verifyWater(
    BuildContext context, String path, RowData r, String today, bool cancel) {
  final api = Get.find<ResidentService>().client;
  final zero = r['total'] == 0;
  return editEntry(context,
      title: cancel ? 'Batalkan bacaan' : 'Verifikasi meter',
      submit: cancel
          ? 'Konfirmasi pembatalan'
          : zero
              ? 'Verifikasi nihil'
              : 'Terbitkan tagihan',
      fields: [
        if (!cancel && !zero)
          EntryField('Jatuh tempo', value: today, date: true, past: true),
        EntryField(cancel ? 'Alasan pembatalan' : 'Hasil verifikasi',
            maxLength: 500, lines: 2)
      ],
      extra: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text("${r['label']} · ${r['payer']}"),
        Text("${r['day']} · ${r['previous']} → ${r['current']} m³"),
        _waterPrice(r)
      ]), save: (v) async {
    await api.post(path, {
      'action': cancel ? 'cancel_meter' : 'charge_meter',
      'section': 'utility',
      'fields': {
        'ref': r['id'],
        'note': v.last,
        if (!cancel) 'day': zero ? today : v.first
      }
    });
  });
}
