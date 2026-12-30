import 'package:flutter/material.dart';
import 'route_guard.dart';
import 'package:intl/intl.dart';
import '../app/data/account_security.dart';
import 'factor_view.dart';
import '../app/data/go_client.dart';
import '../app/services/auth_service.dart';

void openSecurity(BuildContext context, GoClient client, {int tab = 0}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          AccountSecurityView(api: AccountSecurity(client), initialTab: tab)));
}

class AccountSecurityView extends StatefulWidget {
  const AccountSecurityView(
      {super.key, required this.api, this.initialTab = 0});
  final AccountSecurity api;
  final int initialTab;
  @override
  State<AccountSecurityView> createState() => _AccountSecurityState();
}

class _AccountSecurityState extends State<AccountSecurityView> {
  late int _tab = widget.initialTab;
  final _pages = <int>[0];
  late Future<Object> _data = _load();
  bool _saving = false;
  AccountSecurity get api => widget.api;
  String date(int seconds) => DateFormat('dd/MM/yyyy HH:mm')
      .format(DateTime.fromMillisecondsSinceEpoch(seconds * 1000));
  Future<Object> _load() => switch (_tab) {
        0 => api.devices(),
        1 => api.activity(_pages.last),
        _ => api.preferences(),
      };
  Future<void> refresh() async {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {/* FutureBuilder displays the error. */}
  }

  Future<void> save(Future<void> Function() action, String message) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
      if (!mounted) return;
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(appError(e))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String deviceName(RowData row) {
    final nickname = row['nickname'] as String? ?? '';
    return nickname.isEmpty ? row['label'] : '$nickname · ${row['label']}';
  }

  Future<void> rename(RowData device) async {
    String name = device['nickname'] ?? '';
    final updated = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Nama perangkat'),
              content: TextFormField(
                  initialValue: name,
                  maxLength: 40,
                  autofocus: true,
                  onChanged: (v) => name = v,
                  decoration: InputDecoration(
                      labelText: device['label'],
                      helperText: 'Kosongkan untuk menghapus nama.')),
              actions: [
                TextButton(
                    onPressed: () => ctx.popIfCurrent(),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: () => ctx.popIfCurrent(name.trim()),
                    child: const Text('Simpan'))
              ],
            ));
    if (updated != null && mounted && context.isCurrentRoute) {
      await save(
          () => api.rename(device['id'], updated), 'Nama perangkat disimpan.');
    }
  }

  Future<void> revoke([RowData? device]) async {
    final all = device == null;
    final answer = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(all
                  ? 'Akhiri semua sesi lain?'
                  : 'Akhiri sesi ${deviceName(device)}?'),
              content: Text(
                  "${all ? '' : 'Masuk ${date(device['created'])}. '}Perangkat yang dipilih harus masuk dan mengaktifkan push lagi. Anda tetap masuk di sini."),
              actions: [
                TextButton(
                    onPressed: () => ctx.popIfCurrent(false),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: () => ctx.popIfCurrent(true),
                    child: const Text('Akhiri sesi')),
              ],
            ));
    if (answer == true && mounted && context.isCurrentRoute) {
      await save(() => api.revoke(all ? 'others' : device['id']),
          'Akses perangkat lain dihentikan.');
    }
  }

  List<Widget> devices(List<RowData> rows) => [
        const Text(
            'Setiap sesi mewakili satu login. Waktu aktif mencakup sinkronisasi perangkat.'),
        const SizedBox(height: 12),
        for (final row in rows)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Icon(
                              ['iOS', 'Android', 'Aplikasi mobile']
                                      .contains(row['label'])
                                  ? Icons.smartphone
                                  : Icons.computer,
                              color: const Color(0xff176b55)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  "${deviceName(row)}${row['current'] == true ? ' · Perangkat ini' : ''}",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                          IconButton(
                              tooltip: 'Ubah nama perangkat',
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: _saving ? null : () => rename(row)),
                        ]),
                        const SizedBox(height: 10),
                        Text(
                            "Masuk ${date(row['created'])}\nAktif ${date(row['last_seen'])}\nBerakhir ${date(row['expires'])}"),
                        if (row['push'] != '')
                          Text(
                              "Push ${row['push'] == 'ios' ? 'iOS' : 'Android'} terdaftar"),
                        if ((row['push_contact'] ?? 0) > 0)
                          Text(
                              '${row["push"] == "ios" ? "Diterima APNs" : "Penerima terhubung"} · ${date(row["push_contact"])}'),
                        if ((row['push'] ?? '') != '')
                          TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => save(() => api.probe(row['id']),
                                      'Uji masuk antrean. Periksa perangkat tujuan. Tunggu 30 detik sebelum mengulang.'),
                              child: const Text('Uji push')),
                        if (row['current'] != true)
                          Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                  onPressed: _saving ? null : () => revoke(row),
                                  icon: const Icon(Icons.logout),
                                  label: const Text('Akhiri sesi'))),
                      ]))),
        if (rows.length > 1)
          OutlinedButton(
              onPressed: _saving ? null : () => revoke(),
              child: const Text('Keluar dari semua perangkat lain')),
      ];

  List<Widget> activity(RowData data) {
    final items = (data['items'] as List).cast<RowData>();
    return [
      if (items.isEmpty) const Text('Belum ada aktivitas tercatat.'),
      for (final row in items)
        Card(
            child: ListTile(
                leading: Icon(
                    row['failed'] == true
                        ? Icons.warning_amber_rounded
                        : Icons.history,
                    color: row['failed'] == true
                        ? Colors.red.shade700
                        : const Color(0xff176b55)),
                title: Text(row['action']),
                subtitle: Text([row['device'], row['estate'], date(row['at'])]
                    .where((v) => v != '')
                    .join(' · ')))),
      Wrap(alignment: WrapAlignment.spaceBetween, children: [
        if (_pages.length > 1)
          TextButton(
              onPressed: () {
                _pages.removeLast();
                refresh();
              },
              child: const Text('Lebih baru')),
        if (data['next'] != 0)
          TextButton(
              onPressed: () {
                _pages.add(data['next']);
                refresh();
              },
              child: const Text('Lebih lama')),
      ])
    ];
  }

  List<Widget> preferences(RowData values) => [
        const Text(
            'Berlaku untuk notifikasi di semua perangkat akun ini. Pesan tetap tersedia di kotak masuk. Peringatan darurat selalu aktif.'),
        const SizedBox(height: 12),
        for (final category in AccountSecurity.categories.entries)
          Card(
              child: SwitchListTile(
                  title: Text(category.value),
                  value: values[category.key] == true,
                  onChanged: _saving
                      ? null
                      : (value) => save(
                          () => api.setCategory(category.key, value),
                          'Pengaturan notifikasi tersimpan.'))),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Keamanan akun'), actions: [
          IconButton(
              tooltip: 'Autentikasi dua langkah',
              icon: const Icon(Icons.password),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => FactorView(widget.api.api)));
                if (mounted) {
                  refresh();
                }
              }),
          IconButton(
              onPressed: _saving ? null : refresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang')
        ]),
        body: SafeArea(
            child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(children: [
              for (int index = 0; index < 3; index++)
                Expanded(
                    child: Semantics(
                  selected: _tab == index,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: _tab == index
                          ? Colors.white
                          : const Color(0xff176b55),
                      backgroundColor: _tab == index
                          ? const Color(0xff176b55)
                          : Colors.transparent,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                    ),
                    onPressed: _saving
                        ? null
                        : () {
                            if (index == _tab) return;
                            _tab = index;
                            _pages
                              ..clear()
                              ..add(0);
                            refresh();
                          },
                    child: Text(
                        const ['Perangkat', 'Aktivitas', 'Notifikasi'][index],
                        textAlign: TextAlign.center),
                  ),
                )),
            ]),
          ),
          if (_saving) const LinearProgressIndicator(),
          Expanded(
              child: FutureBuilder<Object>(
                  future: _data,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                          child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(appError(snapshot.error!)),
                                    TextButton(
                                        onPressed: refresh,
                                        child: const Text('Coba lagi')),
                                  ])));
                    }
                    final data = snapshot.requireData;
                    return RefreshIndicator(
                        onRefresh: refresh,
                        child: ListView(
                            key: ValueKey('$_tab-${_pages.last}'),
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            children: switch (_tab) {
                              0 => devices(data as List<RowData>),
                              1 => activity(data as RowData),
                              _ => preferences(data as RowData),
                            }));
                  })),
        ])),
      );
}
