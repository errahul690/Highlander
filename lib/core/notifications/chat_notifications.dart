import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'package:Highlanders/core/notifications/notification_router.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';

@pragma('vm:entry-point')
void chatNotificationResponse(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await ChatNotifications.respond(response);
}

// APNs actions launch this headless engine through AppDelegate, including when
// the application UI has never been started in the current process.
@pragma('vm:entry-point')
void notificationActionEntryPoint() {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('highlanders/notification_actions');
  channel.setMethodCallHandler((call) async {
    if (call.method != 'handle') return false;
    final args = Map<String, dynamic>.from(call.arguments as Map);
    return ChatNotifications.respond(
      NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: args['action'] as String?,
        input: args['input'] as String?,
        payload: args['payload'] as String?,
      ),
    );
  });
  unawaited(channel.invokeMethod<void>('ready'));
}

class ChatNotifications {
  static final plugin = FlutterLocalNotificationsPlugin();
  static final visibleChats = <bool Function(Map<String, dynamic>)>{};
  static Future<void>? _initializing;
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  static bool _flushing = false;
  static final _received = <int>{};
  static void clearReceived() => _received.clear();

  static Future<void> prepareNativeReceipts() async {
    await _storage.write(
      key: 'highlanders.push.api-base.v1',
      value: OtpApi.apiBase,
    );
  }

  static Future<void> flush() async {
    if (_flushing || !Session.isSignedIn) return;
    _flushing = true;
    try {
      final prefix = 'highlanders.notification-action.${Session.userId}.';
      final saved = await _storage.readAll();
      for (final entry in saved.entries.where(
        (entry) => entry.key.startsWith(prefix),
      )) {
        final pending = decode(entry.value);
        final data = Map<String, dynamic>.from(pending['data'] as Map);
        if (!await _session(data)) continue;
        final success = await action(
          data,
          '${pending['action']}',
          content: pending['content'] as String?,
        );
        if (success) await plugin.cancel(id: id(data));
      }
    } catch (_) {
      // Keep encrypted actions for the next foreground/reconnect attempt.
    } finally {
      _flushing = false;
    }
  }

  static Map<String, dynamic> decode(String? raw) {
    try {
      final data = jsonDecode(raw ?? '');
      return data is Map ? Map<String, dynamic>.from(data) : {};
    } catch (_) {
      return {};
    }
  }

  static bool isChat(Map<String, dynamic> data) =>
      ['chat', 'room'].contains(data['kind']) &&
      RegExp(r'^[a-fA-F0-9]{24}$').hasMatch('${data['messageId'] ?? ''}');

  static bool isVisible(Map<String, dynamic> data) =>
      visibleChats.any((visible) => visible(data));

  static Future<void> initialize() => _initializing ??= _initialize();

  static Future<void> _initialize() async {
    try {
      await plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                'highlanders_chat',
                actions: [
                  DarwinNotificationAction.text(
                    'reply',
                    'Reply',
                    buttonTitle: 'Send',
                    placeholder: 'Message',
                  ),
                  DarwinNotificationAction.plain('read', 'Mark as read'),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: (response) =>
            unawaited(respond(response)),
        onDidReceiveBackgroundNotificationResponse: chatNotificationResponse,
      );
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  static Future<bool> _session(Map<String, dynamic> data) async {
    if (Session.token.isEmpty) await Session.restore();
    final recipient = '${data['recipientEmail'] ?? ''}'.toLowerCase();
    return Session.isSignedIn &&
        (recipient.isEmpty || recipient == Session.email.toLowerCase());
  }

  static Future<bool> action(
    Map<String, dynamic> data,
    String action, {
    String? content,
  }) async {
    if (!isChat(data) || !await _session(data)) return false;
    final session = Session.token;
    final pendingKey =
        'highlanders.notification-action.${Session.userId}.${data['messageId']}.$action';
    try {
      if (action != 'delivered') {
        await _storage.write(
          key: pendingKey,
          value: jsonEncode({
            'data': {...data, 'recipientEmail': Session.email},
            'action': action,
            'content': content,
          }),
        );
      }
      if (OtpApi.apiBase.isEmpty) await OtpApi.loadEnvironment();
      if (Session.token != session) return false;
      final response = await http
          .post(
            Uri.parse('${OtpApi.apiBase}/api/community/notification-actions'),
            headers: {
              'Authorization': 'Bearer $session',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'messageId': data['messageId'],
              'action': action,
              if (content != null) 'content': content,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        debugPrint(
          '[push] stage=notification_action code=http_${response.statusCode} action=$action',
        );
      }
      if (action != 'delivered' &&
          (response.statusCode == 200 ||
              (response.statusCode >= 400 &&
                  response.statusCode < 500 &&
                  response.statusCode != 429))) {
        await _storage.delete(key: pendingKey);
      }
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> respond(NotificationResponse response) async {
    final data = decode(response.payload);
    if (!await _session(data)) return false;
    final actionId = response.actionId;
    if (actionId != 'reply' && actionId != 'read') {
      NotificationRouter.handle(response.payload);
      return true;
    }
    final content = response.input?.trim();
    if (actionId == 'reply' && (content == null || content.isEmpty))
      return false;
    final success = await action(data, actionId!, content: content);
    if (success) {
      await plugin.cancel(id: id(data));
    } else {
      await show(
        data,
        'Action could not be completed',
        actionId == 'reply'
            ? 'Reply was not sent. Open the chat to try again.'
            : 'Open the chat to mark this message as read.',
        actions: false,
      );
    }
    return success;
  }

  // Stable across background engines and app restarts, unlike String.hashCode.
  static int id(Map<String, dynamic> data) {
    final key =
        '${data['recipientEmail']}|${data['messageId'] ?? data['roomId'] ?? data['email']}';
    var hash = 0;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  static Future<void> show(
    Map<String, dynamic> data,
    String title,
    String body, {
    bool actions = true,
  }) async {
    if (!await _session(data)) return;
    await initialize();
    final chat = isChat(data) && actions;
    await plugin.show(
      id: id(data),
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'highlanders_messages',
          'Messages',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          onlyAlertOnce: true,
          category: chat ? AndroidNotificationCategory.message : null,
          actions: chat
              ? const [
                  AndroidNotificationAction(
                    'reply',
                    'Reply',
                    inputs: [AndroidNotificationActionInput(label: 'Message')],
                    cancelNotification: false,
                    semanticAction: SemanticAction.reply,
                  ),
                  AndroidNotificationAction(
                    'read',
                    'Mark as read',
                    cancelNotification: false,
                    semanticAction: SemanticAction.markAsRead,
                  ),
                ]
              : const [],
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
          categoryIdentifier: chat ? 'highlanders_chat' : null,
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  static Future<void> receive(
    Map<String, dynamic> data,
    String title,
    String body, {
    required bool foreground,
    bool nativeAlert = false,
  }) async {
    if (!await _session(data)) return;
    final visible = foreground && isVisible(data);
    final chat = isChat(data);
    final notificationId = id(data);
    final firstReceipt = !chat || _received.add(notificationId);
    if (_received.length > 256) _received.remove(_received.first);
    if (visible) debugPrint('[push] stage=notification_display code=suppressed_current_chat');
    if (firstReceipt && !visible && !(!foreground && nativeAlert)) {
      try {
        await show(data, title, body);
        debugPrint('[push] stage=notification_display code=shown');
      } catch (_) {
        _received.remove(notificationId);
        // Receipt means the device received the message, even when OS settings
        // prevent this notification from being displayed.
      }
    }
    if (chat) await action(data, visible ? 'read' : 'delivered');
  }
}
