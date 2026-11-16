import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../firebase_options.dart';
import '../screens/alerts_screen.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Background FCM received: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('FCM Permission: ${settings.authorizationStatus}');

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // onRegistered reports an installation identifier, not an FCM push
    // token. Sync the actual token (and future token rotations) instead.
    _messaging.onTokenRefresh.listen(
      (token) => _syncTokenToSupabase(token),
      onError: (Object error) {
        debugPrint('FCM token refresh warning: $error');
      },
    );

    try {
      await _messaging.register();
      final token = await _messaging.getToken();
      if (token != null) await _syncTokenToSupabase(token);
      await _messaging.subscribeToTopic('heatalert_all');
    } catch (e) {
      debugPrint('FCM Setup Warning: $e');
    }

    // 1. Foreground notification handler (nagpapakita ng banner habang bukas ang app)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.notification?.title ?? 'HeatAlert Advisory';
      final body = message.notification?.body ?? 'Check current heat conditions.';
      debugPrint('FCM FOREGROUND: $title - $body');

      final context = navigatorKey.currentContext;
      if (context != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFC04000),
            duration: const Duration(seconds: 5),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 2),
                Text(body, style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
            action: SnackBarAction(
              label: 'VIEW',
              textColor: Colors.white,
              onPressed: () => _openAlertsScreen(),
            ),
          ),
        );
      }
    });

    // 2. Notification tap handler (kapag naka-background ang app at pinindot ng user)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _openAlertsScreen();
    });

    // 3. Terminated state tap handler (kapag sarado ang app at binuksan via notification)
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      Future.delayed(const Duration(milliseconds: 600), _openAlertsScreen);
    }

    // I-sync ang token kapag nag-login ang user
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (data.session != null) {
        try {
          final token = await _messaging.getToken();
          if (token != null) await _syncTokenToSupabase(token);
        } catch (_) {}
      }
    });
  }

  Future<void> _syncTokenToSupabase(String token) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      await Supabase.instance.client
          .from('profiles')
          .update({'device_token': token})
          .eq('user_id', user.id);
    } catch (_) {
      // Respect existing RLS and leave profile writes to the backend where needed.
    }
  }

  void _openAlertsScreen() {
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const AlertsScreen()),
    );
  }
}