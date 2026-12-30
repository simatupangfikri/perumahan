import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../widgets/resident_filters.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:perumahan/widgets/route_guard.dart';
import '../../../../widgets/entry_form.dart';
import '../../../../widgets/complaint_view.dart';
import '../../../../widgets/finance_view.dart';
import '../../services/community_view.dart' show openAttention;
import '../../../../widgets/remote_section.dart';
import '../../../data/resident_service.dart';
import '../controllers/laporan_controller.dart';

Future<void> createReport(BuildContext context, String estate,
    [String? category]) async {
  final selected = category ?? await _chooseReportCategory(context);
  if (selected == null || !context.mounted) return;
  final controller = Get.find<LaporanController>();
  final id = const Uuid().v4();
  bool delivered = false;
  String? photo;
  final sent =
      await editEntry(context, title: 'Laporan $selected',
          extra: TransferPicker(label: 'foto laporan', update: (v) => photo = v),
          fields: const [
    EntryField('Judul', maxLength: 120),
    EntryField('Lokasi', maxLength: 200),
    EntryField('Keterangan', lines: 4, maxLength: 3000),
  ], save: (v) async {
    delivered = await controller.service.sendReport(
        id: id,
        estate: estate,
        category: selected,
        photo: photo,
        title: v[0],
        location: v[1],
        description: v[2]);
  });
  if (sent && context.mounted) {
    if (delivered) controller.invalidate();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(delivered
            ? 'Laporan terkirim.'
            : 'Laporan disimpan. Akan dikirim saat terhubung.')));
  }
}

class LaporanView extends GetView<LaporanController> {
  const LaporanView({super.key, required this.estate});
  final Estate estate;

  static const Color primaryColor = Color(0xFF176B55);
  static const Color backgroundColor = Color(0xFFF6F8F7);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 90.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (estate.role == 'owner')
                      Wrap(children: [
                        TextButton.icon(
                            onPressed: () => openAttention(context, estate, {'topic': 'reports'}),
                            icon: const Icon(Icons.inbox_outlined),
                            label: const Text('Laporan warga')),
                        QualityButton(service: controller.service, estate: estate.id),
                      ]),
                    _createReportCard(context),
                    SizedBox(height: 25.h),
                    _categorySection(context),
                    SizedBox(height: 25.h),
                    _reportListSection(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => createReport(context, estate.id),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Buat Laporan'),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 15.h),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Laporan Warga',
                  style: TextStyle(
                    fontSize: 23.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF26352F),
                  ),
                ),
                SizedBox(height: 5.h),
                Text(
                  'Laporkan masalah di lingkungan perumahan',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.all(11.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              color: primaryColor,
              size: 25.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _createReportCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: primaryColor,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ada masalah di lingkungan?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 7.h),
                Text(
                  'Sampaikan laporan agar segera ditindaklanjuti pengelola.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.sp,
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 15.h),
                ElevatedButton(
                  onPressed: () => createReport(context, estate.id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: primaryColor,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(
                      horizontal: 15.w,
                      vertical: 10.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  child: const Text(
                    'Buat Laporan',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          Icon(
            Icons.campaign_rounded,
            size: 65.sp,
            color: Colors.white.withValues(alpha: 0.9),
          ),
        ],
      ),
    );
  }

  Widget _categorySection(BuildContext context) {
    final categories = [
      _CategoryData(
        title: 'Keamanan',
        icon: Icons.security_rounded,
        color: const Color(0xFFE8F0FF),
        iconColor: const Color(0xFF3973D6),
      ),
      _CategoryData(
        title: 'Sampah',
        icon: Icons.delete_outline_rounded,
        color: const Color(0xFFFFF2E4),
        iconColor: const Color(0xFFE99535),
      ),
      _CategoryData(
        title: 'Infrastruktur',
        icon: Icons.construction_rounded,
        color: const Color(0xFFFFEAEA),
        iconColor: const Color(0xFFE15C5C),
      ),
      _CategoryData(
        title: 'Lainnya',
        icon: Icons.more_horiz_rounded,
        color: const Color(0xFFECEAFB),
        iconColor: const Color(0xFF7865C9),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Kategori Laporan'),
        SizedBox(height: 14.h),
        Row(
          children: categories.map((category) {
            return Expanded(
              child: GestureDetector(
                onTap: () => createReport(context, estate.id, category.title),
                child: Container(
                  margin: EdgeInsets.only(right: 8.w),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(11.w),
                        decoration: BoxDecoration(
                          color: category.color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          category.icon,
                          color: category.iconColor,
                          size: 22.sp,
                        ),
                      ),
                      SizedBox(height: 9.h),
                      Text(
                        category.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF35443D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _reportListSection() {
    final filters = ['Semua', 'Menunggu', 'Diproses', 'Selesai',
      'Dieskalasikan', 'Diajukan ulang', 'Belum dinilai'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Riwayat Laporan'),
        SizedBox(height: 14.h),
        Obx(() => ResidentFilters(
            options: filters,
            selected: controller.filter.value,
            onSelected: (value) => controller.filter.value = value)),
        SizedBox(height: 15.h),
        ReportHistory(estate: estate.id),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF26352F),
      ),
    );
  }
}

class _CategoryData {
  final String title;
  final IconData icon;
  final Color color;
  final Color iconColor;

  _CategoryData({
    required this.title,
    required this.icon,
    required this.color,
    required this.iconColor,
  });
}

class ReportHistory extends StatelessWidget {
  const ReportHistory(
      {super.key, required this.estate, this.preview = false, this.empty});
  final String estate;
  final bool preview;
  final Widget? empty;

  @override
  Widget build(BuildContext context) => GetBuilder<LaporanController>(
      autoRemove: false,
      builder: (c) => RemoteSection(
          future: c.history(estate),
          retry: c.invalidate,
          builder: (rows) {
            Widget cards(Iterable<RowData> reports) {
              if (reports.isEmpty) {
                return empty ??
                    const ListTile(
                        title: Text('Belum ada laporan untuk ditampilkan.'));
              }
              return Column(children: [
                for (final row in reports)
                  Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(15.r),
                        onTap: () async {
                          await openReport(context, c.service, estate, row);
                          if (context.mounted) c.invalidate();
                        },
                        child: _reportCard(row),
                      ))
              ]);
            }

            if (preview) return cards(rows.take(3));
            return Obx(() {
              final status = c.filter.value;
              return cards(rows
                  .where((r) => matchesReport(r, status)));
            });
          }));
  Widget _reportCard(RowData row) {
    final title = row['title'] as String;
    final category = row['category'] as String;
    final location = row['location'] as String;
    final status = row['status'] as String;
    final date = DateFormat('dd/MM/yyyy')
        .format(DateTime.parse(row['created_at']).toLocal());
    final (icon, color) = switch (category) {
      'Keamanan' => (Icons.security_rounded, const Color(0xFF3973D6)),
      'Sampah' => (Icons.delete_outline_rounded, const Color(0xFFE99535)),
      'Infrastruktur' => (Icons.construction_rounded, const Color(0xFFE15C5C)),
      _ => (Icons.chat_bubble_outline_rounded, const Color(0xFF7865C9)),
    };
    final statusColor = status == 'Selesai'
        ? const Color(0xFF23865B)
        : status == 'Diproses'
            ? const Color(0xFFD58B22)
            : const Color(0xFFD65B5B);

    final statusBackground = status == 'Selesai'
        ? const Color(0xFFE6F5EC)
        : status == 'Diproses'
            ? const Color(0xFFFFF3DF)
            : const Color(0xFFFFEAEA);

    return Container(
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(icon, color: color, size: 22.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF26352F),
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      category,
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 9.w,
                  vertical: 6.h,
                ),
                decoration: BoxDecoration(
                  color: statusBackground,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (row['cycle'] != null) ReportSummary(row: row),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h),
            child: Divider(height: 1, color: Colors.grey.shade200),
          ),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 14.sp, color: Colors.grey),
              SizedBox(width: 5.w),
              Expanded(
                child: Text(
                  location,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
              Icon(Icons.calendar_today_outlined,
                  size: 12.sp, color: Colors.grey),
              SizedBox(width: 5.w),
              Text(
                date,
                style: TextStyle(
                  fontSize: 10.sp,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<String?> _chooseReportCategory(BuildContext context) {
  final categories = [
    {
      'title': 'Keamanan',
      'description': 'Gangguan keamanan atau aktivitas mencurigakan',
      'icon': Icons.security_rounded,
    },
    {
      'title': 'Sampah',
      'description': 'Sampah menumpuk atau belum diangkut',
      'icon': Icons.delete_outline_rounded,
    },
    {
      'title': 'Infrastruktur',
      'description': 'Jalan, lampu, saluran air, atau fasilitas rusak',
      'icon': Icons.construction_rounded,
    },
    {
      'title': 'Lainnya',
      'description': 'Keluhan atau saran lainnya',
      'icon': Icons.chat_bubble_outline_rounded,
    },
  ];

  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
    ),
    builder: (context) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 30.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              'Pilih Kategori Laporan',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 15.h),
            ...categories.map((item) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  item['icon'] as IconData,
                  color: LaporanView.primaryColor,
                  size: 27.sp,
                ),
                title: Text(
                  item['title'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(item['description'] as String),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  context.popIfCurrent(item['title'] as String);
                },
              );
            }),
          ],
        ),
      );
    },
  );
}
