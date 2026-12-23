import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Firebase Cloud Messaging: what reaches the phone while the app is closed.
/// Android only for now (iOS needs its own Firebase file and an APNs key).
/// Every call does nothing when Firebase could not start.
class Push {
  static bool _ready = false;

  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      debugPrint('Push is off: $e');
    }
  }

  /// Asks for permission (Android 13) and returns this phone's address.
  static Future<String?> token() async {
    if (!_ready) return null;
    try {
      await FirebaseMessaging.instance.requestPermission();
      // the token API: what the server sends to (register() needs an opt-in)
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('No push token: $e'); // e.g. offline, or no Play services
      return null;
    }
  }

  // ignore: deprecated_member_use
  static Stream<String> get newToken => _ready ? FirebaseMessaging.instance.onTokenRefresh : const Stream.empty();

  /// One arrived while the app is on screen (the phone shows nothing itself).
  static Stream<Object> get arrived => _ready ? FirebaseMessaging.onMessage : const Stream.empty();

  /// The customer tapped one while the app was in the background.
  /// Gives what the server sent along: `event` and `url`.
  static Stream<Map<String, dynamic>> get tapped =>
      _ready ? FirebaseMessaging.onMessageOpenedApp.map((m) => m.data) : const Stream.empty();

  /// The same for a tap that started the app; null when it was opened another way.
  static Future<Map<String, dynamic>?> openedApp() async =>
      _ready ? (await FirebaseMessaging.instance.getInitialMessage())?.data : null;
}
