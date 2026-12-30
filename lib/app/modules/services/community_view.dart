import 'dart:async';
import '../cctv/views/recordings.dart';
import '../cctv/views/storage.dart';
import '../gate/cases.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:uuid/uuid.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../widgets/archive_history.dart';
import '../../../widgets/complaint_view.dart';
import '../../../widgets/entry_form.dart';
import '../../../widgets/finance_view.dart';
import '../../../widgets/notification_settings.dart';
import '../../../widgets/open_link.dart';
import '../../../widgets/remote_section.dart';
import '../../../widgets/resident_dues.dart';
import '../../data/community_service.dart';
import '../../data/resident_service.dart';
import '../../services/auth_service.dart';
import '../gate/gate_view.dart';
import '../maintenance/maintenance_view.dart';
import '../home/controllers/home_controller.dart';
import '../laporan/controllers/laporan_controller.dart';
import 'amenity_details.dart';

part 'attention.dart';
part 'review_payment.dart';
part 'letters.dart';
part 'desk.dart';
part 'supply.dart';
part 'water.dart';
part 'water_forms.dart';
part 'facility_ledger.dart';
part 'decisions.dart';
part 'follow.dart';
part 'book.dart';
part 'parts.dart';
part 'clearing.dart';
part 'reconciliation.dart';
part 'handover.dart';
part 'tariff_schedules.dart';
part 'missed_dues.dart';

enum CommunityMenu {
  guests('Pos keamanan', Icons.shield_outlined),
  maintenance('Operasional', Icons.build_outlined),
  dues('Iuran', Icons.account_balance_wallet_outlined),
  booking('Booking', Icons.calendar_month_outlined),
  facilities('Daftar fasilitas', Icons.apartment_outlined),
  reservations('Riwayat reservasi', Icons.history),
  forum('Forum', Icons.forum_outlined),
  schedule('Jadwal sampah', Icons.recycling_outlined),
  contacts('Kontak darurat', Icons.support_agent),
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
  String? record,
}) {
  if (menu == CommunityMenu.maintenance) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MaintenanceView(
          service: Get.find<ResidentService>(),
          estate: estate,
          record: record,
        ),
      ),
    );
    return;
  }
  if (menu == CommunityMenu.guests) {
    openGate(context, estate);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CommunityView(
          estate: estate, menu: menu, thread: thread, record: record),
    ),
  );
}

class CommunityView extends StatefulWidget {
  const CommunityView({
    super.key,
    required this.estate,
    required this.menu,
    this.thread,
    this.record,
  });
  final Estate estate;
  final CommunityMenu menu;
  final RowData? thread;
  final String? record;
  @override
  State<CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<CommunityView> {
  late final service = Get.find<ResidentService>();
  late Future<List<RowData>> data = load();
  bool saving = false;
  bool unreadOnly = false;
  final List<int> cursors = [];
  String category = '', search = '';
  final refresh = AmenityRefresh();
  Estate get estate => widget.estate;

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
        CommunityMenu.reservations => 'reservations',
        CommunityMenu.facilities => 'facilities',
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
    refresh.cancel();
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
        CommunityMenu.guests || CommunityMenu.maintenance => Future.value([]),
        CommunityMenu.dues => service.dues(estate.id),
        CommunityMenu.booking =>
          refresh.watch(service.slots(estate.id), reload),
        CommunityMenu.reservations => refresh.watch(
            service.reservations(estate.id),
            reload,
          ),
        CommunityMenu.facilities => service.facilities(estate.id),
        CommunityMenu.forum =>
          service.discussions(estate.id, widget.thread?['id']),
        CommunityMenu.schedule => refresh.watch(
            service.bulletins(estate.id, 'jadwal'),
            reload,
          ),
        CommunityMenu.contacts => service.bulletins(estate.id, 'kontak'),
        CommunityMenu.announcements =>
          service.bulletins(estate.id, 'pengumuman'),
        CommunityMenu.environment => service.bulletins(estate.id, 'lingkungan'),
        CommunityMenu.notifications =>
          service.notifications(estate.id, before: cursors.lastOrNull),
        CommunityMenu.weather => estate.details['bmkg_adm4'] == null
            ? Future.value([])
            : weatherForecast(estate.details['bmkg_adm4']),
      };

  void reload() => setState(() {
        data = load();
      });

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
      extra: Column(children: [
        const Text(
            'Untuk pembayaran bertahap, masukkan nominal tahap ini dan referensi berbeda setiap kali transfer. Jika satu transfer membayar beberapa tagihan, masukkan referensi yang sama pada setiap tagihan terkait.'),
        TransferPicker(update: (value) => proof = value)
      ]),
      fields: [
        const EntryField('Referensi transfer', maxLength: 200),
        EntryField('Nominal untuk tagihan ini (Rp)',
            value: due['amount'].toString(), validate: (v) {
          final n = int.tryParse(v);
          return n == null || n < 1 || n > due['amount']
              ? 'Isi 1 sampai ${due["amount"]} rupiah.'
              : null;
        })
      ],
      save: (fields) => service.confirmDue(estate.id, due['id'], fields.first,
          proof: proof,
          amount: int.parse(fields.last),
          expected: due['amount']),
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
        content: Text(
          [
            slot['facility'],
            slotTime(slot),
            if (!mine && slot['approval'] == true)
              'Perlu persetujuan pengelola.',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => context.popIfCurrent(false),
            child: const Text('Kembali'),
          ),
          TextButton(
            onPressed: () => context.popIfCurrent(true),
            child: const Text('Ya'),
          ),
        ],
      ),
    );
    if (mounted && accepted == true && context.isCurrentRoute) {
      await change(
        () => mine
            ? service.cancelBooking(estate.id, slot['slot_id'])
            : service.bookSlot(estate.id, slot['slot_id']),
      );
    }
  }

  String dateTime(String raw) =>
      DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(raw).toLocal());
  Widget card(
    String title,
    String detail, {
    Widget? action,
    VoidCallback? onTap,
  }) =>
      Card(
        child: ListTile(
          title: Text(title),
          subtitle: Text(detail),
          onTap: onTap,
          trailing: action,
        ),
      );

  Widget? phoneButton(String? value) {
    final number = dialNumber(value);
    if (number == null) return null;
    return IconButton(
      tooltip: 'Telepon $number',
      icon: const Icon(Icons.call_outlined),
      onPressed: () => openLink(context, Uri(scheme: 'tel', path: number)),
    );
  }

  Future<void> review(RowData row, String decision) async {
    final saved = await editEntry(
      context,
      title: switch (decision) {
        'approved' => 'Setujui reservasi',
        'rejected' => 'Tolak reservasi',
        _ => 'Batalkan reservasi',
      },
      extra: ListTile(
        title: Text(row['facility']),
        subtitle: Text("${row['name']}\n${slotTime(row)}"),
      ),
      submit: 'Konfirmasi',
      fields: [
        if (decision != 'approved')
          const EntryField('Alasan', maxLength: 300, lines: 3),
      ],
      save: (fields) => service.reviewReservation(
        estate.id,
        row['id'],
        decision,
        fields.firstOrNull ?? '',
      ),
    );
    if (mounted && saved) reload();
  }

  Widget reservation(RowData row) {
    final owner = estate.role == 'owner';
    final status = row['status'];
    final mine = row['mine'] == true;
    final upcoming = DateTime.parse(row['starts_at']).isAfter(DateTime.now());
    final actions = [
      if (owner && upcoming && status == 'pending') ...[
        TextButton(
          onPressed: () => review(row, 'approved'),
          child: const Text('Setujui'),
        ),
        TextButton(
          onPressed: () => review(row, 'rejected'),
          child: const Text('Tolak'),
        ),
      ],
      if (upcoming &&
          (mine && (status == 'pending' || status == 'approved') ||
              owner && status == 'approved'))
        TextButton(
          onPressed: saving
              ? null
              : () => mine ? toggleBooking(row) : review(row, 'cancelled'),
          child: const Text('Batalkan'),
        ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row['facility'],
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(slotTime(row)),
            if (owner) Text(mine ? 'Pesanan saya' : row['name']),
            const SizedBox(height: 8),
            Text(
              reservationLabels[status] ?? 'Belum diketahui',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if ((row['reason'] ?? '') != '') Text(row['reason']),
            if (actions.isNotEmpty) Wrap(children: actions),
          ],
        ),
      ),
    );
  }

  Widget rowCard(RowData row) {
    switch (widget.menu) {
      case CommunityMenu.dues:
        return DueCard(
          row: row,
          day: billingDay(DateTime.now()),
          confirm: confirmPayment,
          history: (r) => _parts(context, service.client, estate.id, r),
        );
      case CommunityMenu.facilities:
        return card(row['name'], facilityInfo(row));
      case CommunityMenu.reservations:
        return reservation(row);
      case CommunityMenu.booking:
        final mine = row['mine'] == true;
        final booked = row['booked'] == true;
        final started =
            !DateTime.parse(row['starts_at']).isAfter(DateTime.now());
        final info = facilityInfo(row);
        return card(
          row['facility'],
          [
            slotTime(row),
            if (info.isNotEmpty) info,
            if (mine && started)
              row['status'] == 'pending'
                  ? 'Permintaan kedaluwarsa'
                  : 'Sedang berlangsung'
            else if (mine)
              "Pesanan saya · ${reservationLabels[row['status']] ?? 'Disetujui'}"
            else if (row['offer_until'] != null)
              'Giliran Anda sampai ${_facilityWhen(row["offer_until"])}'
            else if (booked)
              'Sudah dipesan'
            else if (started)
              'Sudah dimulai'
            else
              'Tersedia',
          ].join('\n'),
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
        final fresh = row['unread'] == true;
        return Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(row['message']),
                subtitle: Text(
                  "${_topics[row['topic']] ?? 'Informasi'} · ${dateTime(row['created_at'])}",
                ),
                trailing: fresh ? const Badge(label: Text('Baru')) : null,
                onTap: () => openAttention(context, estate, row),
              ),
              if (fresh)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.done_all),
                    label: const Text('Tandai dibaca'),
                    onPressed: saving
                        ? null
                        : () => change(
                              () => service.readOne(estate.id, row['id']),
                            ),
                  ),
                ),
            ],
          ),
        );
      default:
        final phone = row['phone'] as String?;
        return card(
          row['title'],
          [
            if (row['offline'] != null)
              'Luring · Disimpan ${row["offline"]}. Periksa ulang saat terhubung.',
            if ((row['condition'] ?? '') != '') row['condition'],
            if (widget.menu == CommunityMenu.schedule) pickupSummary(row),
            row['body'] ?? '',
            if (widget.menu == CommunityMenu.environment &&
                row['created_at'] != null)
              "Diperbarui ${amenityTime(row['created_at'])}",
            if (phone != null && phone.isNotEmpty) phone,
          ].where((s) => s != '').join('\n'),
          action: phoneButton(phone),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    final managerPhone = estate.details['phone'] as String?;
    final showManager = menu == CommunityMenu.contacts &&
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
            if ([
              CommunityMenu.booking,
              CommunityMenu.facilities,
              CommunityMenu.reservations
            ].contains(menu))
              OutlinedButton.icon(
                  onPressed: () => openDesk(context, estate, 'facility'),
                  icon: const Icon(Icons.hourglass_bottom),
                  label: const Text('Daftar tunggu dan deposit')),
            if (menu == CommunityMenu.booking)
              Wrap(
                spacing: 8,
                children: [
                  for (final target in [
                    CommunityMenu.facilities,
                    CommunityMenu.reservations,
                  ])
                    OutlinedButton.icon(
                      icon: Icon(target.icon),
                      label: Text(target.title),
                      onPressed: () => openCommunity(context, estate, target),
                    ),
                ],
              ),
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
            if (menu == CommunityMenu.notifications) ...[
              ExpansionTile(
                title: const Text('Pengaturan notifikasi'),
                children: [NotificationSettings(sync: service.sync)],
              ),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari notifikasi',
                ),
                onChanged: (value) =>
                    setState(() => search = value.trim().toLowerCase()),
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  DropdownButton<String>(
                    value: category,
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Semua kategori'),
                      ),
                      for (final name in _topics.values.toSet())
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (value) =>
                        setState(() => category = value ?? ''),
                  ),
                  FilterChip(
                    label: const Text('Belum dibaca'),
                    selected: unreadOnly,
                    onSelected: (value) => setState(() => unreadOnly = value),
                  ),
                ],
              ),
            ],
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
                    rows: widget.record == null
                        ? rows
                        : rows.where((r) => r['id'] == widget.record).toList(),
                    confirm: confirmPayment,
                    history: (r) =>
                        _parts(context, service.client, estate.id, r),
                    receipt: (row) =>
                        saveReceipt(context, service.client, estate.id, row),
                  );
                }
                final isInbox = menu == CommunityMenu.notifications;
                final selected = !isInbox
                    ? rows
                    : rows
                        .where(
                          (r) =>
                              (!unreadOnly || r['unread'] == true) &&
                              (category.isEmpty ||
                                  _topics[r['topic']] == category) &&
                              r['message'].toString().toLowerCase().contains(
                                    search,
                                  ),
                        )
                        .toList();
                final unread = rows.where((r) => r['unread'] == true).length;
                return Column(
                  children: [
                    if (isInbox)
                      Text(
                          '$unread belum dibaca di halaman ${cursors.length + 1}'),
                    if (isInbox)
                      Wrap(children: [
                        if (cursors.isNotEmpty)
                          TextButton(
                              onPressed: () {
                                cursors.removeLast();
                                reload();
                              },
                              child: const Text('Lebih baru')),
                        if (rows.isNotEmpty && rows.last['more'] == true)
                          TextButton(
                              onPressed: () {
                                cursors.add(rows.last['id']);
                                reload();
                              },
                              child: const Text('Lebih lama')),
                      ]),
                    if (isInbox &&
                        cursors.isEmpty &&
                        search.isEmpty &&
                        category.isEmpty &&
                        unread > 0)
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
                    if (selected.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Tidak ada pesan yang cocok.'),
                      ),
                    ...selected.map(rowCard),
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
