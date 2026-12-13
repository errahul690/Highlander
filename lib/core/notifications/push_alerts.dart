import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

import 'package:Highlanders/core/notifications/notification_router.dart';
import 'package:Highlanders/core/notifications/chat_notifications.dart';
import 'package:Highlanders/core/notifications/push_registration_retry.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/core/session/session.dart';

const messageChannelId = 'highlanders_messages';

@pragma('vm:entry-point')
Future<void> firebaseBackgroundMessage(RemoteMessage message) async {
  PushAlerts._log('message_received', 'background');
  try {
    await Firebase.initializeApp();
    await ChatNotifications.receive(
      ChatNotifications.decode(message.data['payload'] as String?),
      message.notification?.title ??
          '${message.data['title'] ?? 'Highlanders'}',
      message.notification?.body ?? '${message.data['body'] ?? ''}',
      foreground: false,
      nativeAlert: message.notification != null,
    );
  } catch (error) {
    PushAlerts._log('background_receive', PushAlerts._errorCode(error));
  }
}

class PushAlerts {
  static bool ready = false;
  static bool _starting = false;
  static bool _stopping = false;
  static bool _listenersAttached = false;
  static bool _enabled = false;
  static int _generation = 0;
  static String _deviceToken = '';
  static String _registeredSession = '';
  static Future<void> _registration = Future<void>.value();
  static final _retry = PushRegistrationRetry();
  static String _retrySession = '';

  static void _log(String stage, String code) {
    // Never log device tokens, auth tokens, message bodies or SDK error text.
    debugPrint(
      '[push] platform=${Platform.operatingSystem} stage=$stage code=$code',
    );
  }

  static String _errorCode(Object error) => error is FirebaseException
      ? error.code
      : error is PlatformException
      ? error.code
      : error.runtimeType.toString();

  static void _scheduleRetry(String session, int generation) {
    _retry.schedule(
      isCurrent: () =>
          _enabled &&
          !_stopping &&
          !ready &&
          generation == _generation &&
          Session.token == session &&
          session.isNotEmpty,
      retry: () => unawaited(start()),
    );
  }

  static void listenForBackgroundMessages() {
    if ((!Platform.isAndroid && !Platform.isIOS) ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundMessage);
  }

  static Future<void> start() async {
    if ((ready && _registeredSession == Session.token) ||
        _starting ||
        _stopping ||
        (!Platform.isAndroid && !Platform.isIOS) ||
        Session.token.isEmpty) {
      return;
    }
    _starting = true;
    _enabled = true;
    if (_retrySession != Session.token) {
      _retry.cancel();
      _retrySession = Session.token;
    } else {
      _retry.cancel(reset: false);
    }
    final generation = _generation;
    final session = Session.token;
    var retryable = true;
    var stage = 'firebase_init';
    try {
      await Firebase.initializeApp();
      if (!_enabled || generation != _generation || Session.token != session) {
        return;
      }
      final messaging = FirebaseMessaging.instance;
      stage = 'notification_permission';
      var permission = Platform.isIOS
          ? await messaging.getNotificationSettings()
          : await messaging.requestPermission();
      if (Platform.isIOS &&
          permission.authorizationStatus != AuthorizationStatus.denied) {
        permission = await messaging.requestPermission();
      }
      _log(stage, permission.authorizationStatus.name);
      if (!_enabled || generation != _generation || Session.token != session) {
        return;
      }
      if (Platform.isIOS &&
          permission.authorizationStatus == AuthorizationStatus.denied) {
        ready = false;
        retryable = false;
        return;
      }
      stage = 'messaging_setup';
      await messaging.setAutoInitEnabled(true);
      await messaging.setForegroundNotificationPresentationOptions(
        // ChatNotifications handles foreground alerts, actions and visible-chat
        // suppression on both platforms. Native presentation would duplicate it.
        alert: false,
        badge: false,
        sound: false,
      );
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              messageChannelId,
              'Messages',
              description: 'New messages and alerts',
              importance: Importance.high,
            ),
          );
      if (!_listenersAttached) {
        FirebaseMessaging.onMessageOpenedApp.listen(_open);
        FirebaseMessaging.onMessage.listen(_foregroundMessage);
        // The server currently addresses registration tokens through multicast.
        // ignore: deprecated_member_use
        messaging.onTokenRefresh.listen(
          (token) => unawaited(_register(token)),
          onError: (Object error) {
            ready = false;
            _log('token_refresh', _errorCode(error));
            _scheduleRetry(Session.token, _generation);
          },
        );
        _listenersAttached = true;
        final initial = await messaging.getInitialMessage();
        if (initial != null) _open(initial);
      }
      if (Platform.isIOS) {
        stage = 'apns_registration';
        final available = await waitForApnsToken(
          readToken: messaging.getAPNSToken,
          isCurrent: () =>
              _enabled && generation == _generation && Session.token == session,
        );
        if (!available) {
          _log(stage, 'apns_token_pending');
          return;
        }
        _log(stage, 'apns_token_received');
      }
      stage = 'fcm_registration';
      // Keep registration tokens compatible with the server's multicast API.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (!_enabled || generation != _generation || Session.token != session) {
        return;
      }
      if (token != null && token.isNotEmpty) {
        await _register(token);
      } else {
        _log(stage, 'fcm_token_missing');
      }
      if (_enabled && generation == _generation && Session.token == session) {
        ready =
            token != null && token.isNotEmpty && _registeredSession == session;
      }
    } catch (error) {
      ready = false;
      _log(stage, _errorCode(error));
    } finally {
      _starting = false;
      if (ready) {
        _retry.cancel();
      } else if (retryable) {
        _scheduleRetry(session, generation);
      }
    }
  }

  static Future<void> stop({String? sessionToken}) async {
    _enabled = false;
    _retry.cancel();
    _retrySession = '';
    _generation++;
    ready = false;
    final auth = sessionToken ?? Session.token;
    final device = _deviceToken;
    _registeredSession = '';
    if ((!Platform.isAndroid && !Platform.isIOS) ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    _stopping = true;
    // Finish any in-flight registration before removing this device.
    await _registration;
    if (auth.isNotEmpty && device.isNotEmpty && OtpApi.apiBase.isNotEmpty) {
      try {
        await http
            .delete(
              Uri.parse('${OtpApi.apiBase}/api/user/push-token'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $auth',
              },
              body: jsonEncode({'token': device}),
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    try {
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      // Invalidate delivery even if server cleanup failed while offline.
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    _deviceToken = '';
    NotificationRouter.pending = null;
    try {
      await FlutterLocalNotificationsPlugin().cancelAll();
    } catch (_) {}
    _stopping = false;
  }

  static Future<void> _foregroundMessage(RemoteMessage message) async {
    if (!_enabled || Session.token.isEmpty) return;
    _log('message_received', 'foreground');
    await ChatNotifications.receive(
      ChatNotifications.decode(message.data['payload'] as String?),
      message.notification?.title ??
          '${message.data['title'] ?? 'Highlanders'}',
      message.notification?.body ?? '${message.data['body'] ?? ''}',
      foreground:
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
  }

  static void _open(RemoteMessage message) {
    if (!_enabled || Session.token.isEmpty) return;
    NotificationRouter.handle(message.data['payload']);
  }

  static Future<void> _register(String token) {
    final session = Session.token;
    final generation = _generation;
    _registration = _registration.then(
      (_) => _saveRegistration(token, session, generation),
    );
    return _registration;
  }

  static Future<void> _saveRegistration(
    String token,
    String session,
    int generation,
  ) async {
    if (!_enabled ||
        generation != _generation ||
        session != Session.token ||
        session.isEmpty ||
        OtpApi.apiBase.isEmpty ||
        token.isEmpty) {
      return;
    }
    _deviceToken = token;
    _registeredSession = '';
    ready = false;
    try {
      await ChatNotifications.prepareNativeReceipts();
      final response = await http
          .post(
            Uri.parse('${OtpApi.apiBase}/api/user/push-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $session',
            },
            body: jsonEncode({
              'token': token,
              'actionableAndroid': Platform.isAndroid,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 &&
          _enabled &&
          generation == _generation &&
          session == Session.token) {
        _registeredSession = session;
        ready = true;
        _retry.cancel();
        _log('backend_registration', 'registered');
      } else {
        _log('backend_registration', 'http_${response.statusCode}');
        _scheduleRetry(session, generation);
      }
    } catch (error) {
      _log('backend_registration', _errorCode(error));
      _scheduleRetry(session, generation);
    }
  }
}
