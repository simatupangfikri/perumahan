import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../data/go_client.dart';

import '../modules/home/bindings/home_binding.dart';
import '../modules/home/views/home_view.dart';
import '../modules/login/bindings/login_binding.dart';
import '../modules/login/views/login_view.dart';

part 'app_routes.dart';

class AppPages {
  static final routes = [
    GetPage(
        name: Routes.login,
        page: () => const LoginView(),
        binding: LoginBinding(),
        middlewares: [_SessionGuard()]),
    for (final (index, path)
        in [Routes.home, Routes.laporan, Routes.cctv, Routes.profil].indexed)
      GetPage(
          name: path,
          page: () => const HomeView(),
          binding: HomeBinding(index),
          middlewares: [_SessionGuard()]),
  ];
}

class _SessionGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final loggedIn = Get.find<GoClient>().signedIn;
    if (!loggedIn && route != Routes.login) {
      return const RouteSettings(name: Routes.login);
    }
    if (loggedIn && route == Routes.login) {
      return const RouteSettings(name: Routes.home);
    }
    return null;
  }
}
