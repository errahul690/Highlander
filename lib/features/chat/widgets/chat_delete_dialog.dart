import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';

/// Why "Delete for everyone" is not offered, so the dialog can say so.
enum ChatDeleteLimit {
  /// Everyone can be offered.
  none,

  /// Some selected messages were written by other people.
  othersMessages,

  /// The 15 minute window has passed for some of the user's messages.
  expired,
}

/// Asks how to delete the selected messages. Returns `'everyone'`, `'me'` or
/// null when cancelled.
Future<String?> showChatDeleteDialog(
  BuildContext context, {
  required int count,
  required bool canDeleteForEveryone,
  ChatDeleteLimit limit = ChatDeleteLimit.none,
}) => showDialog<String>(
  context: context,
  builder: (context) => _ChatDeleteDialog(
    count: count,
    everyone: canDeleteForEveryone,
    limit: limit,
  ),
);

class _ChatDeleteDialog extends StatelessWidget {
  const _ChatDeleteDialog({
    required this.count,
    required this.everyone,
    required this.limit,
  });

  final int count;
  final bool everyone;
  final ChatDeleteLimit limit;

  static const _danger = Color(0xFFD0283A);

  String get _title =>
      count == 1 ? 'Delete message?' : 'Delete $count messages?';

  String get _body {
    if (everyone) {
      return count == 1
          ? 'Delete for everyone removes it from this chat for all members. Delete for me removes it only from your chat.'
          : 'Delete for everyone removes them from this chat for all members. Delete for me removes them only from your chat.';
    }
    return switch (limit) {
      ChatDeleteLimit.expired =>
        'Delete for everyone is only available for 15 minutes after sending. You can still remove ${count == 1 ? 'it' : 'them'} from your chat.',
      ChatDeleteLimit.othersMessages =>
        'Messages from other people can only be removed from your chat.',
      ChatDeleteLimit.none =>
        'This removes ${count == 1 ? 'it' : 'them'} from your chat only.',
    };
  }

  Widget _option(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required bool primary,
  }) {
    final style = primary
        ? FilledButton.styleFrom(
            backgroundColor: _danger,
            foregroundColor: Colors.white,
          )
        : FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFBEAEC),
            foregroundColor: _danger,
          );
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: ValueKey('chat-delete-$value'),
        style: style.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        onPressed: () => Navigator.pop(context, value),
        icon: Icon(icon, size: 20),
        label: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 28),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFFBEAEC),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delete_outline_rounded,
              color: _danger,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1D24),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Color(0xFF6B6874),
            ),
          ),
          const SizedBox(height: 20),
          if (everyone) ...[
            _option(
              context,
              label: 'Delete for everyone',
              value: 'everyone',
              icon: Icons.groups_outlined,
              primary: true,
            ),
            const SizedBox(height: 10),
          ],
          _option(
            context,
            label: 'Delete for me',
            value: 'me',
            icon: Icons.person_outline,
            primary: !everyone,
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              key: const ValueKey('chat-delete-cancel'),
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: brandAccent,
                minimumSize: const Size.fromHeight(44),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Cancel'),
            ),
          ),
        ],
      ),
    ),
  );
}
