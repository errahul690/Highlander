import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';

bool chatMessageIsNotice(Map<String, dynamic> message) =>
    '${message['systemEvent'] ?? ''}'.isNotEmpty;

String _timerLabel(int seconds) => switch (seconds) {
  86400 => '24 hours',
  604800 => '7 days',
  7776000 => '90 days',
  _ => '',
};

/// The notice text, written from the reader's point of view like WhatsApp:
/// "You turned on…" for your own change, "Asha turned on…" for someone else's.
String chatNoticeText(Map<String, dynamic> message, {required bool own}) {
  if (message['systemEvent'] != 'disappearing') {
    return '${message['content'] ?? ''}';
  }
  final who = own ? 'You' : '${message['senderName'] ?? 'Someone'}';
  final seconds = (message['systemSeconds'] as num?)?.toInt() ?? 0;
  final label = _timerLabel(seconds);
  if (seconds <= 0 || label.isEmpty) {
    return '$who turned off disappearing messages.';
  }
  return '$who turned on disappearing messages. New messages will disappear '
      'from this chat $label after they\'re sent.';
}

/// A centred notice in the chat, such as a disappearing-messages change.
class ChatSystemNotice extends StatelessWidget {
  const ChatSystemNotice({
    super.key,
    required this.message,
    required this.own,
    this.onTap,
  });

  final Map<String, dynamic> message;
  final bool own;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      key: ValueKey('chat-notice-${message['_id']}'),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * .82,
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: const Color(0xFFFFF5D7),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text.rich(
              TextSpan(
                children: [
                  if (message['systemEvent'] == 'disappearing')
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(
                          Icons.timelapse_rounded,
                          size: 14,
                          color: authMuted,
                        ),
                      ),
                    ),
                  TextSpan(text: chatNoticeText(message, own: own)),
                ],
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: Color(0xFF5B5560),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
