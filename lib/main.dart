import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
// مسحنا استدعاء مكتبة dotenv
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'routes/app_router.dart';
import 'services/supabase_service.dart';
import 'services/notification_service.dart';

/// Runs one start-up step so it can never block or crash the launch.
///
/// Errors are logged and swallowed, and the step is abandoned (the app moves
/// on without it) once [timeout] has passed. The app must always reach
/// runApp(): a launch that hangs or throws before that shows up to the user
/// (and to App Review) as an app that "crashed on launch".
Future<void> _startupStep(
  String name,
  Future<void> Function() step,
  Duration timeout,
) async {
  try {
    await step().timeout(timeout);
  } on TimeoutException {
    debugPrint(
      '[startup] "$name" did not finish within ${timeout.inSeconds}s - '
      'continuing without waiting for it.',
    );
  } catch (error, stack) {
    debugPrint('[startup] "$name" failed: $error\n$stack');
  }
}

/// Supabase first (it restores the saved session), then the settings saved on
/// the phone. If Supabase is slow or the network is restricted the app still
/// opens, and the session is picked up as soon as Supabase is ready
/// (see SupabaseService.ready and AppState).
Future<void> _initBackendAndSettings() async {
  await _startupStep(
    'Supabase',
    () => SupabaseService.initialize(),
    const Duration(seconds: 5),
  );
  await _startupStep(
    'saved settings',
    () => AppState.instance.load(),
    const Duration(seconds: 3),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Last line of defence: an uncaught asynchronous error must never take the
  // app down or leave it stuck on the launch screen.
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[app] Unhandled error: $error\n$stack');
    return true;
  };

  // Independent steps run side by side, so the worst case is the slowest
  // single step and not the sum of all of them. None of them is required for
  // the first screen to appear.
  await Future.wait([
    _startupStep(
      'screen orientation',
      () => SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]),
      const Duration(seconds: 2),
    ),
    _startupStep(
      'local notifications',
      () => NotificationService.init(),
      const Duration(seconds: 4),
    ),
    _startupStep(
      'backend and saved settings',
      _initBackendAndSettings,
      const Duration(seconds: 8),
    ),
  ]);

  runApp(const AsthmaCareApp());
}

class AsthmaCareApp extends StatelessWidget {
  const AsthmaCareApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (_, child) => MaterialApp.router(
      key: ValueKey(AppState.instance.arabic),
      debugShowCheckedModeBanner: false,
      title: 'AsthmaCare',
      theme: buildTheme(),
      locale: Locale(AppState.instance.arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: appRouter,
      builder: (context, child) => Directionality(
        textDirection: AppState.instance.arabic
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: child!,
      ),
    ),
  );
}