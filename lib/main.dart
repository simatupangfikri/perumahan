import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app/data/email_link.dart';
import 'app/modules/login/controllers/login_controller.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'app/data/resident_service.dart';
import 'app/data/local_storage.dart';

import 'app/constant/theme_constant.dart';
import 'app/routes/app_pages.dart';
import 'core/config/api_config.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SessionLoader(client: GoClient(apiBase(), DeviceVault())));
}

class SessionLoader extends StatefulWidget {
  const SessionLoader({super.key, required this.client});
  final GoClient client;
  @override
  State<SessionLoader> createState() => _SessionLoaderState();
}

class _SessionLoaderState extends State<SessionLoader> {
  late Future<void> restore = widget.client.restore();
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
      future: restore,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return MyApp(client: widget.client);
        }
        final failed = snapshot.connectionState == ConnectionState.done;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
              body: SafeArea(
                  child: Center(
                      child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (failed)
                const Icon(Icons.lock_clock_outlined,
                    size: 44, color: Color(0xFF176B55))
              else
                const CircularProgressIndicator(color: Color(0xFF176B55)),
              const SizedBox(height: 16),
              Text(
                  failed
                      ? 'Sesi belum bisa dibuka. Pastikan perangkat sudah dibuka kuncinya, lalu coba lagi.'
                      : 'Memeriksa sesi…',
                  textAlign: TextAlign.center),
              if (failed)
                TextButton(
                    onPressed: () => setState(() {
                          restore = widget.client.restore();
                        }),
                    child: const Text('Coba lagi'))
            ]),
          )))),
        );
      });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.client, this.realtime = true});
  final GoClient client;
  final bool realtime;
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  static const _links = MethodChannel('perumahan/links');
  bool _opening = false;

  Future<void> _openEmail(String? raw) async {
    if (!mounted || raw == null || _opening || raw.length > 2048) return;
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme != 'https' ||
        !const {'/verifikasi/', '/atur-password/'}.contains(uri.path)) {
      return;
    }
    _opening = true;
    try {
      final reset = uri.path == '/atur-password/';
      final code = emailCode(raw, widget.client.base, reset: reset);
      final page = Get.context;
      if (widget.client.signedIn ||
          page == null ||
          !Get.isRegistered<LoginController>() ||
          Get.isDialogOpen == true) {
        Get.snackbar('Tautan email',
            'Buka layar masuk terlebih dahulu, lalu ketuk kembali tautan di email.');
        return;
      }
      await Get.find<LoginController>()
          .emailLink(page, reset, initialCode: code);
    } on ApiError catch (error) {
      Get.snackbar('Tautan email', error.message);
    } finally {
      _opening = false;
    }
  }

  Future<void> _listenLinks() async {
    if (!mounted) return;
    _links.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is String) {
        await _openEmail(call.arguments as String);
      }
    });
    try {
      await _openEmail(await _links.invokeMethod<String>('take'));
    } on MissingPluginException {
      // Manual entry is available on platforms without verified app links.
    } on PlatformException {
      if (mounted) Get.snackbar('Tautan email', 'Tempel kode di layar masuk.');
    }
  }

  late final StreamSubscription<bool> subscription;
  late final String initialRoute;
  late final LiveSync sync;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _listenLinks());
    final client = Get.put(widget.client, permanent: true);
    sync = Get.put(LiveSync(client), permanent: true);
    initialRoute = client.signedIn ? Routes.home : Routes.login;
    if (client.signedIn && widget.realtime) sync.start();
    subscription = client.session.listen((signedIn) {
      if (signedIn) {
        if (widget.realtime) sync.start();
        Get.offAllNamed(Routes.home);
      } else {
        sync.signOut();
        Get.offAllNamed(Routes.login);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.realtime) sync.start();
  }

  @override
  void dispose() {
    _links.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    subscription.cancel();
    sync.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenUtilInit(
        designSize: const Size(360, 690),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, child) => GetMaterialApp(
          initialRoute: initialRoute,
          getPages: AppPages.routes,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
        ),
      );
}
