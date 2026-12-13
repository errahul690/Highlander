import 'dart:async';

import 'package:flutter/material.dart';

import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/shared/widgets/spotlight_tour.dart';

/// First-visit feature tours ('huddles', 'feed', 'settings'). Each shows
/// once per account: finishing and skipping both mark it seen on the server
/// (`onboardingTours.<name>`), so it doesn't return on any device.
class FeatureTours {
  FeatureTours._();

  /// Tours checked (or shown) already in this app session, per account.
  static final _handled = <String>{};

  /// Seen but not saved yet, e.g. offline; saved on the next check.
  static final _unsaved = <String>{};

  /// One status read per session, shared by every tour.
  static Future<Map<String, dynamic>?>? _status;
  static String _statusAccount = '';

  static String get _account => Session.email.toLowerCase();

  static Future<Map<String, dynamic>?> _readStatus() async {
    try {
      final data = await CommunityApi.instance.request('/tours');
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (_) {
      _status = null; // Retry on the next check.
      return null;
    }
  }

  static Future<void> _save(String name, String account) async {
    final id = '$account/$name';
    try {
      await CommunityApi.instance.request('/tours/$name', method: 'PUT');
      _unsaved.remove(id);
    } catch (_) {
      _unsaved.add(id);
    }
  }

  /// Shows tour [name] if this account hasn't seen it. [waitFor] is awaited
  /// first (e.g. an intro animation), then [stillVisible] is asked again so
  /// a screen the user already left doesn't pop a tour.
  static Future<void> maybeShow(
    BuildContext context, {
    required String name,
    required List<TourStep> Function() steps,
    required bool Function() stillVisible,
    Future<void>? waitFor,
  }) async {
    final account = _account;
    if (Session.token.isEmpty || account.isEmpty) return;
    final id = '$account/$name';
    if (_unsaved.contains(id)) {
      await _save(name, account);
      return;
    }
    if (!_handled.add(id)) return;
    if (_statusAccount != account) {
      _statusAccount = account;
      _status = null;
    }
    final status = await (_status ??= _readStatus());
    // Only an explicit "not seen" shows it; older servers say nothing.
    if (status == null || status[name] != false) {
      if (status == null) _handled.remove(id);
      return;
    }
    if (waitFor != null) await waitFor;
    // Let the screen settle so the highlighted widgets are in place.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!context.mounted || !stillVisible() || spotlightTourOpen) {
      _handled.remove(id);
      return;
    }
    await showSpotlightTour(context, steps());
    status[name] = true;
    await _save(name, account);
  }

  @visibleForTesting
  static void reset() {
    _handled.clear();
    _unsaved.clear();
    _status = null;
    _statusAccount = '';
  }
}

/// Starts tour [name] once its screen is the visible route. For screens that
/// have no state of their own, such as Settings.
class FeatureTourLauncher extends StatefulWidget {
  const FeatureTourLauncher({
    super.key,
    required this.name,
    required this.steps,
    required this.child,
  });

  final String name;
  final List<TourStep> Function() steps;
  final Widget child;

  @override
  State<FeatureTourLauncher> createState() => _FeatureTourLauncherState();
}

class _FeatureTourLauncherState extends State<FeatureTourLauncher> {
  bool get _visible => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Wait out the page's own entrance animation first.
      final route = ModalRoute.of(context)?.animation;
      final entered = route == null || route.isCompleted
          ? null
          : _whenComplete(route);
      unawaited(
        FeatureTours.maybeShow(
          context,
          name: widget.name,
          steps: widget.steps,
          stillVisible: () => _visible,
          waitFor: entered,
        ),
      );
    });
  }

  Future<void> _whenComplete(Animation<double> animation) {
    final done = Completer<void>();
    void listener(AnimationStatus status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        animation.removeStatusListener(listener);
        if (!done.isCompleted) done.complete();
      }
    }

    animation.addStatusListener(listener);
    return done.future;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
