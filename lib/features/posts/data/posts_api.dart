import 'package:Highlanders/core/network/session_http_client.dart';

import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:Highlanders/features/chat/data/chat_media_cache.dart';
import 'package:Highlanders/features/chat/data/chat_media_metadata.dart';
import 'package:Highlanders/core/media/video_thumbnail.dart';
import 'package:Highlanders/features/chat/data/chat_file_cache.dart';

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/core/network/network_read.dart';

class PostsApi {
  PostsApi({http.Client? client})
    : _client = SessionHttpClient(client ?? http.Client());
  static PostsApi instance = PostsApi();
  final http.Client _client;

  Future<Map<String, dynamic>> uploadChatAttachment({
    required String path,
    required String name,
    required String type,
  }) async {
    final file = File(path);
    final uploadToken = Session.token;
    try {
      if (await file.length() > 15 * 1024 * 1024) {
        throw Exception('Choose a file smaller than 15 MB.');
      }
      final bytes = await file.readAsBytes();
      Future<Map<String, dynamic>> uploadBytes(
        Uint8List content,
        String filename,
        String mime,
      ) async {
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('${OtpApi.apiBase}/api/integration/upload-file'),
        );
        request.headers['Authorization'] = 'Bearer $uploadToken';
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            content,
            filename: filename,
            contentType: MediaType.parse(mime),
          ),
        );
        final response = await http.Response.fromStream(
          await _client.send(request).timeout(const Duration(seconds: 60)),
        );
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode >= 400 || result['success'] != true) {
          throw Exception(result['message'] ?? 'Attachment upload failed.');
        }
        return result;
      }

      final previewBytes = () async {
        if (type.startsWith('image/')) return bytes;
        if (type.startsWith('video/')) {
          final frame = await VideoThumbnail.load(path, local: true);
          if (frame != null) return File(frame).readAsBytes();
        }
        return Uint8List(0);
      }().catchError((Object _) => Uint8List(0));
      final preview = previewBytes
          .then(
            (image) async =>
                image.isEmpty ? Uint8List(0) : await createChatThumbnail(image),
          )
          .catchError((Object _) => Uint8List(0));
      final metadata = previewBytes
          .then(
            (image) async => image.isEmpty
                ? <String, dynamic>{}
                : await createChatMediaMetadata(image),
          )
          .catchError((Object _) => <String, dynamic>{});
      final result = await uploadBytes(bytes, name, type);
      final url = '${result['file_url'] ?? result['url']}';
      String? thumbnail;
      if (type.startsWith('image/') || type.startsWith('video/')) {
        if (type.startsWith('image/') && Session.token == uploadToken) {
          unawaited(ChatMediaCache.instance.seed(url, bytes));
        }
        final small = await preview;
        if (small.isNotEmpty) {
          try {
            final uploaded = await uploadBytes(
              small,
              'chat-preview.png',
              'image/png',
            );
            thumbnail = '${uploaded['file_url'] ?? uploaded['url']}';
            if (Session.token == uploadToken) {
              unawaited(
                ChatMediaCache.instance.seed(
                  thumbnail,
                  small,
                  saveDisplay: false,
                ),
              );
            }
          } catch (_) {
            /* A failed preview must not discard a successful photo upload. */
          }
        }
      }
      if (!type.startsWith('image/') && Session.token == uploadToken) {
        await ChatFileCache.instance.seed(url, name, bytes);
      }
      return {
        'url': url,
        'name': result['originalname'] ?? name,
        'type': result['mimetype'] ?? type,
        'thumbnail': ?thumbnail,
        ...await metadata,
      };
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  Future<String> upload(XFile file) async {
    if (await file.length() > 15 * 1024 * 1024) {
      throw Exception('Choose a file smaller than 15 MB.');
    }
    final extension = file.name.split('.').last.toLowerCase();
    const types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'webp': 'image/webp',
      'avif': 'image/avif',
      'mp4': 'video/mp4',
      'webm': 'video/webm',
    };
    final type = types[extension];
    if (type == null) {
      throw Exception('Choose a supported image, MP4 or WebM video.');
    }
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${OtpApi.apiBase}/api/user/posts/uploads'),
    );
    request.headers['Authorization'] = 'Bearer ${Session.token}';
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        await file.readAsBytes(),
        filename: file.name,
        contentType: MediaType.parse(type),
      ),
    );
    final response = await http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 60)),
    );
    final result = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400 || result['success'] != true) {
      throw Exception(result['message'] ?? 'Upload failed.');
    }
    return result['file_url'] as String;
  }

  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final uri = Uri.parse('${OtpApi.apiBase}$path');
    final sessionToken = Session.token;
    final headers = {
      'Content-Type': 'application/json',
      if (Session.token.isNotEmpty) 'Authorization': 'Bearer ${Session.token}',
    };
    http.Response response;
    if (method == 'POST') {
      response = await _client
          .post(uri, headers: headers, body: jsonEncode(body ?? {}))
          .timeout(timeout);
    } else if (method == 'PUT') {
      response = await _client
          .put(uri, headers: headers, body: jsonEncode(body ?? {}))
          .timeout(timeout);
    } else if (method == 'DELETE') {
      response = await _client.delete(uri, headers: headers).timeout(timeout);
    } else {
      response = await getWithRetry(
        _client,
        uri,
        headers: headers,
        timeout: timeout,
        canRetry: () => Session.token == sessionToken,
      );
    }
    dynamic result;
    try {
      result = jsonDecode(response.body);
    } on FormatException {
      throw ApiRequestException(
        response.statusCode == 401
            ? 'Please log in to continue.'
            : 'Could not load this content. Please try again.',
        response.statusCode,
      );
    }
    if (result is! Map<String, dynamic>) {
      throw Exception('Could not load post.');
    }
    if (result['code'] == 'ACCOUNT_INACTIVE') {
      await Session.invalidate(sessionToken);
    }
    if (response.statusCode == 401) {
      throw ApiRequestException(
        'Please log in to continue.',
        response.statusCode,
      );
    }
    if (response.statusCode >= 400 || result['success'] != true) {
      throw ApiRequestException(
        '${result['message'] ?? 'Request failed.'}',
        response.statusCode,
      );
    }
    return result;
  }

  String get readPath =>
      Session.token.isEmpty ? '/api/public/posts' : '/api/user/posts';
  Future<Map<String, dynamic>> getPost(String id) async =>
      (await request('$readPath/$id'))['post'] as Map<String, dynamic>;

  Future<void> deletePost(String id) async {
    await request('/api/user/posts/$id', method: 'DELETE');
  }

  Future<Map<String, dynamic>> updatePost(
    String id, {
    required String content,
    String? backgroundColor,
    List<String>? images,
    String? video,
  }) async {
    final body = <String, dynamic>{'content': content};
    if (images != null) body['images'] = images;
    if (video != null) body['video'] = video;
    if (backgroundColor != null && backgroundColor.isNotEmpty) {
      body['backgroundColor'] = backgroundColor;
    }
    final res = await request('/api/user/posts/$id', method: 'PUT', body: body);
    return res['post'] as Map<String, dynamic>;
  }

  // Posts the signed-in person asked to publish later; only they see these.
  static const scheduledPath = '/api/user/posts/scheduled';

  Future<List<Map<String, dynamic>>> scheduledPosts() async {
    final res = await request(scheduledPath);
    return (res['posts'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
  }

  Future<Map<String, dynamic>> schedulePost({
    required String content,
    required List<String> images,
    required String video,
    required DateTime publishAt,
  }) async {
    final res = await request(
      scheduledPath,
      method: 'POST',
      body: {
        'content': content,
        'images': images,
        'video': video,
        'publishAt': publishAt.toUtc().toIso8601String(),
      },
    );
    return Map<String, dynamic>.from(res['post'] as Map);
  }

  Future<Map<String, dynamic>> updateScheduledPost(
    String id, {
    String? content,
    DateTime? publishAt,
  }) async {
    final res = await request(
      '$scheduledPath/$id',
      method: 'PUT',
      body: {
        if (content != null) 'content': content,
        if (publishAt != null) 'publishAt': publishAt.toUtc().toIso8601String(),
      },
    );
    return Map<String, dynamic>.from(res['post'] as Map);
  }

  Future<void> deleteScheduledPost(String id) =>
      request('$scheduledPath/$id', method: 'DELETE');

  Future<void> publishScheduledPost(String id) =>
      request('$scheduledPath/$id/publish', method: 'POST');

  Future<void> reportPost(
    String id, {
    required String reason,
    String reportType = 'report_post',
  }) async {
    await request(
      '/api/user/posts/$id/report',
      method: 'POST',
      body: {'reason': reason, 'report_type': reportType},
    );
  }

  Future<List<Map<String, dynamic>>> listMyReports() async {
    final response = await request('/api/user/posts/reported');
    return (response['reports'] as List? ?? const [])
        .whereType<Map>()
        .map((report) => Map<String, dynamic>.from(report))
        .toList();
  }

  Future<void> blockUser(String id) async {
    await request('/api/user/posts/$id/block', method: 'POST');
  }
}
