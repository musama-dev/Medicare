import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'firebase_options.dart';
import 'bindings/initial_binding.dart';
import 'controllers/auth_controller.dart';
import 'routes/app_pages.dart';
import 'screens/app_widgets.dart';
import 'services/onesignal_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await GetStorage.init();
  await OneSignalService().initOneSignal();

  // Initialize Global Singletons & Auth Binding
  InitialBinding().dependencies();

  final AuthController authController = Get.find<AuthController>();
  final String initialRoute = await authController.getInitialRoute();

  runApp(MyApp(initialRoute: initialRoute));
}

class MyApp extends StatelessWidget {
  final String initialRoute;

  const MyApp({
    super.key,
    required this.initialRoute,
  });

  @override
  Widget build(BuildContext context) {
    final interFontFamily = GoogleFonts.inter().fontFamily;
    final baseTheme = ThemeData(
      useMaterial3: true,
      fontFamily: interFontFamily,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.blue,
        primary: AppColors.blue,
        secondary: AppColors.green,
        surface: AppColors.card,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.navy,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );

    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MediCare',
      theme: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(
          fontFamily: interFontFamily,
          bodyColor: AppColors.navy,
          displayColor: AppColors.navy,
        ),
      ),
      initialBinding: InitialBinding(),
      initialRoute: initialRoute,
      getPages: AppPages.pages,
    );
  }
}
