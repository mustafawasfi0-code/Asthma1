import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// مسحنا استدعاء مكتبة dotenv ومكتبة جوجل

class SupabaseService {
  static bool initialized = false;

  /// Becomes true as soon as Supabase has finished starting, even when that
  /// happens after the start-up time limit in main(), so that AppState can
  /// pick up a saved session late instead of missing it.
  static final ValueNotifier<bool> ready = ValueNotifier<bool>(false);

  static SupabaseClient? get client =>
      initialized ? Supabase.instance.client : null;

  /// Starts Supabase and waits at most [timeout] for it.
  ///
  /// It never throws: on a slow or restricted network the app must still
  /// open. If the time limit passes, initialization keeps running in the
  /// background and [initialized] / [ready] flip once it completes.
  static Future<void> initialize({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (initialized) return;

    final u = 'https://yvsrmyabauhfkiczktgg.supabase.co';
    final k = 'sb_publishable_25e776eWxZv8nj3I7f5xow_hg06WKAw';

    final start = Supabase.initialize(
      url: u,
      anonKey: k,
    );

    // Registered first, so it also runs if we stop waiting below.
    unawaited(
      start.then<void>(
        (_) {
          initialized = true;
          ready.value = true;
        },
        onError: (Object error) {
          debugPrint('[supabase] initialization failed: $error');
        },
      ),
    );

    try {
      await start.timeout(timeout);
    } on TimeoutException {
      debugPrint(
        '[supabase] still starting after ${timeout.inSeconds}s - '
        'opening the app without waiting.',
      );
    } catch (_) {
      // Already reported by the handler above.
    }
  }

  static Stream<AuthState>? get authStateChanges =>
      initialized ? Supabase.instance.client.auth.onAuthStateChange : null;

  static bool get isSignedIn =>
      client?.auth.currentUser != null;

  static Future<void> signOut() async {
    await client?.auth.signOut();
  }

  static String readableError(Object e) => e is AuthException
      ? e.message
      : e is PostgrestException
      ? e.message
      : 'Something went wrong. Please try again.';
}