import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';

/// One stop of a [showSpotlightTour]. With a target the screen dims around
/// that widget and the card sits next to it; without one the card is centred.
///
/// The target is either a [target] GlobalKey or a plain [targetKey] that is
/// already on a widget (e.g. `ValueKey('nav-profile')`). A step whose target
/// is not on screen when the tour starts is left out.
class TourStep {
  const TourStep({
    required this.icon,
    required this.title,
    required this.body,
    this.target,
    this.targetKey,
    this.features = const [],
  });

  final GlobalKey? target;
  final Key? targetKey;
  final IconData icon;
  final String title, body;

  /// Optional icon + text rows, for a step that lists several features.
  final List<(IconData, String)> features;

  bool get hasTarget => target != null || targetKey != null;
}

RenderBox? _visibleBox(Element element) {
  final box = element.findRenderObject();
  return box is RenderBox && box.attached && box.hasSize ? box : null;
}

/// Finds the first element with [key] that is not inside a hidden subtree
/// (an offstage tab or route, or an invisible widget).
Element? _findShown(Key key) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    final widget = element.widget;
    if ((widget is Offstage && widget.offstage) ||
        (widget is Visibility && !widget.visible)) {
      return;
    }
    if (widget.key == key && _visibleBox(element) != null) {
      found = element;
      return;
    }
    element.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return found;
}

/// Where [step]'s target is on screen, or null when it has none or it isn't
/// (fully enough) visible.
Rect? tourTargetRect(TourStep step, Size screen) {
  final element =
      step.target?.currentContext as Element? ??
      (step.targetKey == null ? null : _findShown(step.targetKey!));
  final box = element == null ? null : _visibleBox(element);
  if (box == null) return null;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  final shown = rect.intersect(Offset.zero & screen);
  // Mostly off screen (e.g. below the fold) counts as not there.
  if (shown.isEmpty ||
      shown.width * shown.height < rect.width * rect.height * .6) {
    return null;
  }
  return rect;
}

/// True while a tour is on screen, so two tours never overlap.
bool get spotlightTourOpen => _open;
bool _open = false;

/// Walks through [steps]. Resolves to true when the last step is finished
/// and false when the tour is skipped (Skip, or the back button).
Future<bool> showSpotlightTour(
  BuildContext context,
  List<TourStep> steps,
) async {
  // Targets are found now, before the tour is built: the tree can't be
  // searched during a build, and the screen behind doesn't move meanwhile.
  final screen = MediaQuery.sizeOf(context);
  final shown = <(TourStep, Rect?)>[
    for (final step in steps)
      if (step.hasTarget)
        if (tourTargetRect(step, screen) case final rect?)
          (step, rect)
        else
          ...[]
      else
        (step, null),
  ];
  if (shown.isEmpty || _open) return false;
  _open = true;
  try {
    final finished = await Navigator.of(context, rootNavigator: true)
        .push<bool>(
          PageRouteBuilder<bool>(
            opaque: false,
            barrierDismissible: false,
            transitionDuration: const Duration(milliseconds: 260),
            reverseTransitionDuration: const Duration(milliseconds: 200),
            pageBuilder: (_, _, _) => _SpotlightTour(steps: shown),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        );
    return finished == true;
  } finally {
    _open = false;
  }
}

class _SpotlightTour extends StatefulWidget {
  const _SpotlightTour({required this.steps});

  /// Each step with where its target was on screen (null: centred card).
  final List<(TourStep, Rect?)> steps;

  @override
  State<_SpotlightTour> createState() => _SpotlightTourState();
}

class _SpotlightTourState extends State<_SpotlightTour> {
  int _index = 0;

  TourStep get _step => widget.steps[_index].$1;
  bool get _last => _index == widget.steps.length - 1;

  /// The target's area on screen, a little larger than the widget itself.
  Rect? _hole() {
    final size = MediaQuery.sizeOf(context);
    final rect = widget.steps[_index].$2?.inflate(6);
    if (rect == null) return null;
    // Keep the window and its glow on screen for widgets at the edge.
    return rect.intersect((Offset.zero & size).deflate(8));
  }

  void _next() {
    if (_last) {
      Navigator.pop(context, true);
    } else {
      setState(() => _index++);
    }
  }

  void _back() => setState(() => _index = math.max(0, _index - 1));
  void _skip() => Navigator.pop(context, false);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final hole = _hole();
    // Below the target when there is room, otherwise above it.
    final below =
        hole != null && size.height - hole.bottom - padding.bottom > 300;
    final card = _TourCard(
      key: ValueKey('tour-card-$_index'),
      step: _step,
      index: _index,
      count: widget.steps.length,
      onNext: _next,
      onBack: _index > 0 ? _back : null,
      onSkip: _skip,
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _skip();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<Rect?>(
                // A centred step shrinks the window to nothing mid-screen.
                tween: RectTween(
                  end:
                      hole ??
                      Rect.fromCenter(
                        center: size.center(Offset.zero),
                        width: 0,
                        height: 0,
                      ),
                ),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                builder: (_, rect, _) =>
                    CustomPaint(painter: _ScrimPainter(hole: rect)),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              left: 16,
              right: 16,
              top: hole == null
                  ? null
                  : below
                  ? hole.bottom + 14
                  : null,
              bottom: hole == null
                  ? null
                  : below
                  ? null
                  : size.height - hole.top + 14,
              child: hole == null
                  ? const SizedBox.shrink()
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: card,
                    ),
            ),
            if (hole == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: card,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dark wash over the screen with a rounded window cut around the target
/// and a soft white ring around that window.
class _ScrimPainter extends CustomPainter {
  const _ScrimPainter({this.hole});

  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Path()..addRect(Offset.zero & size);
    final wash = Paint()..color = const Color(0xD9170A10);
    if (hole == null || hole!.width < 2 || hole!.height < 2) {
      canvas.drawPath(screen, wash);
      return;
    }
    final window = RRect.fromRectAndRadius(hole!, const Radius.circular(18));
    canvas.drawPath(
      Path.combine(PathOperation.difference, screen, Path()..addRRect(window)),
      wash,
    );
    canvas.drawRRect(
      window,
      Paint()
        ..color = Colors.white.withValues(alpha: .9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawRRect(
      window.inflate(5),
      Paint()
        ..color = Colors.white.withValues(alpha: .22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) => old.hole != hole;
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    super.key,
    required this.step,
    required this.index,
    required this.count,
    required this.onNext,
    required this.onSkip,
    this.onBack,
  });

  final TourStep step;
  final int index, count;
  final VoidCallback onNext, onSkip;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final last = index == count - 1;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [authRed, Color(0xFF5E0B22)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(step.icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'STEP ${index + 1} OF $count',
                        style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: .8,
                          fontWeight: FontWeight.w700,
                          color: authRed,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        step.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1F1A22),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const ValueKey('tour-skip'),
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF79737B),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Skip'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              step.body,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.45,
                color: Color(0xFF4A4550),
              ),
            ),
            if (step.features.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final (icon, text) in step.features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF7E8ED),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 16, color: authRed),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              color: Color(0xFF2F2A33),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                // The dots shrink rather than push the buttons off a small
                // screen when a tour has many steps.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          for (var i = 0; i < count; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.only(right: 5),
                              width: i == index ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? authRed
                                    : const Color(0xFFE3D6DC),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (onBack != null)
                  TextButton(
                    key: const ValueKey('tour-back'),
                    onPressed: onBack,
                    style: TextButton.styleFrom(foregroundColor: authRed),
                    child: const Text('Back'),
                  ),
                const SizedBox(width: 4),
                FilledButton(
                  key: const ValueKey('tour-next'),
                  onPressed: onNext,
                  style: FilledButton.styleFrom(
                    backgroundColor: authRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(last ? 'Let’s go' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
