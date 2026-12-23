import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:uuid/uuid.dart';

import '../../../widgets/entry_form.dart';
import '../../../widgets/finance_view.dart';
import '../../../widgets/notification_settings.dart';
import '../../../widgets/open_link.dart';
import '../../../widgets/remote_section.dart';
import '../../../widgets/resident_dues.dart';
import '../../data/community_service.dart';
import '../../data/resident_service.dart';
import '../../services/auth_service.dart';

enum CommunityMenu {
  guests('Tamu', Icons.directions_car_outlined),
  dues('Iuran', Icons.account_balance_wallet_outlined),
  booking('Booking', Icons.calendar_month_outlined),
  forum('Forum', Icons.forum_outlined),
  schedule('Jadwal sampah', Icons.recycling_outlined),
  contacts('Kontak', Icons.support_agent),
  weather('Cuaca', Icons.cloud_outlined),
  announcements('Pengumuman', Icons.campaign_outlined),
  environment('Kondisi lingkungan', Icons.park_outlined),
  notifications('Notifikasi', Icons.notifications_outlined);

  const CommunityMenu(this.title, this.icon);
  final String title;
  final IconData icon;
}

void openCommunity(
  BuildContext context,
  Estate estate,
  CommunityMenu menu, {
  RowData? thread,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CommunityView(estate: estate, menu: menu, thread: thread),
    ),
  );
}

class CommunityView extends StatefulWidget {
  const CommunityView({
    super.key,
    required this.estate,
    required this.menu,
    this.thread,
  });
  final Estate estate;
  final CommunityMenu menu;
  final RowData? thread;
  @override
  State<CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<CommunityView> {
  late final service = Get.find<ResidentService>();
  late Future<List<RowData>> data = load();
  bool saving = false;
  Estate get estate => widget.estate;
  bool get staff => estate.role == 'security' || estate.role == 'owner';

  late final StreamSubscription<Changes> subscription;
  @override
  void initState() {
    super.initState();
    subscription = service.sync.updates.listen((changes) {
      if (!mounted || widget.menu == CommunityMenu.weather) return;
      final topic = switch (widget.menu) {
        CommunityMenu.guests => 'visits',
        CommunityMenu.dues => 'dues',
        CommunityMenu.booking => 'slots',
        CommunityMenu.forum => 'posts',
        _ => 'bulletins',
      };
      if (widget.menu == CommunityMenu.notifications
          ? changes.inbox(estate.id)
          : changes.affects(topic, estate.id) || changes.affects('access')) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  void afterSend(bool sent) {
    if (sent) {
      reload();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Kiriman disimpan. Akan dikirim saat terhubung.'),
      ),
    );
  }

  Future<List<RowData>> load() => switch (widget.menu) {
    CommunityMenu.guests => service.visits(estate),
    CommunityMenu.dues => service.dues(estate.id),
    CommunityMenu.booking => service.slots(estate.id),
    CommunityMenu.forum => service.discussions(estate.id, widget.thread?['id']),
    CommunityMenu.schedule => service.bulletins(estate.id, 'jadwal'),
    CommunityMenu.contacts => service.bulletins(estate.id, 'kontak'),
    CommunityMenu.announcements => service.bulletins(estate.id, 'pengumuman'),
    CommunityMenu.environment => service.bulletins(estate.id, 'lingkungan'),
    CommunityMenu.notifications => service.notifications(estate.id),
    CommunityMenu.weather =>
      estate.details['bmkg_adm4'] == null
          ? Future.value([])
          : weatherForecast(estate.details['bmkg_adm4']),
  };

  void reload() => setState(() {
    data = load();
  });

  Future<void> addGuest() async {
    final id = const Uuid().v4();
    var sent = false;
    final saved = await editEntry(
      context,
      title: 'Daftarkan tamu',
      fields: const [
        EntryField('Nama tamu'),
        EntryField('Tujuan kunjungan'),
        EntryField('Tanggal kunjungan', date: true),
      ],
      save: (fields) async {
        sent = await service.addVisit(id, estate.id, fields);
      },
    );
    if (mounted && saved) afterSend(sent);
  }

  Future<void> writePost() async {
    final id = const Uuid().v4();
    var sent = false;
    final thread = widget.thread;
    final saved = await editEntry(
      context,
      title: thread == null ? 'Mulai diskusi' : 'Tulis balasan',
      fields: [
        if (thread == null) const EntryField('Judul', maxLength: 120),
        const EntryField('Pesan', lines: 4, maxLength: 3000),
      ],
      save: (fields) async {
        sent = await service.post(
          id,
          estate.id,
          thread?['id'],
          thread == null ? fields.first : null,
          fields.last,
        );
      },
    );
    if (mounted && saved) afterSend(sent);
  }

  Future<void> confirmPayment(RowData due) async {
    String? proof;
    final saved = await editEntry(
      context,
      title: 'Konfirmasi pembayaran',
      extra: TransferPicker(update: (value) => proof = value),
      fields: const [EntryField('Referensi transfer', maxLength: 200)],
      save: (fields) =>
          service.confirmDue(estate.id, due['id'], fields.single, proof: proof),
    );
    if (mounted && saved) reload();
  }

  Future<void> change(Future<void> Function() action) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        final message = appError(e);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
          data = load();
        });
      }
    }
  }

  Future<void> toggleBooking(RowData slot) async {
    final mine = slot['mine'] == true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(mine ? 'Batalkan pemesanan?' : 'Pesan fasilitas?'),
        content: Text("${slot['facility']} · ${dateTime(slot['starts_at'])}"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya'),
          ),
        ],
      ),
    );
    if (mounted && accepted == true) {
      await change(
        () => mine
            ? service.cancelBooking(estate.id, slot['slot_id'])
            : service.bookSlot(estate.id, slot['slot_id']),
      );
    }
  }

  String dateTime(String raw) =>
      DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(raw).toLocal());
  String date(String raw) =>
      DateFormat('dd/MM/yyyy').format(DateTime.parse(raw));

  Widget card(
    String title,
    String detail, {
    Widget? action,
    VoidCallback? onTap,
  }) => Card(
    child: ListTile(
      title: Text(title),
      subtitle: Text(detail),
      onTap: onTap,
      trailing: action,
    ),
  );

  Widget phoneButton(String number) => IconButton(
    tooltip: 'Telepon $number',
    icon: const Icon(Icons.call_outlined),
    onPressed: () => openLink(context, Uri(scheme: 'tel', path: number)),
  );

  Widget rowCard(RowData row) {
    switch (widget.menu) {
      case CommunityMenu.guests:
        return card(
          row['guest_name'],
          "${row['purpose']} · ${date(row['visit_date'])}\n${row['arrived'] ? 'Sudah datang' : 'Menunggu kedatangan'}",
          action: staff && row['arrived'] != true
              ? IconButton(
                  tooltip: 'Catat kedatangan',
                  icon: const Icon(Icons.how_to_reg),
                  onPressed: saving
                      ? null
                      : () => change(
                          () => service.markArrived(estate.id, row['id']),
                        ),
                )
              : null,
        );
      case CommunityMenu.dues:
        return DueCard(
          row: row,
          day: billingDay(DateTime.now()),
          confirm: confirmPayment,
        );
      case CommunityMenu.booking:
        final mine = row['mine'] == true;
        final booked = row['booked'] == true;
        final started = !DateTime.parse(row['starts_at'])
            .isAfter(DateTime.now());
        return card(
          row['facility'],
          "${dateTime(row['starts_at'])} – ${dateTime(row['ends_at'])}\n${mine
              ? 'Pesanan saya'
              : booked
              ? 'Sudah dipesan'
              : started
              ? 'Sudah dimulai'
              : 'Tersedia'}",
          action: started || booked && !mine
              ? null
              : TextButton(
                  onPressed: saving ? null : () => toggleBooking(row),
                  child: Text(mine ? 'Batalkan' : 'Pesan'),
                ),
        );
      case CommunityMenu.forum:
        return card(
          row['title'] ?? 'Balasan',
          "${row['body']}\n${dateTime(row['created_at'])}",
          onTap: widget.thread == null
              ? () => openCommunity(
                  context,
                  estate,
                  CommunityMenu.forum,
                  thread: row,
                )
              : null,
        );
      case CommunityMenu.weather:
        return card(
          "${row['weather_desc']} · ${row['t']} °C",
          "${row['village'] ?? ''} · ${row['local_datetime']} (waktu setempat)\nKelembapan ${row['hu']}%",
        );
      case CommunityMenu.notifications:
        final target = switch (row['topic']) {
          'reports' => null,
          'bulletins' => CommunityMenu.announcements,
          'dues' => CommunityMenu.dues,
          'visits' => CommunityMenu.guests,
          'posts' => CommunityMenu.forum,
          _ => null,
        };
        return card(
          row['message'],
          dateTime(row['created_at']),
          action: row['unread'] == true
              ? const Badge(label: Text('Baru'))
              : null,
          onTap: target == null
              ? null
              : () => openCommunity(context, estate, target),
        );
      default:
        final phone = row['phone'] as String?;
        return card(
          row['title'],
          [
            row['body'],
            if (phone != null && phone.isNotEmpty) phone,
          ].where((s) => s != '').join('\n'),
          action: phone == null || phone.isEmpty ? null : phoneButton(phone),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    final managerPhone = estate.details['phone'] as String?;
    final showManager =
        menu == CommunityMenu.contacts &&
        managerPhone != null &&
        managerPhone.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.thread == null ? menu.title : 'Diskusi'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: reload,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (menu == CommunityMenu.dues && estate.role != 'security')
              OutlinedButton.icon(
                icon: const Icon(Icons.account_balance_outlined),
                label: const Text('Keuangan perumahan'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        FinanceView(service: service, estate: estate),
                  ),
                ),
              ),
            if (menu == CommunityMenu.notifications)
              NotificationSettings(sync: service.sync),
            if (menu == CommunityMenu.guests)
              FilledButton.icon(
                onPressed: addGuest,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Daftarkan tamu'),
              ),
            if (widget.thread case final thread?)
              card(thread['title'], thread['body']),
            if (menu == CommunityMenu.forum)
              FilledButton.icon(
                onPressed: writePost,
                icon: const Icon(Icons.edit_outlined),
                label: Text(
                  widget.thread == null ? 'Mulai diskusi' : 'Tulis balasan',
                ),
              ),
            if (menu == CommunityMenu.weather)
              const ListTile(
                title: Text('Prakiraan cuaca'),
                subtitle: Text(
                  'Sumber: BMKG (Badan Meteorologi, Klimatologi, dan Geofisika)',
                ),
              ),
            if (showManager)
              card(
                'Pengelola perumahan',
                managerPhone,
                action: phoneButton(managerPhone),
              ),
            RemoteSection(
              future: data,
              retry: reload,
              builder: (rows) {
                if (rows.isEmpty && !showManager) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      menu == CommunityMenu.weather &&
                              estate.details['bmkg_adm4'] == null
                          ? 'Kode wilayah cuaca belum diatur oleh pengelola.'
                          : widget.thread != null
                          ? 'Belum ada balasan.'
                          : 'Belum ada data ${menu.title.toLowerCase()} untuk ditampilkan.',
                    ),
                  );
                }
                if (menu == CommunityMenu.dues) {
                  return ResidentDues(
                    rows: rows,
                    confirm: confirmPayment,
                    receipt: (row) =>
                        saveReceipt(context, service.client, estate.id, row),
                  );
                }
                return Column(
                  children: [
                    if (menu == CommunityMenu.notifications &&
                        rows.any((e) => e['unread'] == true))
                      TextButton.icon(
                        onPressed: saving
                            ? null
                            : () => change(
                                () => service.markRead(
                                  estate.id,
                                  rows.first['id'],
                                ),
                              ),
                        icon: const Icon(Icons.done_all),
                        label: const Text('Tandai semua dibaca'),
                      ),
                    ...rows.map(rowCard),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
