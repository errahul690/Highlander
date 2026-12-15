import 'package:flutter/material.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';

/// Bundled default wallpaper: available offline and independent of admin uploads.
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({
    super.key,
    required this.child,
    this.theme = 'default',
    this.dimmed = false,
  });

  final Widget child;
  final String theme;
  final bool dimmed;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Color(0xFFFFF9FB)),
      if (theme == 'default')
        Image.asset(
          'assets/images/chat-background.png',
          key: const ValueKey('default-chat-background'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
          excludeFromSemantics: true,
        )
      else
        ColoredBox(
          color: switch (theme) {
            'rose' => const Color(0xFFF9EDF1),
            'sage' => const Color(0xFFEDF5EF),
            'sky' => const Color(0xFFEDF3FB),
            'sand' => const Color(0xFFF8F0DF),
            _ => const Color(0xFFFFF9FB),
          },
        ),
      if (dimmed) ColoredBox(color: brandAccent.withValues(alpha: .18)),
      child,
    ],
  );
}
