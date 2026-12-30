import 'dart:async';
import '../../../../widgets/sync_status.dart';
import '../../../../widgets/account_security_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../../widgets/remote_section.dart';
import '../../../data/community_service.dart';
import '../../../data/resident_service.dart';
import '../../cctv/controllers/cctv_controller.dart';
import '../../cctv/views/cctv_view.dart';
import '../../laporan/controllers/laporan_controller.dart';
import '../../laporan/views/laporan_view.dart';
import '../../../services/auth_service.dart';
import '../../profil/controllers/profil_controller.dart';
import '../../profil/views/profil_view.dart';
import '../../services/amenity_details.dart';
import '../../services/community_view.dart';
import '../../gate/gate_view.dart';
import '../../gate/emergency.dart';
import '../controllers/home_controller.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  Future<void> _refresh() async {
    Get.find<LaporanController>().invalidate();
    Get.find<CctvController>().reload();
    controller.refreshAccount();
    try {
      await controller.account;
    } catch (_) {
      // The account builder shows the error and retry button.
    }
  }

  AppBar _appBar(BuildContext context) =>
      AppBar(title: const Text('Perumahan'), actions: [
        IconButton(
            tooltip: 'Muat ulang data',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh),
        IconButton(
            tooltip: 'Keluar dari akun',
            icon: const Icon(Icons.logout),
            onPressed: () => Get.find<ProfilController>().logout(context)),
      ]);

  @override
  Widget build(BuildContext context) => GetBuilder<HomeController>(
      builder: (c) => FutureBuilder<ResidentAccount>(
          future: c.account,
          builder: (context, snapshot) {
            final account = snapshot.data;
            if (account == null || account.estates.isEmpty) {
              final Widget state;
              if (snapshot.connectionState != ConnectionState.done) {
                state = const CircularProgressIndicator();
              } else if (snapshot.hasError) {
                state = Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(appError(snapshot.error!)),
                  TextButton(
                      onPressed: c.refreshAccount,
                      child: const Text('Coba lagi')),
                ]);
              } else {
                state = Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                      'Akun ini belum memiliki keanggotaan aktif. Hubungi pengelola perumahan.'),
                  TextButton(
                      onPressed: () =>
                          openSecurity(context, Get.find<GoClient>()),
                      child: const Text('Keamanan akun')),
                  FilledButton(
                      onPressed: () => c.invite(context),
                      child: const Text('Terima undangan')),
                ]);
              }
              return Scaffold(
                  appBar: _appBar(context),
                  body: Center(
                      child: Padding(
                          padding: const EdgeInsets.all(24), child: state)));
            }
            return Obx(() {
              final estate = account.estates.firstWhere(
                  (e) => e.id == c.selectedEstate.value,
                  orElse: () => account.estates.first);
              final index = c.selectedIndex.value;
              return Scaffold(
                backgroundColor: const Color(0xFFF6F8F7),
                body: RefreshIndicator(
                    onRefresh: _refresh,
                    child: SafeArea(
                        child: Column(children: [
                      SyncStatus(c.service.sync),
                      if (account.estates.length > 1)
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: DropdownButton<String>(
                                value: estate.id,
                                isExpanded: true,
                                items: [
                                  for (final e in account.estates)
                                    DropdownMenuItem(
                                        value: e.id,
                                        child:
                                            Text('${e.name} · ${e.roleLabel}')),
                                ],
                                onChanged: (id) {
                                  Get.find<CctvController>().query.value = '';
                                  Get.find<CctvController>().status.value =
                                      'Semua';
                                  Get.find<LaporanController>().filter.value =
                                      'Semua';
                                  c.selectedEstate.value = id;
                                })),
                      EmergencyBanner(
                          key: ValueKey('sos-${estate.id}'),
                          estate: estate,
                          open: () => openGate(context, estate, 'emergencies')),
                      Expanded(
                          child: IndexedStack(
                              key: ValueKey(estate.id),
                              index: index,
                              children: [
                            _Dashboard(account: account, estate: estate),
                            LaporanView(estate: estate),
                            CctvView(estate: estate),
                            ProfilView(account: account, estate: estate),
                          ])),
                    ]))),
                bottomNavigationBar: NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (i) => c.selectedIndex.value = i,
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0x1F176B55),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.assignment_outlined),
                      selectedIcon: Icon(Icons.assignment),
                      label: 'Laporan',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.videocam_outlined),
                      selectedIcon: Icon(Icons.videocam),
                      label: 'CCTV',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: 'Profil',
                    ),
                  ],
                ),
              );
            });
          }));
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({required this.account, required this.estate});
  final ResidentAccount account;
  final Estate estate;

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  static const primaryColor = Color(0xFF176B55);
  final pickupRefresh = AmenityRefresh();
  Future<List<RowData>> loadPickups() => pickupRefresh.watch(
      load('jadwal'),
      () => setState(() {
            pickups = loadPickups();
          }));

  Future<List<RowData>> load(String kind) =>
      Get.find<ResidentService>().bulletins(widget.estate.id, kind);
  late final service = Get.find<ResidentService>();
  late Future<int> unread = service.unread(widget.estate.id);
  late Future<List<RowData>> priorities = service.priorities(widget.estate.id);
  late final Timer refreshPriorities;

  void reloadPriorities() {
    if (mounted) {
      setState(() {
        priorities = service.priorities(widget.estate.id);
      });
    }
  }

  late final StreamSubscription<Changes> subscription;
  @override
  void initState() {
    super.initState();
    refreshPriorities =
        Timer.periodic(const Duration(minutes: 1), (_) => reloadPriorities());
    subscription = service.sync.updates.listen((changes) {
      if (!mounted) return;
      if (changes.priorities(widget.estate.id)) reloadPriorities();
      if (changes.inbox(widget.estate.id)) {
        setState(() {
          unread = service.unread(widget.estate.id);
        });
      }
      if (changes.affects('bulletins', widget.estate.id)) setState(reload);
    });
  }

  void reload() {
    news = load('pengumuman');
    environment = load('lingkungan');
    pickups = loadPickups();
  }

  @override
  void didUpdateWidget(_Dashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account != widget.account) {
      reload();
      priorities = service.priorities(widget.estate.id);
      unread = service.unread(widget.estate.id);
    }
  }

  @override
  void dispose() {
    subscription.cancel();
    refreshPriorities.cancel();
    pickupRefresh.cancel();
    super.dispose();
  }

  late Future<List<RowData>> news = load('pengumuman');
  late Future<List<RowData>> pickups = loadPickups();
  late Future<List<RowData>> environment = load('lingkungan');
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 25.h),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _header(),
                SizedBox(height: 24.h),

                // Emergency
                _emergencyCard(),
                SizedBox(height: 12.h),
                PriorityPanel(
                    estate: widget.estate,
                    future: priorities,
                    retry: reloadPriorities),
                SizedBox(height: 25.h),

                // Layanan utama
                _sectionTitle(
                  'Layanan Utama',
                  'Akses cepat layanan lingkungan',
                ),
                SizedBox(height: 15.h),
                _featureGrid(),
                SizedBox(height: 25.h),

                // Layanan warga
                _sectionTitle(
                  'Layanan Warga',
                  'Berbagai kemudahan untuk penghuni',
                ),
                SizedBox(height: 15.h),
                ListTile(
                    leading: const Icon(Icons.room_service_outlined),
                    title: const Text('Layanan perumahan'),
                    subtitle: const Text(
                        'Paket, agenda, lingkungan dan layanan lain'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openDesk(context, widget.estate)),
                if (widget.estate.role != 'security')
                  ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: const Text('Surat warga'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openLetters(context, widget.estate)),
                if (widget.estate.role == 'owner')
                  ListTile(
                      leading: const Icon(Icons.swap_horiz),
                      title: const Text('Serah terima penghuni'),
                      subtitle:
                          const Text('Pindah rumah, kewajiban dan riwayat'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openHandovers(context, widget.estate)),
                if (widget.estate.role == 'owner')
                  ListTile(
                      leading: const Icon(Icons.calendar_month_outlined),
                      title: const Text('Jadwal iuran bulanan'),
                      subtitle:
                          const Text('Periode terlewat, tagihan dan riwayat'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openTariffSchedules(context, widget.estate)),
                if (widget.estate.canSeeDues)
                  ListTile(
                      leading: const Icon(Icons.assignment_outlined),
                      title: const Text('Pusat tindak lanjut'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openFollow(context, widget.estate)),
                if (widget.estate.canSeeDues)
                  ListTile(
                      leading: const Icon(Icons.account_balance_outlined),
                      title: const Text('Rekonsiliasi dan tutup buku'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openBook(context, widget.estate)),
                if (widget.estate.canSeeDues)
                  ListTile(
                      leading: const Icon(Icons.fact_check_outlined),
                      title: Text(widget.estate.duty == 'auditor'
                          ? 'Periksa iuran warga'
                          : 'Verifikasi iuran warga'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openPaymentList(context, widget.estate)),
                _residentServices(),
                SizedBox(height: 25.h),

                // Informasi terbaru
                _sectionTitle(
                  'Informasi Terbaru',
                  'Informasi dari pengelola perumahan',
                ),
                SizedBox(height: 15.h),
                RemoteSection(
                    future: news,
                    retry: () => setState(() {
                          news = load('pengumuman');
                        }),
                    builder: (items) => _announcementCard(items.firstOrNull)),
                SizedBox(height: 12.h),
                RemoteSection(
                    future: pickups,
                    retry: () => setState(() {
                          pickups = loadPickups();
                        }),
                    builder: _wasteScheduleCard),
                SizedBox(height: 25.h),

                // Kondisi lingkungan
                _sectionTitle(
                  'Kondisi Lingkungan',
                  'Informasi penting di sekitar perumahan',
                ),
                SizedBox(height: 15.h),
                RemoteSection(
                    future: environment,
                    retry: () => setState(() {
                          environment = load('lingkungan');
                        }),
                    builder: _environmentCard),
                SizedBox(height: 25.h),

                // Laporan saya
                _myReportsSection(),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wasteScheduleCard(List<RowData> rows) {
    final first = rows.firstOrNull;
    final next = amenityTime(first?['next_pickup'] ?? '');
    return InkWell(
      onTap: () =>
          openCommunity(context, widget.estate, CommunityMenu.schedule),
      child: Container(
        padding: EdgeInsets.all(15.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5EF),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                Icons.delete_outline,
                color: primaryColor,
                size: 24.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jadwal Pengangkutan Sampah',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.sp,
                    ),
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    first == null
                        ? 'Belum ada jadwal pengangkutan.'
                        : next.isEmpty
                            ? first['title']
                            : "${first['title']} · $next",
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _environmentCard(List<RowData> bulletins) {
    final items = bulletins.isEmpty
        ? [('Informasi lingkungan', 'Belum ada informasi dari pengelola.')]
        : [
            for (final row in bulletins.take(3))
              (
                row['title'] as String,
                [
                  if ((row['condition'] ?? '') != '') row['condition'],
                  row['body']
                ].join(' · ')
              )
          ];
    return InkWell(
        onTap: () =>
            openCommunity(context, widget.estate, CommunityMenu.environment),
        child: Container(
          padding: EdgeInsets.all(15.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Column(
            children: items.map((item) {
              final (title, body) = item;
              final (icon, color) = switch (title.toLowerCase()) {
                final t when t.contains('banjir') => (
                    Icons.flood_outlined,
                    Colors.teal
                  ),
                final t when t.contains('listrik') => (
                    Icons.bolt_outlined,
                    Colors.orange
                  ),
                final t when t.contains('air') => (
                    Icons.water_drop_outlined,
                    Colors.blue
                  ),
                _ => (Icons.park_outlined, primaryColor),
              };
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 9.h),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: color,
                      size: 23.sp,
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            body,
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: Colors.grey,
                      size: 18.sp,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ));
  }

  Widget _myReportsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
                child: Text(
              'Laporan Saya',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
              ),
            )),
            TextButton(
              onPressed: () {
                Get.find<HomeController>().selectedIndex.value = 1;
              },
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        ReportHistory(
            estate: widget.estate.id,
            preview: true,
            empty: Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.assignment_outlined,
                    size: 35.sp,
                    color: Colors.grey.shade400,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Belum ada laporan',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'Laporan yang kamu buat akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Widget _residentServices() {
    const services = <(String, IconData, CommunityMenu?)>[
      ('Tamu', Icons.directions_car_outlined, CommunityMenu.guests),
      ('Iuran', Icons.account_balance_wallet_outlined, CommunityMenu.dues),
      ('Booking', Icons.calendar_month_outlined, CommunityMenu.booking),
      ('Forum', Icons.forum_outlined, CommunityMenu.forum),
      ('Jadwal', Icons.event_note_outlined, CommunityMenu.schedule),
      ('Kontak', Icons.support_agent, CommunityMenu.contacts),
      ('Cuaca', Icons.cloud_outlined, CommunityMenu.weather),
      ('Lainnya', Icons.grid_view_rounded, null),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: services.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8.w,
        mainAxisSpacing: 15.h,
        childAspectRatio: 0.85,
      ),
      itemBuilder: (context, index) {
        final (label, icon, menu) = services[index];
        return InkWell(
          onTap: () async {
            final selected = menu ??
                await showModalBottomSheet<CommunityMenu>(
                    context: context,
                    builder: (sheet) => SafeArea(
                            child: ListView(shrinkWrap: true, children: [
                          for (final item in CommunityMenu.values)
                            ListTile(
                                leading: Icon(item.icon),
                                title: Text(item.title),
                                onTap: () => sheet.popIfCurrent(item)),
                        ])));
            if (context.mounted && selected != null && context.isCurrentRoute) {
              openCommunity(context, widget.estate, selected);
            }
          },
          borderRadius: BorderRadius.circular(12.r),
          child: Column(
            children: [
              Container(
                width: 52.w,
                height: 52.w,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15.r),
                  border: Border.all(
                    color: Colors.grey.shade100,
                  ),
                ),
                child: Icon(
                  icon,
                  color: primaryColor,
                  size: 24.sp,
                ),
              ),
              SizedBox(height: 7.h),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ================= HEADER =================

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat Datang,',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey.shade600,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                widget.account.name,
                style: TextStyle(
                  fontSize: 19.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF25352F),
                ),
              ),
              SizedBox(height: 5.h),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 14.sp,
                    color: primaryColor,
                  ),
                  SizedBox(width: 4.w),
                  Flexible(
                      child: Text(
                    widget.estate.name,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey.shade600,
                    ),
                  )),
                ],
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15.r),
          ),
          child: IconButton(
            tooltip: 'Notifikasi',
            onPressed: () => openCommunity(
                context, widget.estate, CommunityMenu.notifications),
            icon: FutureBuilder<int>(
                future: unread,
                builder: (context, snapshot) => Badge.count(
                      count: snapshot.data ?? 0,
                      isLabelVisible: (snapshot.data ?? 0) > 0,
                      child: const Icon(Icons.notifications_none,
                          color: primaryColor),
                    )),
          ),
        ),
      ],
    );
  }

  // ================= EMERGENCY =================

  Widget _emergencyCard() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB93838),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: () async {
              final ok = await sendEmergency(context, widget.estate);
              if (mounted && ok && context.isCurrentRoute) {
                openGate(context, widget.estate, 'emergencies');
              }
            },
            icon: const Icon(Icons.sos),
            label: const Text('Minta bantuan darurat'),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => openGate(
                  context,
                  widget.estate,
                  widget.estate.role == 'security' ? 'shifts' : 'visits',
                ),
                icon: const Icon(Icons.shield_outlined),
                label: const Text('Pos keamanan'),
              ),
              TextButton.icon(
                onPressed: () => openCommunity(
                    context, widget.estate, CommunityMenu.contacts),
                icon: const Icon(Icons.call_outlined),
                label: const Text('Kontak'),
              ),
            ],
          ),
        ],
      );

  // ================= SECTION TITLE =================

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF25352F),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11.sp,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  // ================= FEATURE GRID =================

  Widget _featureGrid() {
    final features = [
      {
        'title': 'Laporan Keamanan',
        'subtitle': 'Bahaya & gangguan',
        'icon': Icons.security,
        'color': const Color(0xFFEAF0FF),
        'iconColor': const Color(0xFF4267B2),
        'type': 'keamanan',
      },
      {
        'title': 'Laporan Sampah',
        'subtitle': 'Sampah menumpuk',
        'icon': Icons.delete_outline,
        'color': const Color(0xFFFFF2E3),
        'iconColor': const Color(0xFFE69A36),
        'type': 'sampah',
      },
      {
        'title': 'Infrastruktur',
        'subtitle': 'Jalan & fasilitas rusak',
        'icon': Icons.construction,
        'color': const Color(0xFFFFEDED),
        'iconColor': const Color(0xFFD85B5B),
        'type': 'infrastruktur',
      },
      {
        'title': 'CCTV',
        'subtitle': 'Pantau lingkungan',
        'icon': Icons.videocam_outlined,
        'color': const Color(0xFFE8F5EF),
        'iconColor': primaryColor,
        'type': 'cctv',
      },
    ];

    Widget tile(Map<String, Object> item) {
      return InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () {
          final type = item['type'] as String;

          if (type == 'cctv') {
            Get.find<HomeController>().selectedIndex.value = 2;
          } else {
            createReport(context, widget.estate.id, type.capitalizeFirst!);
          }
        },
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: Colors.grey.shade100,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: item['color'] as Color,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Icon(
                  item['icon'] as IconData,
                  color: item['iconColor'] as Color,
                  size: 23.sp,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['title'] as String,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    item['subtitle'] as String,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, bounds) {
      final gap = 12.w;
      final minHeight = (bounds.maxWidth - gap) / 2 / 1.25;
      return Column(children: [
        for (var i = 0; i < features.length; i += 2) ...[
          if (i > 0) SizedBox(height: 12.h),
          ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: IntrinsicHeight(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Expanded(child: tile(features[i])),
                    SizedBox(width: gap),
                    Expanded(child: tile(features[i + 1])),
                  ]))),
        ],
      ]);
    });
  }

  // ================= ANNOUNCEMENT =================

  Widget _announcementCard(RowData? latest) {
    return InkWell(
      onTap: () =>
          openCommunity(context, widget.estate, CommunityMenu.announcements),
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(15.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4DB),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                Icons.campaign_outlined,
                color: Colors.orange.shade700,
                size: 25.sp,
              ),
            ),
            SizedBox(width: 13.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latest?['title'] ?? 'Pengumuman Pengelola',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.sp,
                    ),
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    latest?['body'] ?? 'Belum ada pengumuman.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }
}
