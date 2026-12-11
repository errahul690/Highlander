import 'package:Highlanders/core/theme/brand_colors.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';

import 'package:Highlanders/features/chat/data/chat_updates.dart';
import 'package:Highlanders/features/chat/widgets/unread_chat_badge.dart';

import 'package:Highlanders/app/shell.dart';
import 'package:Highlanders/core/theme/theme.dart';

class AppBottomNavigation extends StatefulWidget {
  const AppBottomNavigation({
    super.key,
    this.selectedIndex = -1,
    this.onSelect,
  });
  final int selectedIndex;
  final ValueChanged<int>? onSelect;

  @override
  State<AppBottomNavigation> createState() => _AppBottomNavigationState();
}

class _AppBottomNavigationState extends State<AppBottomNavigation> {
  ScrollNotificationObserverState? _observer;
  bool _visible = true;
  int get selectedIndex => widget.selectedIndex;
  ValueChanged<int>? get onSelect => widget.onSelect;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = ScrollNotificationObserver.maybeOf(context);
    if (identical(observer, _observer)) return;
    _observer?.removeListener(_onScroll);
    _observer = observer;
    _observer?.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(AppBottomNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) _visible = true;
  }

  void _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return;
    }
    bool? visible;
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      visible = notification.direction == ScrollDirection.forward;
    } else if (notification is ScrollUpdateNotification &&
        notification.metrics.pixels <= notification.metrics.minScrollExtent) {
      visible = true;
    }
    if (visible != null && visible != _visible && mounted) {
      setState(() => _visible = visible!);
    }
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onFeed = selectedIndex == 2;
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    // Leave only the home indicator clearance on iOS, without floating the
    // entire capsule above its full safe area.
    final bottomGap = isAndroid
        ? bottomInset + 8
        : (MediaQuery.paddingOf(context).bottom - 20).clamp(
            0.0,
            double.infinity,
          );
    final textScaler = MediaQuery.textScalerOf(context);
    final barHeight = (35 + textScaler.scale(10) * 1.1).clamp(
      54.0,
      double.infinity,
    );
    final feedSize = (38 + textScaler.scale(11) * 1.1).clamp(
      58.0,
      double.infinity,
    );
    void onSelected(int index) {
      if (onSelect != null) {
        onSelect!(index);
      } else {
        AppShell.openTab(context, index);
      }
    }

    final navigation = IgnorePointer(
      ignoring: !_visible,
      child: ExcludeSemantics(
        excluding: !_visible,
        child: AnimatedSlide(
          key: const ValueKey('bottom-bar-slide'),
          offset: _visible ? Offset.zero : const Offset(0, 1.3),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: AnimatedOpacity(
            opacity: _visible ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 10, 18, bottomGap),
              child: Container(
                key: const ValueKey('floating-bottom-bar'),
                height: barHeight,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(44),
                  border: Border.all(color: const Color(0xFFE9E9E9)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x15000000),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _destination(context, 0, 'Friends', _NavArtwork.friends),
                    _destination(context, 1, 'Huddles', _NavArtwork.huddles),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: onFeed ? 'Create a post' : 'Open Feed',
                        child: GestureDetector(
                          key: const ValueKey('feed-post-action'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelected(2),
                          child: OverflowBox(
                            minHeight: feedSize,
                            maxHeight: feedSize,
                            child: Transform.translate(
                              offset: const Offset(0, -4),
                              child: Container(
                                width: feedSize,
                                height: feedSize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [brandAccent, brandAccentDark],
                                  ),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x25900F32),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const CustomPaint(
                                      size: Size.square(26),
                                      painter: _DestinationArtwork(
                                        _NavArtwork.feed,
                                        Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      onFeed ? 'Post' : 'Feed',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: clubFontFamily,
                                        fontSize: 11,
                                        height: 1.1,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _destination(context, 3, 'Explore', _NavArtwork.explore),
                    _destination(context, 4, 'Profile', _NavArtwork.profile),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!isAndroid) return navigation;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.black,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Stack(
        children: [
          navigation,
          // Paint behind Android's controls in edge-to-edge mode as well.
          // Keep this outside the scroll animation so it stays black.
          if (bottomInset > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: bottomInset,
              child: const IgnorePointer(
                child: ColoredBox(
                  key: ValueKey('android-navigation-background'),
                  color: Colors.black,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    int index,
    String label,
    _NavArtwork artwork,
  ) {
    final color = selectedIndex == index ? const Color(0xFF747474) : authRed;
    final icon = artwork == _NavArtwork.explore
        ? CustomPaint(
            key: const ValueKey('nav-explore-artwork'),
            size: const Size.square(24),
            painter: _ExploreCompass(color),
          )
        : CustomPaint(
            size: const Size.square(24),
            painter: _DestinationArtwork(artwork, color),
          );
    return Expanded(
      child: Semantics(
        button: true,
        selected: selectedIndex == index,
        child: GestureDetector(
          key: ValueKey(
            index == 1 ? 'nav-huddles' : 'nav-${label.toLowerCase()}',
          ),
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect != null
              ? onSelect!(index)
              : AppShell.openTab(context, index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (index == 1)
                  ValueListenableBuilder<int>(
                    valueListenable: ChatUpdates.instance.unreadCount,
                  builder: (_, count, _) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        icon,
                        if (count > 0)
                          Positioned(
                            right: -17,
                            top: -10,
                            child: UnreadChatBadge(count: count),
                          ),
                      ],
                    ),
                  )
                else
                  icon,
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selectedIndex == index
                        ? const Color(0xFF747474)
                        : authRed,
                    fontFamily: clubFontFamily,
                    fontSize: 10,
                    height: 1.1,
                    fontWeight: selectedIndex == index
                        ? FontWeight.w500
                        : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _NavArtwork { friends, huddles, feed, explore, profile }

class _DestinationArtwork extends CustomPainter {
  const _DestinationArtwork(this.destination, this.color);

  final _NavArtwork destination;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (destination) {
      case _NavArtwork.friends:
        canvas.drawCircle(const Offset(8.5, 7.5), 3.4, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(2, 20)
            ..cubicTo(2, 12.1, 15, 12.1, 15, 20)
            ..moveTo(15, 4.5)
            ..cubicTo(20, 4, 20.4, 10.1, 16.1, 10.8)
            ..moveTo(17, 13.9)
            ..quadraticBezierTo(22, 15.1, 22, 20),
          stroke,
        );
      case _NavArtwork.huddles:
        canvas.drawPath(
          Path()
            ..addRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTRB(6.5, 3.3, 17.5, 9.5),
                const Radius.circular(2.8),
              ),
            )
            ..moveTo(10, 9.5)
            ..lineTo(10, 11)
            ..lineTo(12, 9.5)
            ..moveTo(2.5, 20.4)
            ..cubicTo(2.5, 16.3, 10.5, 16.3, 10.5, 20.4)
            ..moveTo(13.5, 20.4)
            ..cubicTo(13.5, 16.3, 21.5, 16.3, 21.5, 20.4),
          stroke,
        );
        canvas.drawCircle(const Offset(6.5, 14.3), 1.9, stroke);
        canvas.drawCircle(const Offset(17.5, 14.3), 1.9, stroke);
      case _NavArtwork.feed:
        stroke.strokeWidth = 1.45;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(4.5, 2.3, 19.5, 21.7),
            const Radius.circular(2),
          ),
          stroke,
        );
        canvas.drawLine(const Offset(8, 8), const Offset(16, 8), stroke);
        canvas.drawLine(const Offset(8, 12), const Offset(16, 12), stroke);
        canvas.drawLine(const Offset(8, 16), const Offset(13.5, 16), stroke);
      case _NavArtwork.profile:
        canvas.drawCircle(const Offset(12, 7.2), 3.7, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(4.8, 20.5)
            ..cubicTo(4.8, 11.6, 19.2, 11.6, 19.2, 20.5),
          stroke,
        );
      case _NavArtwork.explore:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DestinationArtwork oldDelegate) =>
      oldDelegate.destination != destination || oldDelegate.color != color;
}

// Vector paths from assets/icons/nav-explore.svg, drawn at its original 25×25
// viewBox so the supplied thin strokes stay sharp at any device pixel ratio.
class _ExploreCompass extends CustomPainter {
  const _ExploreCompass(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 23, size.height / 23);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 24.5581, 24.5581));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .845089
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(21.1877, 12.5799)
        ..cubicTo(21.1877, 17.8987, 16.8759, 22.2105, 11.557, 22.2105)
        ..cubicTo(6.23818, 22.2105, 1.92639, 17.8987, 1.92639, 12.5799)
        ..cubicTo(1.92639, 7.261, 6.23818, 2.94922, 11.557, 2.94922)
        ..cubicTo(16.8759, 2.94922, 21.1877, 7.261, 21.1877, 12.5799)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(15.6402, 8.49609)
        ..lineTo(13.9029, 13.7072)
        ..cubicTo(13.8083, 13.9909, 13.649, 14.2487, 13.4375, 14.4602)
        ..cubicTo(13.2261, 14.6716, 12.9683, 14.831, 12.6846, 14.9255)
        ..lineTo(7.47345, 16.6629)
        ..lineTo(9.21082, 11.4517)
        ..cubicTo(9.30537, 11.168, 9.46469, 10.9102, 9.67615, 10.6988)
        ..cubicTo(9.8876, 10.4873, 10.1454, 10.328, 10.4291, 10.2335)
        ..close(),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ExploreCompass oldDelegate) => oldDelegate.color != color;
}
