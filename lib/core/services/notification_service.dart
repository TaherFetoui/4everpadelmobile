import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_client.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  static bool _initialized = false;
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static void Function(int bookingId)? _onOpenMatch;

  static Future<void> initialize(
    AuthState auth, {
    void Function(int bookingId)? onOpenMatch,
  }) async {
    if (kIsWeb) return;
    if (_initialized) return;
    _initialized = true;
    _onOpenMatch = onOpenMatch;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // Setup local notifications channel for foreground alerts
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      await _localNotifications.initialize(
        settings: InitializationSettings(android: androidSettings, iOS: iosSettings),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null) return;
          try {
            final data = jsonDecode(payload);
            if (data is Map<String, dynamic>) _handleOpenMatch(data);
          } catch (_) {}
        },
      );

      // Request notification permission from user
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        auth.addListener(() async {
          try {
            if (auth.isLoggedIn) {
              final t = await messaging.getToken();
              if (t != null) await _registerToken(t, auth.token);
            }
          } catch (_) {}
        });
        final token = await messaging.getToken();
        if (token != null && auth.isLoggedIn) {
          await _registerToken(token, auth.token);
        }

        // Listen for token refresh
        messaging.onTokenRefresh.listen((newToken) {
          if (auth.isLoggedIn) _registerToken(newToken, auth.token);
        });

        FirebaseMessaging.onMessageOpenedApp.listen(
          (message) => _handleOpenMatch(message.data),
        );
        final initialMessage = await messaging.getInitialMessage();
        if (initialMessage != null) _handleOpenMatch(initialMessage.data);

        // Handle foreground notifications (show banner alert)
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final notification = message.notification;
          if (notification != null) {
            _localNotifications.show(
              id: notification.hashCode,
              title: notification.title,
              body: notification.body,
              payload: jsonEncode(message.data),
              notificationDetails: const NotificationDetails(
                android: AndroidNotificationDetails(
                  '4ever_padel_channel',
                  'Réservations & Alertes 4EVER PADEL',
                  importance: Importance.max,
                  priority: Priority.high,
                ),
                iOS: DarwinNotificationDetails(
                  presentAlert: true,
                  presentBadge: true,
                  presentSound: true,
                ),
              ),
            );
          }
        });
      }
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  static void _handleOpenMatch(Map<String, dynamic> data) {
    if (data['type'] != 'open_match') return;
    final bookingId = int.tryParse('${data['booking_id'] ?? ''}');
    if (bookingId != null && bookingId > 0) _onOpenMatch?.call(bookingId);
  }

  static Future<bool> enableWeb(AuthState auth) async {
    if (!kIsWeb || !auth.can('notifications') || !auth.isLoggedIn) return false;
    const key = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const sender = String.fromEnvironment('FIREBASE_SENDER_ID');
    const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const vapid = String.fromEnvironment('FIREBASE_VAPID_KEY');
    if ([key,appId,sender,project,vapid].any((v)=>v.isEmpty)) return false;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: const FirebaseOptions(apiKey:key,appId:appId,messagingSenderId:sender,projectId:project));
    }
    final messaging=FirebaseMessaging.instance;
    final permission=await messaging.requestPermission();
    if (permission.authorizationStatus!=AuthorizationStatus.authorized) return false;
    final token=await messaging.getToken(vapidKey:vapid);
    if(token==null)return false;
    await ApiClient.post('auth.php?action=register_fcm_token',{'fcm_token':token,'platform':'web'},token:auth.token);
    return true;
  }

  static Future<void> _registerToken(String fcmToken, String? authToken) async {
    if (authToken == null || authToken.isEmpty) return;
    try {
      final platform = kIsWeb ? 'web' : (Platform.isIOS ? 'ios' : 'android');
      await ApiClient.post(
        'auth.php?action=register_fcm_token',
        {'fcm_token': fcmToken, 'platform': platform},
        token: authToken,
      );
    } catch (_) {}
  }
}
