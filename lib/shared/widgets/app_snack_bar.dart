import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/core/theme/theme.dart';

enum AppSnackBarTone { success, error }

/// Floating confirmation card: a tinted icon, a short title and optional detail.
///
/// Use for outcomes the user should notice, e.g. "Profile updated".
void showAppSnackBar(
  BuildContext context, {
  required String title,
  String? message,
  AppSnackBarTone tone = AppSnackBarTone.success,
  Duration duration = const Duration(milliseconds: 2600),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        // Let the card's own soft shadow show instead of being cut off.
        clipBehavior: Clip.none,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: duration,
        content: _AppSnackCard(title: title, message: message, tone: tone),
      ),
    );
}

class _AppSnackCard extends StatelessWidget {
  const _AppSnackCard({
    required this.title,
    required this.message,
    required this.tone,
  });

  final String title;
  final String? message;
  final AppSnackBarTone tone;

  @override
  Widget build(BuildContext context) {
    final success = tone == AppSnackBarTone.success;
    final accent = success ? const Color(0xFF1F8A5B) : brandAccent;
    final tint = success ? const Color(0xFFE6F5EE) : brandAccentLight;
    final detail = message?.trim() ?? '';
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEDE7EA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x172A0A18),
              blurRadius: 18,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
              child: Icon(
                success ? Icons.check_rounded : Icons.error_outline_rounded,
                color: accent,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: clubFontFamily,
                      color: clubInk,
                      fontSize: 14.5,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: clubFontFamily,
                        color: authMuted,
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
