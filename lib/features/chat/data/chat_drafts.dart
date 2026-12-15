import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:Highlanders/core/session/session.dart';

/// Local, account-scoped chat drafts. Drafts stay on this device.
class ChatDrafts {
  ChatDrafts._();

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  static final Map<String, Map<String, String>> _cache = {};
  static final Map<String, Map<String, Map<String, String>>> _labels = {};
  static final Map<String, Future<void>> _loads = {};
  static final Map<String, Future<void>> _writes = {};
  static final Map<String, Map<String, String?>> _pending = {};
  static final Map<String, Map<String, Map<String, String>>> _pendingLabels = {};

  static String directKey(String email) =>
      'direct:${email.trim().toLowerCase()}';

  static String roomKey(String kind, String id) => '$kind:$id';

  static String get _storageKey {
    final account = Session.userId.isNotEmpty
        ? Session.userId
        : Session.email.trim().toLowerCase();
    return 'highlanders.chat-drafts.v1.$account';
  }

  static Future<void> _ensureLoaded(String storageKey) {
    if (_cache.containsKey(storageKey)) return Future<void>.value();
    return _loads.putIfAbsent(storageKey, () async {
      try {
        final raw = await _storage.read(key: storageKey);
        final parsed = raw == null ? null : jsonDecode(raw);
        final draftData = parsed is Map && parsed['drafts'] is Map
            ? parsed['drafts'] as Map
            : parsed;
        _cache[storageKey] = draftData is Map
            ? draftData.map<String, String>(
                (key, value) => MapEntry('$key', '$value'),
              )
            : <String, String>{};
        final labelData = parsed is Map ? parsed['labels'] : null;
        _labels[storageKey] = labelData is Map
            ? labelData.map<String, Map<String, String>>(
                (key, value) => MapEntry(
                  '$key',
                  value is Map
                      ? value.map<String, String>(
                          (field, fieldValue) =>
                              MapEntry('$field', '$fieldValue'),
                        )
                      : <String, String>{},
                ),
              )
            : <String, Map<String, String>>{};
      } catch (_) {
        _cache[storageKey] = <String, String>{};
        _labels[storageKey] = <String, Map<String, String>>{};
      }
    }).whenComplete(() => _loads.remove(storageKey));
  }

  static Future<void> save(
    String chatKey,
    String text, {
    String? title,
    String? image,
    bool isCare = false,
  }) {
    final storageKey = _storageKey;
    final changes = _pending.putIfAbsent(storageKey, () => {});
    changes[chatKey] = text.trim().isEmpty ? null : text;
    if (title != null || image != null || isCare) {
      _pendingLabels.putIfAbsent(storageKey, () => {})[chatKey] = {
        if (title != null && title.trim().isNotEmpty) 'title': title,
        if (image != null && image.trim().isNotEmpty) 'image': image,
        if (isCare) 'isCare': 'true',
        'updatedAt': DateTime.now().toIso8601String(),
      };
    }

    final previous = _writes[storageKey] ?? Future<void>.value();
    final next = previous.catchError((_) {}).then((_) async {
      await _ensureLoaded(storageKey);
      final pending = _pending[storageKey]!;
      final snapshot = Map<String, String?>.from(pending);
      final labels = _pendingLabels[storageKey] ?? {};
      final labelSnapshot = Map<String, Map<String, String>>.from(labels);
      final drafts = _cache[storageKey]!;
      final savedLabels = _labels[storageKey]!;
      for (final entry in snapshot.entries) {
        if (entry.value == null) {
          drafts.remove(entry.key);
        } else {
          drafts[entry.key] = entry.value!;
        }
        if (pending[entry.key] == entry.value) pending.remove(entry.key);
      }
      for (final entry in labelSnapshot.entries) {
        savedLabels[entry.key] = entry.value;
        if (identical(labels[entry.key], entry.value)) {
          labels.remove(entry.key);
        }
      }
      try {
        await _storage.write(
          key: storageKey,
          value: jsonEncode({'drafts': drafts, 'labels': savedLabels}),
        );
      } catch (_) {
        for (final entry in snapshot.entries) {
          pending.putIfAbsent(entry.key, () => entry.value);
        }
        for (final entry in labelSnapshot.entries) {
          labels.putIfAbsent(entry.key, () => entry.value);
        }
      }
    });
    _writes[storageKey] = next.catchError((_) {});
    return _writes[storageKey]!;
  }

  static Future<Map<String, String>> readAll() async {
    final storageKey = _storageKey;
    await (_writes[storageKey] ?? Future<void>.value());
    await _ensureLoaded(storageKey);
    final drafts = Map<String, String>.from(_cache[storageKey]!);
    final pending = _pending[storageKey] ?? <String, String?>{};
    for (final entry in pending.entries) {
      if (entry.value == null) {
        drafts.remove(entry.key);
      } else {
        drafts[entry.key] = entry.value!;
      }
    }
    return drafts;
  }

  static Future<Map<String, Map<String, String>>> readLabels() async {
    final storageKey = _storageKey;
    await (_writes[storageKey] ?? Future<void>.value());
    await _ensureLoaded(storageKey);
    final labels = Map<String, Map<String, String>>.from(
      _labels[storageKey]!,
    );
    labels.addAll(_pendingLabels[storageKey] ?? {});
    return labels;
  }
}
