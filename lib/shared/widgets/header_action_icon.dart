import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Bundled artwork for club header actions.
class ClubHeaderIcon extends StatefulWidget {
  const ClubHeaderIcon({
    super.key,
    required this.icon,
    this.pulse = false,
    this.unreadCount = 0,
  });

  final IconData icon;
  final bool pulse;
  final int unreadCount;

  @override
  State<ClubHeaderIcon> createState() => _ClubHeaderIconState();
}

class _ClubHeaderIconState extends State<ClubHeaderIcon>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  void _syncMotion() {
    final animate =
        (widget.pulse || widget.unreadCount > 0) &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (animate && !_animation.isAnimating) {
      _animation.repeat();
    } else if (!animate && _animation.isAnimating) {
      _animation.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(ClubHeaderIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final unread = widget.unreadCount > 0;
      final phase = const Interval(.12, .33).transform(_animation.value);
      final pulse = widget.pulse ? math.sin(math.pi * phase) : 0.0;
      final bellPhase = const Interval(.52, .70).transform(_animation.value);
      final swing = unread
          ? math.sin(bellPhase * 6 * math.pi) * (1 - bellPhase) * .20
          : 0.0;
      final isSupport = widget.icon == Icons.support_agent_rounded;
      final glyph = isSupport
          ? ClipRect(
              child: ColorFiltered(
                // Use the green channel as an alpha mask for the white artwork.
                colorFilter: const ColorFilter.matrix([
                  0, 0, 0, 0, 255, // Red
                  0, 0, 0, 0, 255, // Green
                  0, 0, 0, 0, 255, // Blue
                  0, 1.13, 0, 0, -25, // Alpha
                ]),
                child: Image.asset(
                  'assets/images/helpdesk.gif',
                  width: 24,
                  height: 24,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            )
          : Icon(widget.icon, size: 22, color: Colors.white);
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: Center(
              child: Transform.rotate(
                angle: swing,
                alignment: Alignment.topCenter,
                child: Transform.scale(
                  scale: isSupport ? 1 + pulse * .02 : 1 + pulse * .08,
                  child: glyph,
                ),
              ),
            ),
          ),
          if (unread)
            PositionedDirectional(
              end: -2,
              top: -3,
              child: Semantics(
                label: '${widget.unreadCount} unread notifications',
                excludeSemantics: true,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 15,
                    minHeight: 15,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE1E8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    widget.unreadCount > 9 ? '9+' : '${widget.unreadCount}',
                    style: const TextStyle(
                      color: Color(0xFF780022),
                      fontSize: 9,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
