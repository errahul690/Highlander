import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/theme.dart';

const _cardMargin = 16.0;
const _cardMaxWidth = 440.0;
const _cardRadius = Radius.circular(18);
const _pointerHeight = 7.0;
const _pointerHalfWidth = 6.0;
const _targetGap = 5.0;
const _targetTransition = Duration(milliseconds: 320);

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
  final rect = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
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
  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay?.context.findRenderObject();
  final screen = overlay is RenderBox && overlay.hasSize
      ? overlay.size
      : MediaQuery.sizeOf(context);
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
    final finished = await navigator.push<bool>(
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
  Rect? _hole(Size size) {
    final rect = widget.steps[_index].$2?.inflate(2);
    if (rect == null) return null;
    return rect.intersect((Offset.zero & size).deflate(4));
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

  Widget _card({BorderRadius corners = const BorderRadius.all(_cardRadius)}) =>
      _TourCard(
        key: ValueKey('tour-card-$_index'),
        step: _step,
        index: _index,
        count: widget.steps.length,
        corners: corners,
        onNext: _next,
        onBack: _index > 0 ? _back : null,
        onSkip: _skip,
      );

  Widget _anchoredCard(Rect hole, Size size) {
    final padding = MediaQuery.paddingOf(context);
    final leftEdge = padding.left + _cardMargin;
    final availableWidth = size.width - padding.horizontal - 2 * _cardMargin;
    final width = math.min(_cardMaxWidth, availableWidth);
    final preferredLeft =
        leftEdge +
        (hole.center.dx - width / 2 - leftEdge).clamp(
          0.0,
          availableWidth - width,
        );
    // Move the card slightly toward edge targets so the pointer can stay upright.
    final inset = math.min(width / 2, _pointerHalfWidth + 8);
    final targetX = hole.center.dx - preferredLeft;
    final shift = targetX - targetX.clamp(inset, width - inset);
    final left = (preferredLeft + shift)
        .clamp(
          padding.left + _cardMargin / 2,
          size.width - padding.right - _cardMargin / 2 - width,
        )
        .toDouble();
    final halfPointer = math.min(_pointerHalfWidth, width / 2);
    final spaceAbove = hole.top - _targetGap - padding.top - _cardMargin;
    final spaceBelow =
        size.height - hole.bottom - _targetGap - padding.bottom - _cardMargin;
    final below = spaceBelow >= 300 || spaceBelow >= spaceAbove;

    return AnimatedPositioned(
      duration: _targetTransition,
      curve: Curves.easeOutCubic,
      left: left,
      width: width,
      top: below ? hole.bottom + _targetGap : null,
      bottom: below ? null : size.height - hole.top + _targetGap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: math.max(0, below ? spaceBelow : spaceAbove),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            end: (hole.center.dx - left)
                .clamp(halfPointer, width - halfPointer)
                .toDouble(),
          ),
          duration: _targetTransition,
          curve: Curves.easeOutCubic,
          builder: (context, position, _) {
            final pointerX = position
                .clamp(halfPointer, width - halfPointer)
                .toDouble();
            final start = Radius.circular(
              math.min(_cardRadius.x, pointerX - halfPointer),
            );
            final end = Radius.circular(
              math.min(_cardRadius.x, width - pointerX - halfPointer),
            );
            return Stack(
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    top: below ? _pointerHeight : 0,
                    bottom: below ? 0 : _pointerHeight,
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: below
                          ? Alignment.topCenter
                          : Alignment.bottomCenter,
                      children: [...previous, ?current],
                    ),
                    child: SingleChildScrollView(
                      key: ValueKey('tour-scroll-$_index'),
                      primary: false,
                      child: _card(
                        corners: BorderRadius.only(
                          topLeft: below ? start : _cardRadius,
                          topRight: below ? end : _cardRadius,
                          bottomLeft: below ? _cardRadius : start,
                          bottomRight: below ? _cardRadius : end,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: pointerX - halfPointer,
                  width: halfPointer * 2,
                  top: below ? 0 : null,
                  bottom: below ? null : 0,
                  height: _pointerHeight + 1,
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: const ValueKey('tour-pointer'),
                      painter: _TourPointerPainter(pointsUp: below),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _skip();
    },
    child: Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final hole = _hole(size);
          return Stack(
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
                  duration: _targetTransition,
                  curve: Curves.easeOutCubic,
                  builder: (_, rect, _) =>
                      CustomPaint(painter: _ScrimPainter(hole: rect)),
                ),
              ),
              if (hole != null)
                _anchoredCard(hole, size)
              else
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(_cardMargin),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _card(),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _TourPointerPainter extends CustomPainter {
  const _TourPointerPainter({required this.pointsUp});

  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width / 2;
    final curveWidth = math.min(1.3, center);
    final tipY = pointsUp ? 0.0 : size.height;
    final baseY = pointsUp ? size.height : 0.0;
    final shoulderY = tipY + (pointsUp ? 1.5 : -1.5);
    final path = Path()
      ..moveTo(0, baseY)
      ..lineTo(center - curveWidth, shoulderY)
      ..quadraticBezierTo(center, tipY, center + curveWidth, shoulderY)
      ..lineTo(size.width, baseY)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TourPointerPainter old) => pointsUp != old.pointsUp;
}

/// Dark wash with a thin outline around the highlighted target.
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
    final window = RRect.fromRectAndRadius(hole!, const Radius.circular(12));
    canvas.drawPath(
      Path.combine(PathOperation.difference, screen, Path()..addRRect(window)),
      wash,
    );
    canvas.drawRRect(
      window,
      Paint()
        ..color = Colors.white.withValues(alpha: .9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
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
    required this.corners,
    required this.onNext,
    required this.onSkip,
    this.onBack,
  });

  final TourStep step;
  final int index, count;
  final BorderRadius corners;
  final VoidCallback onNext, onSkip;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final last = index == count - 1;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _cardMaxWidth),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: corners,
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
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [authRed, Color(0xFF5E0B22)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(step.icon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Skip tour'),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onBack != null) ...[
                  TextButton(
                    key: const ValueKey('tour-back'),
                    onPressed: onBack,
                    style: TextButton.styleFrom(foregroundColor: authRed),
                    child: const Text('Back'),
                  ),
                  const SizedBox(width: 4),
                ],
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
