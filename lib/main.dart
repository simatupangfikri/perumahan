import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get_navigation/src/root/get_material_app.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:perumahan/app/constant/theme_constant.dart';
import 'package:perumahan/app/routes/app_pages.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:perumahan/firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  const flavor = String.fromEnvironment('FLAVOR');
  const envFile = '.env.$flavor';
  await dotenv.load(fileName: envFile);

  await _requestPermissions();

  runApp(const MyApp());
}

Future<void> _requestPermissions() async {
  final permissions = [
    Permission.camera,
    Permission.storage,
    Permission.manageExternalStorage,
  ];

  for (final permission in permissions) {
    final status = await permission.status;
    if (!status.isGranted) {
      await permission.request();
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 690),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (_, child) {
        return GetMaterialApp(
          initialRoute: AppPages.INITIAL,
          getPages: AppPages.routes,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('en', 'EN'), Locale('id', 'ID')],
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          // builder: (context, child) {
          //   return SafeArea(
          //     bottom: true,
          //     top: false,
          //     child: child!,
          //   );
          // },
        );
      },
    );
  }
}
