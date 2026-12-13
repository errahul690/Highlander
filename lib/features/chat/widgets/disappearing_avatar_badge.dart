import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';

/// Wraps an avatar and, when disappearing messages are on for the chat, adds
/// a small timer badge at its bottom right, like WhatsApp. The setting is
/// shared by the chat, so both people see it.
class DisappearingAvatarBadge extends StatelessWidget {
  const DisappearingAvatarBadge({
    super.key,
    required this.child,
    required this.seconds,
    this.size = 18,
  });

  final Widget child;
  final num? seconds;
  final double size;

  @override
  Widget build(BuildContext context) {
    if ((seconds ?? 0) <= 0) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            key: const ValueKey('disappearing-badge'),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: brandAccent,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Icon(
              Icons.timelapse_rounded,
              size: size * .66,
              color: Colors.white,
              semanticLabel: 'Disappearing messages on',
            ),
          ),
        ),
      ],
    );
  }
}
