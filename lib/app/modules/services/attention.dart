part of 'community_view.dart';

const _topics = {
  'dues': 'Iuran',
  'reports': 'Laporan',
  'visits': 'Keamanan',
  'vehicles': 'Keamanan',
  'emergencies': 'Keamanan',
  'shifts': 'Keamanan',
  'reservations': 'Reservasi',
  'maintenance': 'Tiket',
  'bulletins': 'Informasi',
  'posts': 'Forum',
  'letters': 'Surat warga',
  'desk': 'Layanan',
  'finance': 'Tindak lanjut',
};
const _levels = {
  'emergency': 'Darurat',
  'urgent': 'Mendesak',
  'action': 'Perlu tindakan',
  'monitor': 'Pantau',
};
final _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

void openAttention(BuildContext context, Estate estate, RowData row) {
  if (!context.isCurrentRoute) return;
  final topic = row['topic'];
  if (estate.role == 'owner' &&
      topic == 'dues' &&
      (row['kind'] == 'missed_dues' || row['section'] == 'missed_dues')) {
    openTariffSchedules(context, estate, pendingOnly: true);
    return;
  }
  final record = (topic == 'dues' || topic == 'maintenance') &&
          row['section'] is String &&
          (row['section'] as String).isNotEmpty
      ? row['section'] as String
      : null;
  if (topic == 'finance') {
    openFollow(context, estate, focus: row['section'] ?? row['kind']);
    return;
  }
  if (topic == 'desk') {
    final section = row['section'] as String?;
    openDesk(
        context,
        estate,
        section?.isNotEmpty == true
            ? section
            : ['meeting', 'stock', 'utility'].any((prefix) =>
                    (row['kind'] ?? '').toString().startsWith(prefix))
                ? row['kind']
                : null);
    return;
  }
  if (topic == 'letters') {
    openLetters(context, estate);
    return;
  }
  if (_topics[topic] == 'Keamanan') {
    final route = (row['section'] ?? '').toString();
    if (route == 'storage') {
      openStorage(context, estate);
      return;
    }
    final kind = (row['kind'] ?? '').toString();
    if (route.startsWith('case:') || kind.startsWith('case_')) {
      openCases(context, estate,
          id: route.startsWith('case:') ? route.substring(5) : '',
          filter: kind == 'case_late'
              ? 'late'
              : kind == 'case_open'
                  ? 'active'
                  : '');
      return;
    }
    final patrol = topic == 'shifts' &&
        (row['section'] == 'patrol' ||
            (row['kind'] ?? '').toString().startsWith('patrol_'));
    openGate(context, estate, patrol ? 'patrol' : topic);
    return;
  }
  if (estate.role == 'owner' &&
      row['kind'] != 'rate' &&
      (topic == 'dues' || topic == 'reports')) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ManagementList(
            estate: estate, topic: topic, kind: row['kind'], record: record),
      ),
    );
    return;
  }
  if (topic == 'reports') {
    final home = Get.find<HomeController>();
    home.selectedEstate.value = estate.id;
    Get.find<LaporanController>().filter.value =
        row['kind'] == 'rate' ? 'Belum dinilai' : 'Semua';
    home.selectedIndex.value = 1;
    Navigator.of(context).popUntil((route) => route.isFirst);
    return;
  }
  final menu = switch (topic) {
    'bulletins' => switch (row['section']) {
        'jadwal' => CommunityMenu.schedule,
        'kontak' => CommunityMenu.contacts,
        'lingkungan' => CommunityMenu.environment,
        _ => CommunityMenu.announcements,
      },
    'reservations' => CommunityMenu.reservations,
    'maintenance' => CommunityMenu.maintenance,
    'dues' => CommunityMenu.dues,
    'posts' => CommunityMenu.forum,
    _ => null,
  };
  if (menu != null) openCommunity(context, estate, menu, record: record);
}

class PriorityPanel extends StatefulWidget {
  const PriorityPanel({
    super.key,
    required this.estate,
    required this.future,
    required this.retry,
  });
  final Estate estate;
  final Future<List<RowData>> future;
  final VoidCallback retry;
  @override
  State<PriorityPanel> createState() => _PriorityPanelState();
}

class _PriorityPanelState extends State<PriorityPanel> {
  bool expanded = false;
  Widget entry(RowData row) {
    final color = switch (row['level']) {
      'emergency' => const Color(0xffa72b2b),
      'urgent' => const Color(0xff934010),
      'action' => const Color(0xff126048),
      _ => const Color(0xff365876),
    };
    final date = DateTime.tryParse(row['date'] ?? '');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: CircleAvatar(
        radius: 17,
        backgroundColor: color,
        foregroundColor: Colors.white,
        child: FittedBox(child: Text("${row['count']}")),
      ),
      title: Text(
        row['title'],
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        [
          _levels[row['level']] ?? 'Pantau',
          if (row['amount'] != null) _rupiah.format(row['amount']),
          if (date != null) DateFormat('dd/MM/yyyy').format(date),
        ].join(' · '),
        style: TextStyle(color: color, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: () => openAttention(context, widget.estate, row),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Prioritas',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              FutureBuilder<List<RowData>>(
                future: widget.future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: widget.retry,
                      child: const Text('Prioritas gagal dimuat. Coba lagi'),
                    );
                  }
                  final rows = snapshot.data;
                  if (rows == null) return const LinearProgressIndicator();
                  if (rows.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Text(
                          'Tidak ada yang perlu ditindaklanjuti saat ini.'),
                    );
                  }
                  return Column(
                    children: [
                      ...rows.take(expanded ? rows.length : 3).map(entry),
                      if (rows.length > 3)
                        TextButton(
                          onPressed: () => setState(() => expanded = !expanded),
                          child: Text(
                            expanded
                                ? 'Ringkas prioritas'
                                : 'Lihat ${rows.length - 3} kelompok lainnya',
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      );
}

// The normal mobile reports and dues views are personal. A manager's board
// needs the estate-wide records, including other residents' pending items.
class _ManagementList extends StatefulWidget {
  const _ManagementList(
      {required this.estate, required this.topic, this.kind, this.record});
  final String? record;
  final Estate estate;
  final String topic;
  final String? kind;
  @override
  State<_ManagementList> createState() => _ManagementState();
}

class _ManagementState extends State<_ManagementList> {
  final service = Get.find<ResidentService>();
  late final StreamSubscription<Changes> subscription;
  late Future<List<RowData>> data = load();
  bool get dues => widget.topic == 'dues';
  Future<List<RowData>> load() => service.client.rows(
        '${estatePath(widget.estate.id)}/management/${widget.topic}',
      );
  void reload() => setState(() {
        data = load();
      });
  @override
  void initState() {
    super.initState();
    subscription = service.sync.updates.listen((e) {
      if (e.affects(widget.topic, widget.estate.id) ||
          e.affects('access') ||
          (!dues &&
              (e.affects('maintenance', widget.estate.id) ||
                  e.affects('desk', widget.estate.id)))) {
        reload();
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  bool matches(RowData row) {
    if (!dues) {
      if (widget.kind == null) return true;
      if (widget.kind == 'escalated') {
        return matchesReport(row, 'Dieskalasikan');
      }
      return (row['escalated'] ?? 0) == 0 &&
          row['ticket_id'] == null &&
          row['status'] ==
              (widget.kind == 'reports_new' ? 'Menunggu' : 'Diproses');
    }
    if (widget.record != null) return row['id'] == widget.record;
    if (widget.kind == null) return true;
    if (row['paid_at'] != null) return false;
    if (widget.kind == 'verify') return row['due_confirmations'] != null;
    if (row['due_confirmations'] != null) return false;
    final days = DateTime.parse("${row['due_date']}T00:00:00Z")
        .difference(billingDay(DateTime.now()))
        .inDays;
    return switch (widget.kind) {
      'late_dues' => days < 0,
      'today_dues' => days == 0,
      'upcoming' => days > 0 && days <= 3,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(dues ? 'Iuran warga' : 'Laporan warga'),
          actions: [
            if (dues && widget.estate.role == 'owner')
              IconButton(
                  onPressed: () => openTariffSchedules(context, widget.estate),
                  tooltip: 'Jadwal iuran bulanan',
                  icon: const Icon(Icons.calendar_month_outlined)),
            IconButton(
              onPressed: reload,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: RemoteSection(
            future: data,
            retry: reload,
            builder: (all) {
              final rows = all.where(matches).toList();
              return ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: rows.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      children: [
                        Text('${widget.estate.name} · ${rows.length} entri'),
                        if (!dues)
                          QualityButton(
                              service: service, estate: widget.estate.id),
                        if (!dues || widget.estate.role == 'owner')
                          TextButton.icon(
                            onPressed: () => openLink(
                              context,
                              service.client.base
                                  .resolve(dues ? '/iuran/' : '/laporan/')
                                  .replace(
                                queryParameters: {
                                  'estate': widget.estate.id,
                                  if (widget.kind != null)
                                    'focus': widget.kind!,
                                },
                              ),
                            ),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Tindak lanjuti di portal web'),
                          ),
                      ],
                    );
                  }
                  final row = rows[i - 1];
                  return Card(
                    child: ListTile(
                      onTap: dues
                          ? () async {
                              await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => PaymentReview(
                                          estate: widget.estate,
                                          row: row,
                                          service: service)));
                              if (mounted) reload();
                            }
                          : () async {
                              await openReport(
                                context,
                                service,
                                widget.estate.id,
                                row,
                                owner: true,
                              );
                              if (mounted) reload();
                            },
                      title: Text(row['title']),
                      subtitle: dues
                          ? Text(
                              "${row['name']} · ${row['paid_at'] == null && (row['part_paid'] ?? 0) > 0 ? 'Sisa ' : ''}${_rupiah.format(row['paid_at'] == null ? row['amount'] : row['total'] ?? row['amount'])}\n${dueStatus(row)} · ${row['due_date']}",
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${row['reporter']} · ${row['location']} · ${row['status']}\n${row['description']}",
                                ),
                                if (row['cycle'] != null)
                                  ReportSummary(row: row),
                                if (row['category'] == 'Keamanan' &&
                                    widget.estate.role == 'owner')
                                  VideoButton(
                                      estate: widget.estate,
                                      source: "report:${row['id']}"),
                                if (row['category'] == 'Keamanan' &&
                                    widget.estate.role == 'owner')
                                  CaseButton(
                                      estate: widget.estate,
                                      source: "report:${row['id']}"),
                              ],
                            ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
}
