import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../widgets/account_security_view.dart';
import '../../../data/resident_service.dart';
import '../../home/controllers/home_controller.dart';
import '../../services/community_view.dart';
import '../controllers/profil_controller.dart';

class ProfilView extends GetView<ProfilController> {
  const ProfilView({super.key, required this.account, required this.estate});
  final ResidentAccount account;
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
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 30.h),
                child: Column(
                  children: [
                    _profileCard(context),
                    SizedBox(height: 20.h),
                    _personalInformation(),
                    SizedBox(height: 20.h),
                    _accountMenu(context),
                    SizedBox(height: 20.h),
                    _logoutButton(context),
                    SizedBox(height: 15.h),
                    Text(
                      'Perumahan App v1.0.0',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 11.sp,
                      ),
                    ),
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
                  'Profil Saya',
                  style: TextStyle(
                    fontSize: 23.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF26352F),
                  ),
                ),
                SizedBox(height: 5.h),
                Text(
                  'Kelola informasi akun dan data warga',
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
              Icons.settings_outlined,
              color: primaryColor,
              size: 25.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: primaryColor,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 43.r,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.person_rounded,
                  size: 48.sp,
                  color: primaryColor,
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.all(6.w),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    size: 16.sp,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 13.h),
          Text(
            account.name,
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 5.h),
          Text(
            account.email,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 12.w,
              vertical: 6.h,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              estate.roleLabel,
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(height: 15.h),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => controller.edit(context, account),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('Edit Profil'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white),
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

  Widget _personalInformation() {
    return _sectionContainer(
      title: 'Informasi Pribadi',
      children: [
        _informationItem(
          icon: Icons.person_outline,
          title: 'Nama Lengkap',
          value: account.name,
        ),
        _informationItem(
          icon: Icons.email_outlined,
          title: 'Email',
          value: account.email,
        ),
        _informationItem(
          icon: Icons.phone_outlined,
          title: 'Nomor Telepon',
          value: account.phone.isEmpty ? 'Belum diisi' : account.phone,
        ),
        _informationItem(
          icon: Icons.home_outlined,
          title: 'Alamat Rumah',
          value: estate.houses.isEmpty
              ? 'Belum ada rumah terhubung'
              : estate.houses
                  .map((house) => [
                        if (house['block'] != null) "Blok ${house['block']}",
                        if (house['house_number'] != null)
                          "No. ${house['house_number']}",
                        if (house['address_detail'] != null)
                          house['address_detail'],
                        if (house['is_payer'] == true)
                          'Penanggung jawab iuran rumah',
                      ].join(' · '))
                  .join('\n'),
          showDivider: false,
        ),
      ],
    );
  }

  Widget _accountMenu(BuildContext context) {
    return _sectionContainer(
      title: 'Layanan Akun',
      children: [
        _menuItem(
          icon: Icons.receipt_long_outlined,
          title: 'Riwayat Laporan',
          subtitle: 'Lihat status laporan yang pernah dibuat',
          onTap: () => Get.find<HomeController>().selectedIndex.value = 1,
        ),
        _menuItem(
          icon: Icons.payments_outlined,
          title: 'Informasi Iuran',
          subtitle: 'Lihat tagihan dan pembayaran bulanan',
          onTap: () => openCommunity(context, estate, CommunityMenu.dues),
        ),
        _menuItem(
          icon: Icons.notifications_outlined,
          title: 'Notifikasi',
          subtitle: 'Lihat pemberitahuan perumahan',
          onTap: () =>
              openCommunity(context, estate, CommunityMenu.notifications),
        ),
        _menuItem(
          icon: Icons.group_add_outlined,
          title: 'Terima undangan',
          subtitle: 'Gabung ke perumahan lain',
          onTap: () => Get.find<HomeController>().invite(context),
        ),
        _menuItem(
          icon: Icons.lock_outline,
          title: 'Keamanan akun',
          subtitle: 'Perangkat, aktivitas, dan pilihan notifikasi',
          onTap: () => openSecurity(context, controller.service.client),
        ),
        _menuItem(
          icon: Icons.key_outlined,
          title: 'Ubah kata sandi',
          subtitle: 'Perbarui sandi dan akhiri semua sesi',
          onTap: () => controller.password(context),
          showDivider: false,
        ),
      ],
    );
  }

  Widget _sectionContainer({
    required String title,
    required List<Widget> children,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16.r),
      child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF26352F),
                ),
              ),
              SizedBox(height: 10.h),
              ...children,
            ],
          )),
    );
  }

  Widget _informationItem({
    required IconData icon,
    required String title,
    required String value,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 11.h),
          child: Row(
            children: [
              Icon(icon, color: primaryColor, size: 21.sp),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF26352F),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  Widget _menuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.symmetric(vertical: 3.h),
          leading: Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3EF),
              borderRadius: BorderRadius.circular(11.r),
            ),
            child: Icon(
              icon,
              color: primaryColor,
              size: 21.sp,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(fontSize: 10.sp),
          ),
          trailing: Icon(
            Icons.chevron_right,
            color: Colors.grey.shade500,
          ),
          onTap: onTap,
        ),
        if (showDivider) Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  Widget _logoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Obx(() => OutlinedButton.icon(
            onPressed: controller.signingOut.value
                ? null
                : () => controller.logout(context),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar dari Akun'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade600,
              side: BorderSide(color: Colors.red.shade200),
              padding: EdgeInsets.symmetric(vertical: 14.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          )),
    );
  }
}
