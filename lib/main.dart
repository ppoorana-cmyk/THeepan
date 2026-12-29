import 'package:pdfrx/pdfrx.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'demo.dart';
import 'firebase_options.dart';
import 'router.dart';
import 'widgets/notification_sync.dart';
import 'widgets/session_timeout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // PDFium, for reading prescription PDFs on the device.
  await pdfrxFlutterInitialize();
  if (kDemoMode) {
    runApp(
      ProviderScope(
        overrides: demoOverrides(),
        child: const HealthRecordsApp(),
      ),
    );
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: HealthRecordsApp()));
}

class HealthRecordsApp extends ConsumerWidget {
  const HealthRecordsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'My Health Records',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'AppRoboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00796B)),
      ),
      darkTheme: ThemeData(
        fontFamily: 'AppRoboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00796B),
          brightness: Brightness.dark,
        ),
      ),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => SessionTimeout(
        child: NotificationSync(
          child: kDemoMode
              ? Banner(
                  message: 'DEMO',
                  location: BannerLocation.topEnd,
                  child: child!,
                )
              : child!,
        ),
      ),
    );
  }
}
