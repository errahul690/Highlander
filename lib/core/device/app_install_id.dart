import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:Highlanders/features/auth/data/otp_api.dart';

/// Stable per-device identifier for counting unique app installs.
///
/// Android: `ANDROID_ID`, which survives uninstall/reinstall (it changes only
/// on factory reset or a different signing key).
/// iOS: a random UUID kept in the Keychain, which survives reinstall. The
/// `this_device` accessibility keeps it out of backups, so a new phone
/// restored from a backup is counted as a new device.
///
/// Server format: `android:<id>` or `ios:<uuid>`.
class AppInstallId {
  AppInstallId._();

  static const _channel = MethodChannel('highlanders/install_id');
  static const _storage = FlutterSecureStorage();
  static const _idKey = 'highlanders.install_id.v1';
  static const _registeredKey = 'highlanders.install_id.registered.v1';
  static const _iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );
  // Old Android 2.2 devices shared this value; never treat it as unique.
  static const _brokenAndroidId = '9774d56d682e549c';
  static final _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static Future<String>? _pending;
  static Future<void>? _registration;

  /// The device ID, or an empty string when unavailable (tests, web, errors).
  static Future<String> get() {
    return _pending ??= _resolve().catchError((Object _) {
      _pending = null;
      return '';
    });
  }

  /// Registers this device once per install; safe to call on every launch.
  static Future<void> register() {
    return _registration ??= _register().catchError((Object _) {
      // Retry on the next launch; never block or break startup.
      _registration = null;
    });
  }

  static Future<String> _resolve() async {
    if (kIsWeb) return '';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final androidId = await _androidId();
        return 'android:${androidId.isNotEmpty ? androidId : await _storedUuid()}';
      case TargetPlatform.iOS:
        return 'ios:${await _storedUuid()}';
      default:
        return '';
    }
  }

  static Future<String> _androidId() async {
    try {
      final raw = await _channel.invokeMethod<String>('androidId');
      final value = (raw ?? '').trim().toLowerCase();
      if (!RegExp(r'^[0-9a-f]{1,64}$').hasMatch(value)) return '';
      // Some devices drop leading zeros; the server expects 16+ characters.
      final id = value.padLeft(16, '0');
      if (id == _brokenAndroidId || RegExp(r'^0+$').hasMatch(id)) return '';
      return id;
    } on MissingPluginException {
      return '';
    } on PlatformException {
      return '';
    }
  }

  static Future<String> _storedUuid() async {
    final stored = await _storage.read(key: _idKey, iOptions: _iosOptions);
    if (stored != null && _uuidPattern.hasMatch(stored)) return stored;
    final created = _uuidV4();
    await _storage.write(key: _idKey, value: created, iOptions: _iosOptions);
    return created;
  }

  static String _uuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static Future<void> _register() async {
    final id = await get();
    final base = OtpApi.apiBase;
    if (id.isEmpty || base.isEmpty) return;
    final done = await _storage.read(key: _registeredKey, iOptions: _iosOptions);
    if (done == id) return;
    final response = await http
        .post(
          Uri.parse('$base/api/user/installations/register'),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'deviceId': id}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map || data['success'] != true) {
      throw StateError('Install registration failed');
    }
    await _storage.write(key: _registeredKey, value: id, iOptions: _iosOptions);
  }
}
