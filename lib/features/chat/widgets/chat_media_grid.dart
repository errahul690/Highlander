import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/features/chat/utils/chat_dates.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_image.dart';

/// Width of a photo inside a chat bubble (single photo or album grid).
const double chatMediaWidth = 250;

/// Photos sent this close together by the same sender form one album.
const Duration _albumWindow = Duration(seconds: 90);

String chatPhotoUrl(Map<String, dynamic> message) {
  final raw = '${message['attachmentUrl'] ?? message['image'] ?? ''}';
  return raw.startsWith('/') ? '${OtpApi.apiBase}$raw' : raw;
}

/// True for a live message whose only attachment is a photo.
bool chatMessageIsPhoto(Map<String, dynamic> message) {
  if (message['deletedAt'] != null) return false;
  if ('${message['sharedPostId'] ?? ''}'.isNotEmpty) return false;
  final raw = '${message['attachmentUrl'] ?? message['image'] ?? ''}';
  if (raw.isEmpty) return false;
  final type = '${message['attachmentType'] ?? ''}';
  return type.startsWith('image/') ||
      (type.isEmpty && message['image'] != null);
}

bool _plainPhoto(Map<String, dynamic> message) =>
    chatMessageIsPhoto(message) &&
    message['_id'] != null &&
    message['pinnedAt'] == null;

/// Groups consecutive photos from one sender into albums, WhatsApp style.
/// Only the last photo of an album may carry a caption, and only the first may
/// quote a reply. Every other message stays in a group of its own.
List<List<Map<String, dynamic>>> groupChatMessages(
  List<Map<String, dynamic>> messages, {
  bool Function(Map<String, dynamic> message)? canJoin,
}) {
  final groups = <List<Map<String, dynamic>>>[];
  for (final message in messages) {
    final group = groups.isEmpty ? null : groups.last;
    final previous = group?.last;
    if (group != null &&
        previous != null &&
        _plainPhoto(previous) &&
        _plainPhoto(message) &&
        (canJoin == null || (canJoin(previous) && canJoin(message))) &&
        previous['senderEmail'] == message['senderEmail'] &&
        // Forwarded photos form their own album under one "Forwarded" label.
        (previous['forwarded'] == true) == (message['forwarded'] == true) &&
        '${previous['content'] ?? ''}'.trim().isEmpty &&
        message['replyTo'] is! Map) {
      final a = messageDate(previous);
      final b = messageDate(message);
      if (a != null &&
          b != null &&
          sameChatDay(a, b) &&
          b.difference(a).abs() <= _albumWindow) {
        group.add(message);
        continue;
      }
    }
    groups.add([message]);
  }
  return groups;
}

/// A photo album laid out as a grid: 2 side by side, 3 as one wide over two,
/// 4 or more as a 2×2 grid whose last tile shows how many more there are.
class ChatMediaGrid extends StatelessWidget {
  const ChatMediaGrid({super.key, required this.messages});

  final List<Map<String, dynamic>> messages;

  static const double _gap = 2;

  Widget _tile(
    BuildContext context,
    Map<String, dynamic> message,
    double width,
    double height,
  ) => ChatMediaImage(
    key: ValueKey('chat-grid-photo-${message['_id']}'),
    url: chatPhotoUrl(message),
    thumbnail: '${message['attachmentThumbnail'] ?? ''}',
    mediaWidth: (message['attachmentWidth'] as num?)?.toDouble(),
    mediaHeight: (message['attachmentHeight'] as num?)?.toDouble(),
    preview: '${message['attachmentPreview'] ?? ''}',
    width: width,
    height: height,
    openOnTap: true,
    compact: true,
  );

  void _openAlbum(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChatAlbumScreen(messages: messages),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.min(
        chatMediaWidth,
        constraints.maxWidth.isFinite ? constraints.maxWidth : chatMediaWidth,
      );
      final half = (width - _gap) / 2;
      final count = messages.length;
      if (count == 0) return const SizedBox.shrink();
      if (count == 1) {
        return _tile(context, messages[0], width, width * .75);
      }
      if (count == 2) {
        return SizedBox(
          width: width,
          child: Row(
            children: [
              _tile(context, messages[0], half, half * 1.3),
              const SizedBox(width: _gap),
              _tile(context, messages[1], half, half * 1.3),
            ],
          ),
        );
      }
      if (count == 3) {
        return SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _tile(context, messages[0], width, half),
              const SizedBox(height: _gap),
              Row(
                children: [
                  _tile(context, messages[1], half, half),
                  const SizedBox(width: _gap),
                  _tile(context, messages[2], half, half),
                ],
              ),
            ],
          ),
        );
      }
      final more = count - 4;
      Widget last = _tile(context, messages[3], half, half);
      if (more > 0) {
        last = SizedBox(
          width: half,
          height: half,
          child: Stack(
            fit: StackFit.expand,
            children: [
              last,
              Material(
                color: const Color(0x8C000000),
                child: InkWell(
                  key: const ValueKey('chat-album-more'),
                  onTap: () => _openAlbum(context),
                  child: Center(
                    child: Text(
                      '+$more',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _tile(context, messages[0], half, half),
                const SizedBox(width: _gap),
                _tile(context, messages[1], half, half),
              ],
            ),
            const SizedBox(height: _gap),
            Row(
              children: [
                _tile(context, messages[2], half, half),
                const SizedBox(width: _gap),
                last,
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Every photo of an album, one under the other.
class ChatAlbumScreen extends StatelessWidget {
  const ChatAlbumScreen({super.key, required this.messages});

  final List<Map<String, dynamic>> messages;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${messages.length} photos')),
    body: ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final message = messages[index];
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ChatMediaImage(
            url: chatPhotoUrl(message),
            thumbnail: '${message['attachmentThumbnail'] ?? ''}',
            mediaWidth: (message['attachmentWidth'] as num?)?.toDouble(),
            mediaHeight: (message['attachmentHeight'] as num?)?.toDouble(),
            preview: '${message['attachmentPreview'] ?? ''}',
            width: MediaQuery.sizeOf(context).width,
            openOnTap: true,
            clampAspect: false,
          ),
        );
      },
    ),
  );
}
