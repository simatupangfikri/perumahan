import 'package:flutter/material.dart';
import '../app/data/go_client.dart';
import '../app/services/auth_service.dart';
import 'entry_form.dart';

class FactorView extends StatefulWidget {
  const FactorView(this.api, {super.key});
  final GoClient api;
  @override
  State<FactorView> createState() => _FactorState();
}

class _FactorState extends State<FactorView> {
  final path = '/auth/factor';
  late Future<RowData> status = widget.api.get(path);
  RowData? setup;
  Future<void> change(String action) async {
    RowData? result;
    final ok = await editEntry(context,
        title: switch (action) {
          'prepare' => 'Siapkan autentikator',
          'confirm' => 'Konfirmasi aktivasi',
          'renew' => 'Perbarui kode pemulihan',
          _ => 'Nonaktifkan dua langkah'
        },
        fields: [
          const EntryField('Password saat ini', password: true),
          if (action != 'prepare')
            EntryField(
                action == 'confirm'
                    ? 'Kode 6 digit'
                    : 'Kode autentikator atau pemulihan',
                maxLength: 24)
        ],
        extra: const Text(
            'Aktivasi dan perubahan akan mengakhiri sesi lain dan membatalkan kode pemulihan lama.'),
        save: (v) async {
      result = await widget.api.post(path, {
        'action': action,
        'password': v.first,
        if (v.length > 1) 'otp': v[1]
      });
    });
    if (!mounted || !ok) return;
    setState(() {
      setup = result;
      if (action != 'prepare') {
        status = Future.value(result!);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Autentikasi dua langkah')),
      body: SafeArea(
          child: FutureBuilder<RowData>(
              future: status,
              builder: (context, s) {
                if (s.hasError) {
                  return Center(
                      child: TextButton(
                          onPressed: () => setState(() {
                                status = widget.api.get(path);
                              }),
                          child: Text('${appError(s.error!)} Coba lagi')));
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final active = s.data!['active'] == true;
                return ListView(padding: const EdgeInsets.all(18), children: [
                  Text(
                      active
                          ? 'Aktif · ${s.data!["remaining"]} kode pemulihan tersisa'
                          : 'Belum aktif',
                      style: Theme.of(context).textTheme.titleMedium),
                  if (setup?['codes'] != null) ...[
                    const Text(
                        'Simpan semua kode di tempat pribadi di luar ponsel. Kode ini ditampilkan sekali dan hanya dapat dipakai satu kali.'),
                    SelectableText((setup!['codes'] as List).join('\n')),
                    FilledButton(
                        onPressed: () => setState(() => setup = null),
                        child: const Text('Sudah saya simpan'))
                  ] else if (setup?['secret'] != null) ...[
                    const Text(
                        'Tambahkan akun berbasis waktu di aplikasi autentikator. Salin kunci ini lalu konfirmasi dengan kode 6 digit dalam 10 menit.'),
                    SelectableText(setup!['secret']),
                    FilledButton(
                        onPressed: () => change('confirm'),
                        child: const Text('Konfirmasi aktivasi')),
                    TextButton(
                        onPressed: () => setState(() => setup = null),
                        child: const Text('Batal'))
                  ] else if (active) ...[
                    OutlinedButton(
                        onPressed: () => change('renew'),
                        child: const Text('Perbarui kode pemulihan')),
                    TextButton(
                        onPressed: () => change('disable'),
                        child: const Text('Nonaktifkan dua langkah'))
                  ] else ...[
                    const Text(
                        'Saat masuk, gunakan password dan kode yang berubah setiap 30 detik.'),
                    FilledButton(
                        onPressed: () => change('prepare'),
                        child: const Text('Aktifkan dua langkah'))
                  ]
                ]);
              })));
}
