import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
// مسحنا الـ show AuthState حتى نكدر نستخدم UserAttributes
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';

class AppState extends ChangeNotifier {
  AppState._() {
    _attachAuthListener();
    // If Supabase was still starting when the app opened (slow or restricted
    // network), hook up and pick the saved session up as soon as it is ready.
    SupabaseService.ready.addListener(_attachAuthListener);
  }
  static final instance = AppState._();

  StreamSubscription<AuthState>? _authSubscription;

  bool arabic = false, onboardingCompleted = false;

  bool get isAuthenticated => SupabaseService.isSignedIn;

  void _attachAuthListener() {
    if (_authSubscription != null) return;
    final stream = SupabaseService.authStateChanges;
    if (stream == null) return;
    _authSubscription = stream.listen(
      (_) {
        _checkServerMemory(); // أول ما يتغير الدخول، يشيك السيرفر
      },
      // On a restricted network Supabase reports a failed session refresh on
      // this stream; without a handler it would surface as an uncaught error.
      onError: (Object error) {
        debugPrint('[auth] auth state error: $error');
      },
    );
    // Covers a session that was restored after the app had already opened.
    _checkServerMemory();
  }

  /// Reads the settings saved on the phone. Never throws: if they cannot be
  /// read the app starts with defaults (English, onboarding not completed).
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      arabic = p.getBool('arabic') ?? false;
      onboardingCompleted = p.getBool('onboarding_completed') ?? false;
    } catch (error) {
      debugPrint('[app state] could not read saved settings: $error');
    }
    _checkServerMemory();
  }

  // دالة جديدة: تسأل السيرفر إذا هذا الحساب مكمل معلوماته سابقاً
  void _checkServerMemory() {
    try {
      // SupabaseService.client is null while Supabase is not initialized
      // (e.g. it failed to start), instead of throwing.
      final user = SupabaseService.client?.auth.currentUser;
      if (user != null) {
        final metadata = user.userMetadata;
        if (metadata != null && metadata['onboarding_completed'] == true) {
          onboardingCompleted = true;
          // نحدث ذاكرة التلفون حتى تطابق السيرفر
          SharedPreferences.getInstance()
              .then((p) {
                p.setBool('onboarding_completed', true);
              })
              .catchError((Object error) {
                debugPrint('[app state] could not save settings: $error');
              });
        }
      }
    } catch (error) {
      debugPrint('[app state] server check failed: $error');
    }
    notifyListeners();
  }

  Future<void> toggleLanguage() async {
    arabic = !arabic;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('arabic', arabic);
  }

  Future<void> restartOnboarding() async {
    onboardingCompleted = false;
    await (await SharedPreferences.getInstance()).setBool(
      'onboarding_completed',
      false,
    );
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboardingCompleted = true;
    await (await SharedPreferences.getInstance()).setBool(
      'onboarding_completed',
      true,
    );

    // الإضافة السحرية: نحفظ الإنجاز بذاكرة السيرفر حتى ما ينساه أبداً
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'onboarding_completed': true}),
      );
    }

    notifyListeners();
  }

  Future<void> signOut() async {
    await SupabaseService.signOut();
    onboardingCompleted = false;
    await (await SharedPreferences.getInstance()).setBool(
      'onboarding_completed',
      false,
    );
    notifyListeners();
  }
}