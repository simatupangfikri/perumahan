import 'dart:async';
import '../cctv/views/recordings.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../widgets/entry_form.dart';
import '../../../widgets/remote_section.dart';
import '../../../widgets/open_link.dart';
import '../../data/community_service.dart';
import '../../data/gate_service.dart';
import '../../data/resident_service.dart';
import '../../services/auth_service.dart';
import 'emergency.dart';
import 'pass.dart';
import 'cases.dart';

part 'patrol.dart';
part 'patrol_forms.dart';

const _menus = {
  'visits': 'Tamu',
  'vehicles': 'Kendaraan',
  'shifts': 'Piket',
  'emergencies': 'Darurat',
};
const _states = {
  'approved': 'Disetujui',
  'inside': 'Di dalam',
  'departed': 'Sudah keluar',
  'rejected': 'Ditolak',
  'pending': 'Menunggu persetujuan',
  'cancelled': 'Dibatalkan',
  'expired': 'Kedaluwarsa',
  'legacy': 'Kedatangan lama',
};
String _time(String raw) =>
    '${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(raw).toUtc().add(const Duration(hours: 7)))} WIB';
void openGate(BuildContext context, Estate estate, [String topic = 'visits']) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => topic == 'patrol'
          ? _PatrolPage(estate)
          : GateView(estate: estate, initial: topic),
    ),
  );
}

class GateView extends StatefulWidget {
  const GateView({super.key, required this.estate, required this.initial});
  final Estate estate;
  final String initial;
  @override
  State<GateView> createState() => _GateViewState();
}

class _GateViewState extends State<GateView> {
  Estate get estate => widget.estate;
  bool get owner => estate.role == 'owner';
  bool get coordinator => estate.duty == "coordinator";
  bool get staff => owner || estate.role == 'security';
  late final service = Get.find<ResidentService>();
  late final gate = GateService(service, estate.id);
  late String topic = widget.initial;
  late Future<List<RowData>> data = gate.rows(topic);
  late final StreamSubscription<Changes> subscription;
  Timer? clock;
  bool busy = false;
  String term = '';
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted &&
          topic == 'shifts' &&
          ModalRoute.of(context)?.isCurrent == true) {
        reload();
      }
    });
    subscription = service.sync.updates.listen((change) {
      if (mounted &&
          (change.affects(topic, estate.id) || change.affects('access'))) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    subscription.cancel();
    super.dispose();
  }

  void reload() => setState(() {
        data = gate.rows(topic);
      });
  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> action(
    RowData row,
    String command,
    String title, {
    String? note,
  }) async {
    if (busy) return;
    final id = row['id'] as String;
    final area = topic;
    if (note != null) {
      final saved = await editEntry(
        context,
        title: title,
        submit: 'Konfirmasi',
        fields: [EntryField(note, maxLength: 300)],
        save: (v) => gate.update(area, id, command, note: v.first),
      );
      if (saved && mounted) reload();
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          [
            row['guest_name'],
            row['purpose'],
            row['plate'],
            row['location'],
            row['post'],
          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
        ),
        actions: [
          TextButton(
            onPressed: () => ctx.popIfCurrent(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => ctx.popIfCurrent(true),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true || busy || !context.isCurrentRoute) return;
    setState(() => busy = true);
    try {
      await gate.update(area, id, command);
    } catch (e) {
      message(appError(e));
    } finally {
      if (mounted) {
        busy = false;
        reload();
      }
    }
  }

  Future<void> register({required bool guest}) async {
    final id = const Uuid().v4();
    String kind = guest ? '' : 'Mobil';
    var sent = true;
    final saved = await editEntry(
      context,
      title: guest ? 'Daftarkan tamu' : 'Kendaraan saya',
      fields: [
        if (guest) ...[
          const EntryField('Nama tamu', maxLength: 200),
          const EntryField('Tujuan dan alamat', maxLength: 500),
          const EntryField('Tanggal kunjungan (WIB)', date: true),
        ] else
          const EntryField('Merek dan warna', maxLength: 120),
        EntryField(
          guest ? 'Pelat kendaraan (opsional)' : 'Nomor pelat',
          optional: guest,
          maxLength: 20,
        ),
      ],
      extra: DropdownButtonFormField<String>(
        initialValue: kind,
        decoration: const InputDecoration(labelText: 'Jenis kendaraan'),
        items: [
          if (guest)
            const DropdownMenuItem(value: '', child: Text('Tanpa kendaraan')),
          for (final label in ['Mobil', 'Motor', 'Lainnya'])
            DropdownMenuItem(value: label, child: Text(label)),
        ],
        onChanged: (v) => kind = v!,
      ),
      save: (v) async {
        if (v.last.isEmpty != kind.isEmpty) {
          throw const ApiError('Lengkapi nomor pelat dan jenis kendaraan.');
        }
        if (guest) {
          sent = await service.addVisit(id, estate.id, [...v, kind]);
        } else {
          await gate.create('vehicles', {
            'plate': v.last,
            'vehicle_type': kind,
            'description': v.first,
          });
        }
      },
    );
    if (mounted && saved) {
      if (!sent) {
        message(
          'Pendaftaran tersimpan di antrean. QR tersedia setelah sinkronisasi dan persetujuan.',
        );
      }
      reload();
    }
  }

  Future<void> scan() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CheckPass(gate)),
    );
    if (mounted && ok == true) {
      reload();
      message('Kedatangan tercatat.');
    }
  }

  Future<void> history(RowData row) async {
    final path = 'vehicles/${segment(row["id"])}/movements';
    try {
      final movements = await gate.rows(path);
      if (!mounted || !context.isCurrentRoute) return;
      await showModalBottomSheet<void>(
        context: context,
        builder: (_) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text('Riwayat · ${row["plate"]}')),
              if (movements.isEmpty)
                const ListTile(title: Text('Belum ada pergerakan.')),
              for (final m in movements)
                ListTile(
                  title: Text(m['direction'] == 'in' ? 'Masuk' : 'Keluar'),
                  subtitle: Text('${_time(m["happened"])} · ${m["actor"]}'),
                ),
            ],
          ),
        ),
      );
    } catch (e) {
      message(appError(e));
    }
  }

  Future<void> schedule() async {
    try {
      final guards = (await gate.rows('members?role=security'))
          .where((m) => m['status'] == 'active')
          .toList();
      if (!mounted) return;
      if (guards.isEmpty) {
        message('Undang petugas aktif melalui web terlebih dahulu.');
        return;
      }
      String guard = guards.first['user_id'];
      String? clock(String v) =>
          RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(v)
              ? null
              : 'Format jam 00:00 sampai 23:59.';
      final ok = await editEntry(
        context,
        title: 'Tambah piket',
        fields: [
          const EntryField('Pos jaga', maxLength: 100),
          const EntryField('Tanggal mulai', date: true),
          EntryField('Jam mulai WIB (HH:mm)', validate: clock),
          const EntryField('Tanggal selesai', date: true),
          EntryField('Jam selesai WIB (HH:mm)', validate: clock),
        ],
        extra: DropdownButtonFormField<String>(
          initialValue: guard,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Petugas'),
          items: [
            for (final m in guards)
              DropdownMenuItem<String>(
                value: m['user_id'],
                child: Text(m['profiles']['full_name']),
              ),
          ],
          onChanged: (id) => guard = id!,
        ),
        save: (v) async {
          await gate.create('shifts', {
            'guard_id': guard,
            'post': v.first,
            'starts_at': '${v[1]}T${v[2]}:00+07:00',
            'ends_at': '${v[3]}T${v[4]}:00+07:00',
          });
        },
      );
      if (mounted && ok) reload();
    } catch (e) {
      message(appError(e));
    }
  }

  Widget record(String title, List<String> lines, List<Widget> buttons) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 5),
              for (final line in lines)
                if (line.isNotEmpty) Text(line),
              if (buttons.isNotEmpty) Wrap(spacing: 8, children: buttons),
            ],
          ),
        ),
      );
  Widget item(RowData v) {
    Widget act(String command, String label, [String? note]) => TextButton(
          onPressed: busy ? null : () => action(v, command, label, note: note),
          child: Text(label),
        );
    switch (topic) {
      case 'visits':
        final status = v['status'];
        return record(
          '${v["guest_name"]} · ${_states[status]}',
          [
            '${v["visit_date"]} · ${v["purpose"]}',
            'Pendaftar · ${v["host"]}',
            if (v['plate'] != '') '${v["vehicle_type"]} · ${v["plate"]}',
            if (v['reviewed_at'] != '')
              'Diperiksa ${v["reviewed_by"]} · ${_time(v["reviewed_at"])}',
            v['reason'],
            if (v['arrived_at'] != '')
              'Masuk · ${_time(v["arrived_at"])} · ${v["arrived_by"]}',
            if (v['departed_at'] != '')
              'Keluar · ${_time(v["departed_at"])} · ${v["departed_by"]}',
          ],
          [
            if (v['code'] != null)
              FilledButton(
                onPressed: () => showPass(context, v),
                child: const Text('Tampilkan QR'),
              ),
            if (staff && status == 'pending') ...[
              act('approve', 'Setujui'),
              act('reject', 'Tolak', 'Alasan penolakan'),
            ],
            if (v['own'] && ['pending', 'approved'].contains(status))
              act('cancel', 'Batalkan kunjungan'),
            if (staff && status == 'inside') act('departure', 'Catat keluar'),
          ],
        );
      case 'vehicles':
        return record(
          '${v["plate"]} · ${v["vehicle_type"]}',
          [
            '${v["description"]} · ${v["name"]}',
            v['last'] == ''
                ? 'Belum tercatat'
                : '${v["last"] == "in" ? "Masuk" : "Keluar"} · ${_time(v["happened"])}',
          ],
          [
            if (staff && v['last'] != 'in') act('in', 'Catat masuk'),
            if (staff && v['last'] != 'out') act('out', 'Catat keluar'),
            TextButton(
              onPressed: () => history(v),
              child: const Text('Riwayat'),
            ),
            if (v['own']) act('remove', 'Hapus kendaraan'),
          ],
        );
      case 'shifts':
        final cancelled = v['cancelled_at'] != '',
            started = v['checked_in'] != '',
            finished = v['checked_out'] != '';
        return record(
          '${v["guard"]} · ${v["post"]}',
          [
            '${_time(v["starts_at"])} – ${_time(v["ends_at"])}',
            if (cancelled) 'Dibatalkan',
            if (v['status'] == 'missed') 'Tidak hadir',
            if (v['status'] == 'scheduled') 'Terjadwal',
            if (v['status'] == 'ready') 'Menunggu kehadiran',
            if (started) 'Hadir · ${_time(v["checked_in"])}',
            if (finished) 'Selesai · ${_time(v["checked_out"])}',
            v['note'],
          ],
          [
            if (!finished && !cancelled && v['status'] != 'missed') ...[
              if ((owner || coordinator) && !started)
                act('cancel', 'Batalkan piket', 'Alasan pembatalan'),
              if (!owner &&
                  (!coordinator || v['mine'] == true) &&
                  v['status'] == 'ready')
                act('start', 'Mulai piket'),
              if (!owner && (!coordinator || v['mine'] == true) && started)
                act('finish', 'Akhiri piket', 'Catatan serah terima'),
            ],
          ],
        );
      default:
        final closed = v['closed_at'] != '',
            answered = v['responded_at'] != '',
            own = v['own'] == true;
        final phone = v['phone'] as String;
        return record(
          '${v["category"]} · ${closed ? (answered ? "Selesai" : "Dibatalkan") : (answered ? "Direspons" : "Diterima server · Menunggu respons")}',
          [
            v['location'],
            '${v["name"]} · ${_time(v["created_at"])}',
            if (answered)
              'Direspons ${v["responder"]} · ${_time(v["responded_at"])}',
            if (closed) '${v["closed_by"]} · ${_time(v["closed_at"])}',
            v['note'],
          ],
          [
            if (canReviewVideo(estate))
              CaseButton(estate: estate, source: "sos:${v['id']}"),
            if (canReviewVideo(estate))
              VideoButton(estate: estate, source: "sos:${v['id']}"),
            if (!closed) ...[
              if (staff && !own && RegExp(r'^\+?[\d -]+$').hasMatch(phone))
                TextButton(
                  onPressed: () =>
                      openLink(context, Uri(scheme: 'tel', path: phone)),
                  child: Text('Telepon $phone'),
                ),
              if (!answered && own)
                act('cancel', 'Batalkan permintaan', 'Alasan'),
              if (!answered && !own && staff)
                act('respond', 'Respons sekarang'),
              if (answered && (owner || v['can_resolve'] == true))
                act('resolve', 'Selesaikan penanganan', 'Hasil penanganan'),
            ],
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Pos keamanan'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
              onPressed: reload,
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              reload();
              try {
                await data;
              } catch (_) {
                /* RemoteSection shows the error. */
              }
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(estate.name,
                    style: Theme.of(context).textTheme.titleMedium),
                Wrap(
                  spacing: 6,
                  children: [
                    CaseButton(estate: estate),
                    if (staff)
                      ActionChip(
                          label: const Text('Patroli'),
                          avatar: const Icon(Icons.route_outlined),
                          onPressed: () => openGate(context, estate, 'patrol')),
                    for (final m in _menus.entries)
                      if (m.key != 'shifts' || staff)
                        ChoiceChip(
                          label: Text(m.value),
                          selected: topic == m.key,
                          onSelected: busy
                              ? null
                              : (_) {
                                  term = '';
                                  topic = m.key;
                                  reload();
                                },
                        ),
                  ],
                ),
                const SizedBox(height: 12),
                if (topic == 'visits')
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () => register(guest: true),
                        child: const Text('Daftarkan tamu'),
                      ),
                      if (staff)
                        OutlinedButton.icon(
                          onPressed: scan,
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Pindai QR'),
                        ),
                    ],
                  ),
                if (topic == 'vehicles')
                  FilledButton(
                    onPressed: () => register(guest: false),
                    child: const Text('Tambah kendaraan'),
                  ),
                if (topic == 'shifts' && (owner || coordinator))
                  FilledButton(
                    onPressed: schedule,
                    child: const Text('Tambah piket'),
                  ),
                if (topic == 'emergencies')
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                    icon: const Icon(Icons.sos),
                    onPressed: () async {
                      if (await sendEmergency(context, estate) && mounted) {
                        reload();
                      }
                    },
                    label: const Text('Minta bantuan darurat'),
                  ),
                if (topic != 'emergencies')
                  TextField(
                    key: ValueKey(topic),
                    onChanged: (value) => setState(
                      () => term = value.toLowerCase().replaceAll(' ', ''),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Cari data',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                const SizedBox(height: 14),
                RemoteSection(
                  future: data,
                  retry: reload,
                  builder: (rows) {
                    final filtered = rows
                        .where(
                          (r) => [
                            'name',
                            'description',
                            'plate',
                            'guest_name',
                            'host',
                            'purpose',
                            'visit_date',
                            'post',
                            'guard',
                            'starts_at',
                          ].any(
                            (k) => (r[k] ?? '')
                                .toString()
                                .toLowerCase()
                                .replaceAll(' ', '')
                                .contains(term),
                          ),
                        )
                        .toList();
                    if (filtered.isEmpty) {
                      return const Center(child: Text('Tidak ada data.'));
                    }
                    return Column(
                        children: [for (final v in filtered) item(v)]);
                  },
                ),
              ],
            ),
          ),
        ),
      );
}
