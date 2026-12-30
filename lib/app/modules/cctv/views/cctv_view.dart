import 'dart:typed_data';
import 'recordings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:perumahan/widgets/route_guard.dart';

import '../../../../widgets/open_link.dart';
import '../../../../widgets/remote_section.dart';
import '../../../../widgets/resident_filters.dart';
import '../../../data/resident_service.dart';
import '../controllers/cctv_controller.dart';

Uri? cameraLink(RowData row) {
  final uri = Uri.tryParse(row['stream_url'] as String? ?? '');
  if (row['is_online'] != true ||
      uri == null ||
      !{'https', 'http'}.contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.host.isEmpty) {
    return null;
  }
  return uri;
}

class CctvView extends GetView<CctvController> {
  const CctvView({super.key, required this.estate});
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
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 25.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _securityBanner(),
                    if (canReviewVideo(estate)) VideoButton(estate: estate),
                    SizedBox(height: 20.h),
                    GetBuilder<CctvController>(
                        autoRemove: false,
                        builder: (c) => RemoteSection(
                            future: c.cameras(estate.id),
                            retry: c.reload,
                            builder: (rows) => Column(children: [
                                  _cameraSummary(rows),
                                  SizedBox(height: 25.h),
                                  _cameraSection(context, rows),
                                ]))),
                  ],
                ),
              ),
            ),
          ],
        ),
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
                  'CCTV Lingkungan',
                  style: TextStyle(
                    fontSize: 23.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF26352F),
                  ),
                ),
                SizedBox(height: 5.h),
                Text(
                  'Pantau keamanan area perumahan',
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
              Icons.videocam_rounded,
              color: primaryColor,
              size: 25.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _securityBanner() {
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
                  'Keamanan Lingkungan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Status diatur pengelola. Tayangan dibuka di layanan kamera.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.sp,
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Icon(
                      Icons.shield_rounded,
                      color: Colors.white,
                      size: 16.sp,
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                        child: Text(
                      'Pemantauan area umum',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    )),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Icon(
            Icons.security_rounded,
            color: Colors.white.withValues(alpha: 0.9),
            size: 65.sp,
          ),
        ],
      ),
    );
  }

  Widget _cameraSummary(List<RowData> rows) {
    final online = rows.where((r) => r['is_online'] == true).length;
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            title: 'Total Kamera',
            value: rows.length.toString(),
            icon: Icons.videocam_rounded,
            color: const Color(0xFF3973D6),
            background: const Color(0xFFE8F0FF),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: _summaryCard(
            title: 'Online',
            value: online.toString(),
            icon: Icons.wifi_rounded,
            color: const Color(0xFF23865B),
            background: const Color(0xFFE6F5EC),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: _summaryCard(
            title: 'Offline',
            value: (rows.length - online).toString(),
            icon: Icons.wifi_off_rounded,
            color: const Color(0xFFD65B5B),
            background: const Color(0xFFFFEAEA),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: 14.h,
        horizontal: 10.w,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(icon, color: color, size: 19.sp),
          ),
          SizedBox(height: 12.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 21.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF26352F),
            ),
          ),
          SizedBox(height: 3.h),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.sp,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cameraSection(BuildContext context, List<RowData> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daftar Kamera',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF26352F),
          ),
        ),
        SizedBox(height: 14.h),
        TextFormField(
          initialValue: controller.query.value,
          onChanged: (v) => controller.query.value = v.trim().toLowerCase(),
          decoration: InputDecoration(
            hintText: 'Cari lokasi CCTV...',
            hintStyle: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey.shade500,
            ),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            contentPadding: EdgeInsets.symmetric(vertical: 13.h),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13.r),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        SizedBox(height: 15.h),
        Obx(() => ResidentFilters(
            options: const ['Semua', 'Online', 'Offline'],
            selected: controller.status.value,
            onSelected: (value) => controller.status.value = value)),
        SizedBox(height: 15.h),
        Obx(() {
          final status = controller.status.value;
          final query = controller.query.value;
          final matches = rows.where((row) =>
              (status == 'Semua' || (status == 'Online') == row['is_online']) &&
              "${row['name']} ${row['location']}"
                  .toLowerCase()
                  .contains(query));
          if (matches.isEmpty) {
            return Text(rows.isEmpty
                ? 'Belum ada kamera yang dapat diakses.'
                : 'Kamera tidak ditemukan.');
          }
          return Column(children: [
            for (final camera in matches)
              Padding(
                  padding: EdgeInsets.only(bottom: 12.h),
                  child: _cameraCard(context, camera))
          ]);
        }),
      ],
    );
  }

  Future<void> _snapshot(BuildContext context, RowData camera) async {
    final api = Get.find<ResidentService>().client;
    final frame = api.request('GET',
        '${estatePath(estate.id)}/cameras/${segment(camera["id"])}/frame');
    await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
                title: const Text('Gambar terbaru'),
                content: FutureBuilder<dynamic>(
                    future: frame,
                    builder: (_, result) {
                      if (result.hasError) {
                        return const Text(
                            'Gambar tidak tersedia. Periksa koneksi dan izin kamera.');
                      }
                      if (!result.hasData) {
                        return const Center(
                            heightFactor: 2,
                            child: CircularProgressIndicator());
                      }
                      return InteractiveViewer(
                          child: Image.memory(result.data as Uint8List));
                    }),
                actions: [
                  TextButton(
                      onPressed: () => dialog.popIfCurrent(),
                      child: const Text('Tutup'))
                ]));
  }

  Widget _cameraCard(BuildContext context, RowData camera) {
    final stream = cameraLink(camera);
    final online = camera['is_online'] == true;
    final statusColor =
        online ? const Color(0xFF23865B) : const Color(0xFFD65B5B);

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 76.w,
                height: 76.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9EFEC),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Icon(
                  Icons.videocam_rounded,
                  size: 35.sp,
                  color: primaryColor,
                ),
              ),
              SizedBox(width: 13.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      camera['name'],
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF26352F),
                      ),
                    ),
                    SizedBox(height: 5.h),
                    Text(
                      camera['location'],
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    SizedBox(height: 7.h),
                    Text(
                      switch (camera['audience']) {
                        'owner' => 'Khusus pengelola',
                        'staff' => 'Petugas dan pengelola',
                        _ => 'Anggota perumahan',
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.sp,
                        color: Colors.grey.shade500,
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
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      online ? 'Online' : 'Offline',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (camera['monitor'] != null && camera['monitor'] != '')
            Text(camera['monitor'] == 'unreachable'
                ? 'Frigate tidak terhubung'
                : 'Frigate · ${DateTime.fromMillisecondsSinceEpoch((camera["checked"] as int? ?? 0) * 1000).toString().split(".").first}'),
          if (camera['frame'] == true)
            TextButton.icon(
                onPressed: () => _snapshot(context, camera),
                icon: const Icon(Icons.photo_outlined),
                label: const Text('Gambar terbaru')),
          SizedBox(height: 13.h),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed:
                  stream == null ? null : () => openLink(context, stream),
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Lihat Live CCTV'),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                disabledForegroundColor: Colors.grey,
                side: BorderSide(
                  color: online ? primaryColor : Colors.grey.shade300,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
