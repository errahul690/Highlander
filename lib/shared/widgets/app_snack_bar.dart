import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';

enum AppSnackBarTone { success, error, info, warning }

/// Shared feedback card. Keep actions such as Retry in the native snackbar so
/// keyboard navigation, screen readers and accessible timeouts still work.
class AppSnackBar extends SnackBar {
  AppSnackBar({
    super.key,
    required Widget content,
    String? message,
    AppSnackBarTone tone = AppSnackBarTone.success,
    super.duration = const Duration(seconds: 3),
    super.action,
  }) : super(
         content: _FeedbackContent(
           message: message,
           tone: tone,
           child: content,
         ),
         behavior: SnackBarBehavior.floating,
         backgroundColor: Colors.white,
         elevation: 6,
         margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
         padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
         shape: const RoundedRectangleBorder(
           borderRadius: BorderRadius.all(Radius.circular(18)),
           side: BorderSide(color: Color(0xFFF0E1E6)),
         ),
         showCloseIcon: true,
         closeIconColor: authMuted,
       );
}

void showAppSnackBar(
  BuildContext context, {
  required String title,
  String? message,
  AppSnackBarTone tone = AppSnackBarTone.success,
  Duration duration = const Duration(seconds: 3),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      AppSnackBar(
        content: Text(title),
        message: message,
        tone: tone,
        duration: duration,
      ),
    );
}

class _FeedbackContent extends StatelessWidget {
  const _FeedbackContent({
    required this.child,
    required this.message,
    required this.tone,
  });

  final Widget child;
  final String? message;
  final AppSnackBarTone tone;

  @override
  Widget build(BuildContext context) {
    final icon = switch (tone) {
      AppSnackBarTone.success => Icons.check_rounded,
      AppSnackBarTone.error => Icons.error_outline_rounded,
      AppSnackBarTone.info => Icons.info_outline_rounded,
      AppSnackBarTone.warning => Icons.warning_amber_rounded,
    };
    final warning = tone == AppSnackBarTone.warning;
    final detail = message?.trim() ?? '';
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: warning ? const Color(0xFFFFF3DC) : const Color(0xFFFBEAF0),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: warning ? const Color(0xFF8A5700) : clubRed,
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: clubFontFamily,
                  color: clubInk,
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
                child: child,
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: const TextStyle(
                    fontFamily: clubFontFamily,
                    color: authMuted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
