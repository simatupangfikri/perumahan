part of 'home_view.dart';

String _role(Estate estate) => switch ((estate.role, estate.duty)) {
      ('security', 'coordinator') => 'Koordinator keamanan',
      ('resident', 'treasurer') => 'Bendahara',
      ('resident', 'auditor') => 'Auditor',
      ('resident', 'secretary') => 'Sekretaris',
      _ => estate.roleLabel,
    };

class _MenuItem {
  const _MenuItem(this.id, this.label, this.icon, this.open,
      [this.keywords = '']);
  final String id, label, keywords;
  final IconData icon;
  final void Function(BuildContext) open;
}

typedef _Catalog = Map<String, List<_MenuItem>>;

_Catalog _catalog(Estate estate, bool admin) {
  final owner = estate.role == 'owner';
  final resident = owner || estate.role == 'resident';
  final guard = estate.role == 'security';
  final finances = resident && estate.canSeeDues;
  _MenuItem community(CommunityMenu menu, [String keywords = '']) => _MenuItem(
      menu.name,
      menu.title,
      menu.icon,
      (c) => openCommunity(c, estate, menu),
      keywords);
  _MenuItem desk(String section, String label, IconData icon,
          [String keywords = '']) =>
      _MenuItem(
          section, label, icon, (c) => openDesk(c, estate, section), keywords);
  _MenuItem gate(String topic, String label, IconData icon,
          [String keywords = '']) =>
      _MenuItem(
          topic, label, icon, (c) => openGate(c, estate, topic), keywords);
  _MenuItem tab(int index, String label, IconData icon) => _MenuItem(
      'tab$index',
      label,
      icon,
      (_) => Get.find<HomeController>().selectedIndex.value = index);
  const communityGroup = 'Komunitas dan administrasi';
  final groups = <String, List<_MenuItem>>{
    if (resident)
      'Keuangan': [
        community(CommunityMenu.dues, 'tagihan bayar tunggakan'),
        if (owner)
          _MenuItem(
              'tariff',
              'Jadwal iuran bulanan',
              Icons.calendar_month_outlined,
              (c) => openTariffSchedules(c, estate),
              'terlewat pratinjau tarif'),
        if (finances) ...[
          _MenuItem(
              'verify',
              estate.duty == 'auditor'
                  ? 'Periksa iuran warga'
                  : 'Verifikasi iuran warga',
              Icons.fact_check_outlined,
              (c) => openPaymentList(c, estate),
              'pembayaran'),
          _MenuItem('follow', 'Pusat tindak lanjut', Icons.assignment_outlined,
              (c) => openFollow(c, estate), 'tugas tunggakan pengingat'),
          _MenuItem(
              'book',
              'Rekonsiliasi dan tutup buku',
              Icons.account_balance_outlined,
              (c) => openBook(c, estate),
              'bank transfer mutasi'),
        ],
        desk('balance', 'Tarif, cicilan dan saldo', Icons.wallet_outlined),
        desk('utility', 'Meter air', Icons.water_drop_outlined),
      ],
    'Keamanan lingkungan': [
      gate('visits', guard ? 'Tamu & QR' : 'Pos keamanan',
          Icons.shield_outlined, 'tamu qr pos keamanan kunjungan'),
      gate('vehicles', 'Kendaraan', Icons.directions_car_outlined,
          'mobil motor'),
      if (owner || guard) ...[
        gate('shifts', 'Jadwal piket', Icons.event_note_outlined),
        gate('patrol', 'Patroli', Icons.route_outlined,
            'rute titik pemeriksaan'),
      ],
      _MenuItem('cases', 'Kasus keamanan', Icons.folder_special_outlined,
          (c) => openCases(c, estate), 'insiden'),
      gate('emergencies', 'Riwayat darurat', Icons.sos, 'sos'),
      community(CommunityMenu.contacts, 'telepon'),
      tab(2, 'CCTV', Icons.videocam_outlined),
      if (canReviewVideo(estate))
        _MenuItem('video', 'Rekaman & arsip', Icons.video_library_outlined,
            (c) => openRecordings(c, estate), 'cctv'),
      if (owner)
        _MenuItem('storage', 'Penyimpanan CCTV', Icons.storage_outlined,
            (c) => openStorage(c, estate), 'retensi'),
    ],
    'Laporan dan pekerjaan': [
      tab(1, 'Daftar laporan', Icons.assignment_outlined),
      _MenuItem('incident', 'Laporan Keamanan', Icons.report_outlined,
          (c) => createReport(c, estate.id, 'Keamanan'), 'bahaya gangguan'),
      _MenuItem('waste', 'Laporan Sampah', Icons.delete_outline,
          (c) => createReport(c, estate.id, 'Sampah')),
      _MenuItem(
          'repair',
          'Infrastruktur',
          Icons.construction,
          (c) => createReport(c, estate.id, 'Infrastruktur'),
          'laporan jalan rusak'),
      community(
          CommunityMenu.maintenance, 'aset tiket pemeliharaan teknisi vendor'),
      if (owner || (resident && estate.duty == 'treasurer'))
        desk('stock', 'Persediaan dan pengadaan', Icons.inventory_2_outlined,
            'stok vendor'),
    ],
    'Fasilitas dan lingkungan': [
      community(CommunityMenu.booking, 'reservasi fasilitas'),
      community(CommunityMenu.reservations, 'booking'),
      community(CommunityMenu.facilities),
      desk('facility', 'Reservasi dan deposit', Icons.savings_outlined),
      community(CommunityMenu.schedule),
      community(CommunityMenu.weather),
      community(CommunityMenu.environment),
    ],
    communityGroup: [
      desk('parcel', 'Layanan perumahan', Icons.room_service_outlined,
          'paket di pos'),
      desk('meeting', 'Agenda dan suara', Icons.groups_outlined,
          'rapat notulen keputusan'),
      if (resident)
        _MenuItem('letters', 'Surat warga', Icons.description_outlined,
            (c) => openLetters(c, estate), 'dokumen'),
      if (owner) ...[
        desk('people', 'Penghuni dan undangan', Icons.group_add_outlined,
            'rumah'),
        _MenuItem('handover', 'Serah terima penghuni', Icons.swap_horiz,
            (c) => openHandovers(c, estate), 'pindah rumah kewajiban'),
      ],
      community(CommunityMenu.forum),
      community(CommunityMenu.announcements),
    ],
    'Akun': [
      if (admin)
        _MenuItem(
            'platform',
            'Admin platform',
            Icons.monitor_heart_outlined,
            (c) => Navigator.of(c).push(MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Admin platform')),
                    body: const _AdminOverview())))),
      community(CommunityMenu.notifications, 'pesan'),
      tab(3, 'Profil', Icons.person_outline),
      _MenuItem(
          'account',
          'Keamanan akun',
          Icons.lock_outline,
          (c) => openSecurity(c, Get.find<GoClient>()),
          'kata sandi sesi perangkat autentikator'),
    ],
  };
  if (resident && estate.duty == 'secretary') {
    final communityItems = groups.remove(communityGroup)!;
    return {communityGroup: communityItems, ...groups};
  }
  return groups;
}

List<_MenuItem> _shortcuts(Estate estate, _Catalog catalog) {
  final ids = switch ((estate.role, estate.duty)) {
    ('owner', _) => ['tariff', 'verify', 'people', 'follow'],
    ('security', 'coordinator') => ['cases', 'patrol', 'shifts', 'video'],
    ('security', _) => ['visits', 'shifts', 'patrol', 'cases'],
    ('resident', 'treasurer') => ['verify', 'book', 'stock', 'follow'],
    ('resident', 'auditor') => ['verify', 'book', 'follow', 'dues'],
    ('resident', 'secretary') => [
        'letters',
        'meeting',
        'announcements',
        'forum'
      ],
    _ => ['dues', 'visits', 'booking', 'incident'],
  };
  final byId = {
    for (final item in catalog.values.expand((items) => items)) item.id: item
  };
  return [
    for (final id in ids)
      if (byId[id] case final item?) item
  ];
}

// Resolve the selection against current permissions, including changes received
// over the live stream while the directory was open.
Future<void> _showDirectory(
    BuildContext context, Estate estate, bool admin) async {
  final home = Get.find<HomeController>();
  final generation = home.service.client.generation;
  final id = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => _Directory(estate, _catalog(estate, admin))));
  if (!context.mounted ||
      id == null ||
      !context.isCurrentRoute ||
      home.isClosed) {
    return;
  }
  final future = home.account;
  ResidentAccount? current;
  try {
    current = await future;
  } catch (_) {
    // The home view handles the failed refresh. Do not use cached permissions.
  }
  if (!context.mounted ||
      !context.isCurrentRoute ||
      home.isClosed ||
      generation != home.service.client.generation) {
    return;
  }
  final estates = current?.estates ?? [];
  final active =
      estates.where((e) => e.id == home.selectedEstate.value).firstOrNull ??
          estates.firstOrNull;
  if (future == home.account &&
      active != null &&
      active.id == estate.id &&
      active.role == estate.role &&
      active.duty == estate.duty) {
    final items =
        _catalog(active, current!.admin).values.expand((group) => group);
    final match = items.where((item) => item.id == id).firstOrNull;
    if (match != null) {
      match.open(context);
      return;
    }
  }
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text(
          'Akses berubah. Buka kembali menu untuk melihat layanan yang tersedia.')));
}

class _Directory extends StatefulWidget {
  const _Directory(this.estate, this.groups);
  final Estate estate;
  final _Catalog groups;
  @override
  State<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends State<_Directory> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String query = '';
  @override
  Widget build(BuildContext context) {
    final terms = query.trim().toLowerCase().split(RegExp(r'\s+'));
    final results = <Widget>[];
    for (final group in widget.groups.entries) {
      final items = group.value.where((item) {
        final text =
            '${group.key} ${item.label} ${item.keywords}'.toLowerCase();
        return terms.every(text.contains);
      });
      if (items.isEmpty) continue;
      results.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Semantics(
              header: true,
              child: Text(group.key,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: Color(0xff125b48))))));
      results.add(Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final item in items)
              ListTile(
                leading: Icon(item.icon, color: const Color(0xff176b55)),
                title: Text(item.label),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.popIfCurrent(item.id),
              )
          ])));
    }
    return Scaffold(
        backgroundColor: const Color(0xfff5f8f6),
        appBar: AppBar(title: const Text('Semua menu')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          child: SearchBar(
                            controller: search,
                            hintText: 'Cari menu',
                            leading: const Icon(Icons.search),
                            elevation: const WidgetStatePropertyAll(0),
                            onChanged: (value) => setState(() => query = value),
                            trailing: [
                              if (query.isNotEmpty)
                                IconButton(
                                    tooltip: 'Hapus pencarian',
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      search.clear();
                                      setState(() => query = '');
                                    })
                            ],
                          )),
                      Expanded(
                          child: ListView(
                              key: ValueKey(query),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              children: [
                            Text(
                                '${widget.estate.name} · ${_role(widget.estate)}'),
                            if (results.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 36),
                                  child: Text(
                                      'Menu tidak ditemukan. Coba kata lain.',
                                      textAlign: TextAlign.center)),
                            ...results,
                          ])),
                    ])))));
  }
}
