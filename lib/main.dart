import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/rynk_home_shell.dart';
import 'core/state/rynk_controller.dart';
import 'core/theme/rynk_theme.dart';
import 'features/security/biometric_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX', null);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: RynkColors.obsidian,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final controller = RynkController();
  await controller.initialize();

  runApp(RynkApp(controller: controller));
}

class RynkApp extends StatelessWidget {
  const RynkApp({super.key, required this.controller});

  final RynkController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Rynk',
          debugShowCheckedModeBanner: false,
          locale: const Locale('es', 'MX'),
          supportedLocales: const [
            Locale('es', 'MX'),
            Locale('es'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: RynkTheme.build(
            palette: controller.appPalette,
            specialAccent: controller.todayEvent?.accentColor,
          ),
          home: BiometricLockGate(
            controller: controller,
            child: RynkHomeShell(controller: controller),
          ),
        );
      },
    );
  }
}
