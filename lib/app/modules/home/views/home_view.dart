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
import '../../cctv/views/recordings.dart';
import '../../cctv/views/storage.dart';
import '../../gate/cases.dart';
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

part 'service_directory.dart';
part 'dashboard_widgets.dart';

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
              } else if (account?.admin == true) {
                return Scaffold(
                    appBar: _appBar(context),
                    body: SafeArea(
                        child: _AdminOverview(key: ObjectKey(account))));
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
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(children: [
                            Expanded(
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: SyncStatus(c.service.sync))),
                            const SizedBox(width: 6),
                            TextButton.icon(
                                style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xff176b55)),
                                onPressed: () => _showDirectory(
                                    context, estate, account.admin),
                                icon: const Icon(Icons.grid_view_rounded,
                                    size: 19),
                                label: const Text('Menu')),
                          ])),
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
                                        child: Text('${e.name} · ${_role(e)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis)),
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
                              key: ValueKey(
                                  (estate.id, estate.role, estate.duty)),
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
                  height: 70,
                  elevation: 0,
                  indicatorColor: const Color(0x1F176B55),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: 'Beranda',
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
    final estate = widget.estate;
    final items = _shortcuts(estate, _catalog(estate, widget.account.admin));
    final gutter = ((MediaQuery.sizeOf(context).width - 720) / 2)
        .clamp(16.0, double.infinity);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _Greeting(widget.account.name, estate, unread),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffb3362e),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10)),
                  onPressed: () async {
                    final ok = await sendEmergency(context, estate);
                    if (context.mounted && ok && context.isCurrentRoute) {
                      openGate(context, estate, 'emergencies');
                    }
                  },
                  icon: const Icon(Icons.sos),
                  label: const Text('Minta bantuan darurat',
                      textAlign: TextAlign.center),
                )),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                    tooltip: 'Kontak darurat',
                    onPressed: () =>
                        openCommunity(context, estate, CommunityMenu.contacts),
                    style: IconButton.styleFrom(
                        minimumSize: const Size.square(48),
                        backgroundColor: const Color(0xffe2efe7),
                        foregroundColor: primaryColor),
                    icon: const Icon(Icons.call_outlined))
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: Semantics(
                        header: true,
                        child: const Text('Akses cepat',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 17)))),
                TextButton(
                    style: TextButton.styleFrom(foregroundColor: primaryColor),
                    onPressed: () =>
                        _showDirectory(context, estate, widget.account.admin),
                    child: const Text('Semua menu')),
              ]),
              _QuickGrid(items),
              const SizedBox(height: 16),
              PriorityPanel(
                  estate: estate, future: priorities, retry: reloadPriorities),
              const SizedBox(height: 20),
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

  Widget _sectionTitle(String title, String subtitle) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
            header: true,
            child: Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 17))),
        Text(subtitle,
            style: const TextStyle(color: Color(0xff536a61), fontSize: 13)),
      ]);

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
