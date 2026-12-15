import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:Highlanders/core/theme/theme.dart';

/// Shared compact message layout for private, community and support chats.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.own,
    this.text = '',
    this.deleted = false,
    this.leading,
    this.author,
    this.onAuthorTap,
    this.time = '',
    this.status,
    this.starred = false,
    this.edited = false,
    this.searchQuery = '',
    this.mediaWidth,
  });

  /// Set when [leading] is a photo or album of this width: the photo then
  /// fills the bubble edge to edge, like WhatsApp.
  final double? mediaWidth;

  final bool own;
  final bool starred, edited, deleted;
  final String text, time;
  final String searchQuery;
  final String? author;

  /// Opens the sender's info when their name is tapped (group chats).
  final VoidCallback? onAuthorTap;
  final Widget? leading, status;

  @override
  Widget build(BuildContext context) {
    final deliveryStatus = deleted ? null : status;
    Widget receiptFor({bool onPhoto = false}) {
      final color = onPhoto ? Colors.white : const Color(0xFF83808A);
      final shadows = onPhoto
          ? const [Shadow(color: Color(0x99000000), blurRadius: 3)]
          : null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 14,
            child: Visibility(
              visible: starred,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: const Icon(
                Icons.star_rounded,
                size: 12,
                color: Color(0xFFAD852D),
                semanticLabel: 'Starred',
              ),
            ),
          ),
          if (edited)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                'edited',
                style: TextStyle(fontSize: 11, color: color, shadows: shadows),
              ),
            ),
          if (time.isNotEmpty)
            Text(
              time,
              style: TextStyle(
                fontFamily: clubFontFamily,
                fontSize: 11,
                height: 1.2,
                color: color,
                shadows: shadows,
              ),
            ),
          if (deliveryStatus != null) ...[
            const SizedBox(width: 3),
            deliveryStatus,
          ],
        ],
      );
    }

    final receipt = receiptFor();
    final media = mediaWidth != null && !deleted && leading != null;
    final hasReceipt = time.isNotEmpty || deliveryStatus != null;
    final maxWidth = MediaQuery.sizeOf(context).width * .8;
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: media ? math.min(maxWidth, mediaWidth! + 6) : maxWidth,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: media
            ? const EdgeInsets.all(3)
            : deleted
            ? const EdgeInsets.fromLTRB(10, 7, 10, 5)
            : const EdgeInsets.fromLTRB(10, 8, 10, 6),
        decoration: BoxDecoration(
          color: deleted
              ? const Color(0xFFF1F0F2)
              : own
              ? const Color(0xFFF7E8ED)
              : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(own ? 14 : 5),
            topRight: Radius.circular(own ? 5 : 14),
            bottomLeft: const Radius.circular(14),
            bottomRight: const Radius.circular(14),
          ),
          border: Border.all(
            color: deleted
                ? const Color(0xFFD4D1D7)
                : own
                ? const Color(0xFFEEDAE2)
                : const Color(0xFFECE9E6),
            width: deleted ? .8 : .6,
          ),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: clubFontFamily,
            fontFamilyFallback: const [
              'Noto Color Emoji',
              'Apple Color Emoji',
              'Segoe UI Emoji',
            ],
            fontSize: 16,
            height: 1.35,
            fontWeight: FontWeight.w400,
            color: Color(0xFF242127),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (author != null)
                Padding(
                  padding: media
                      ? const EdgeInsets.fromLTRB(7, 3, 7, 4)
                      : const EdgeInsets.only(bottom: 3),
                  child: GestureDetector(
                    key: const ValueKey('chat-message-author'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onAuthorTap,
                    child: Semantics(
                      button: onAuthorTap != null,
                      hint: onAuthorTap == null ? null : 'View profile',
                      child: Text(
                        author!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: authRed,
                        ),
                      ),
                    ),
                  ),
                ),
              if (media && text.isEmpty && hasReceipt)
                Stack(
                  children: [
                    leading!,
                    // WhatsApp style: white time and ticks right on the photo,
                    // no background; a faint text shadow keeps them legible.
                    Positioned(
                      right: 7,
                      bottom: 5,
                      child: IgnorePointer(child: receiptFor(onPhoto: true)),
                    ),
                  ],
                )
              else if (!deleted && leading != null)
                leading!,
              // Photo caption: text on the left, time pinned to the bottom
              // right corner under the photo, like WhatsApp.
              if (text.isNotEmpty && media)
                Padding(
                  key: const ValueKey('media-caption'),
                  padding: const EdgeInsets.fromLTRB(7, 5, 7, 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: _messageText()),
                      if (hasReceipt) ...[
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: receipt,
                        ),
                      ],
                    ],
                  ),
                )
              else if (text.isNotEmpty)
                Padding(
                  padding: media
                      ? const EdgeInsets.fromLTRB(7, 5, 7, 3)
                      : EdgeInsets.zero,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      deleted
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.block_flipped,
                                  size: 16,
                                  color: Color(0xFF8A8790),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  text,
                                  style: const TextStyle(
                                    fontFamily: clubFontFamily,
                                    fontSize: 14,
                                    height: 1.25,
                                    fontStyle: FontStyle.italic,
                                    color: Color(0xFF77747C),
                                  ),
                                ),
                              ],
                            )
                          : _messageText(),
                      if (time.isNotEmpty || deliveryStatus != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: receipt,
                        ),
                    ],
                  ),
                )
              else if (!media && hasReceipt)
                Align(
                  alignment: Alignment.centerRight,
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: receipt,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageText() {
    final linkMatches = RegExp(
      r'https?://[^\s]+',
      caseSensitive: false,
    ).allMatches(text).toList();
    if (searchQuery.isEmpty && linkMatches.isNotEmpty) {
      final spans = <TextSpan>[];
      var end = 0;
      for (final match in linkMatches) {
        if (match.start > end) {
          spans.add(TextSpan(text: text.substring(end, match.start)));
        }
        final link = text.substring(match.start, match.end);
        spans.add(
          TextSpan(
            text: link,
            style: const TextStyle(
              color: Color(0xFF1976D2),
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w600,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => launchUrl(
                Uri.parse(link),
                mode: LaunchMode.externalApplication,
              ),
          ),
        );
        end = match.end;
      }
      if (end < text.length) {
        spans.add(TextSpan(text: text.substring(end)));
      }
      return Text.rich(TextSpan(children: spans));
    }
    if (searchQuery.isEmpty) return Text(text);
    final matches = RegExp(
      RegExp.escape(searchQuery),
      caseSensitive: false,
    ).allMatches(text).toList();
    if (matches.isEmpty) return Text(text);
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in matches) {
      if (match.start > end)
        spans.add(TextSpan(text: text.substring(end, match.start)));
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: const TextStyle(
            backgroundColor: Color(0xFFFFDF75),
            color: Color(0xFF242127),
          ),
        ),
      );
      end = match.end;
    }
    if (end < text.length) spans.add(TextSpan(text: text.substring(end)));
    return Text.rich(TextSpan(children: spans));
  }
}

class ChatDateChip extends StatelessWidget {
  const ChatDateChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xF2F6F3F1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFEAE5E1), width: .6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: clubFontFamily,
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w500,
          color: Color(0xFF79737B),
        ),
      ),
    ),
  );
}
