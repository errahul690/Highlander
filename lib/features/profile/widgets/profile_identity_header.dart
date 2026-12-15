import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/app_motion.dart';
import 'package:Highlanders/core/theme/theme.dart' show clubFontFamily;
import 'package:Highlanders/features/profile/widgets/profile_cover.dart';

/// Shared cover and identity layout for personal and public profiles.
class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({
    super.key,
    required this.name,
    required this.subtitle,
    required this.subtitleIcon,
    required this.hasLocation,
    required this.cover,
    required this.coverKey,
    required this.scroll,
    required this.inset,
    required this.avatarBuilder,
    required this.actions,
    this.coverAction,
    this.onSubtitleTap,
    this.nameTrailing,
  });

  final String name, subtitle, cover;
  final IconData subtitleIcon;
  final bool hasLocation;

  /// Makes the subtitle a call to action, e.g. "Add location" on your own profile.
  final VoidCallback? onSubtitleTap;
  final Widget? nameTrailing;
  final Key coverKey;
  final ScrollController scroll;
  final double inset;
  final Widget Function(double radius) avatarBuilder;
  final Widget actions;
  final Widget? coverAction;

  static const _red = Color(0xFFA50034);
  static const _surface = Color(0xFFFAF9F8);
  static const _ink = Color(0xFF201D22);
  static const _muted = Color(0xFF757078);
  static const _line = Color(0xFFEAE5E7);
  static const _avatarRadius = 39.0;
  static const _avatarRing = 1.5;
  static const _avatarOuterEdge = 2.5;
  static Color surface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF111115)
      : _surface;
  static Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFF5F2F4)
      : _ink;
  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFB6ADB4)
      : _muted;
  static Color line(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF373239)
      : _line;

  static double coverHeight(double width) =>
      (width * .40).clamp(148.0, 208.0).toDouble();

  Widget _parallaxCover(double height, Widget child) => SizedBox(
    height: height,
    child: ClipRect(
      child: AnimatedBuilder(
        animation: scroll,
        child: child,
        builder: (context, child) {
          final parallax = MediaQuery.disableAnimationsOf(context)
              ? 0.0
              : ((scroll.hasClients ? scroll.offset : 0) * .06)
                    .clamp(0.0, 8.0)
                    .toDouble();
          return Transform.translate(
            offset: Offset(0, parallax),
            transformHitTests: false,
            child: Transform.scale(
              scale: 1 + parallax / height * 2,
              child: child,
            ),
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final height =
        coverHeight(MediaQuery.sizeOf(context).width) +
        MediaQuery.paddingOf(context).top;
    const avatarSize = (_avatarRadius + _avatarRing + _avatarOuterEdge) * 2;
    final panelTop = height - 18;
    const avatarOverlap = 20.0;
    const avatarBottomGap = 4.0;
    final avatarTop = panelTop - avatarOverlap;
    const panelMinHeight = avatarSize - avatarOverlap + avatarBottomGap;
    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: double.infinity,
            height: height,
            child: _coverImage(context, height),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: panelTop),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: surface(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: panelMinHeight),
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: inset + avatarSize + 12,
                      end: inset,
                      top: 5,
                      // Center the text on the avatar, which starts above the panel.
                      bottom: avatarOverlap + avatarBottomGap + 3,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        entrance(context, _profileName(context), start: .1),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          entrance(
                            context,
                            _profileSubtitle(
                              context,
                              subtitle,
                              icon: subtitleIcon,
                              isLocation: hasLocation,
                            ),
                            start: .2,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          PositionedDirectional(
            start: inset,
            top: avatarTop,
            child: entrance(context, _avatarFrame(context), spring: true),
          ),
          PositionedDirectional(
            start: inset + avatarSize + 8,
            end: inset,
            top: 0,
            height: panelTop - 2,
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: actions,
            ),
          ),
        ],
      ),
    );
  }

  static Widget entrance(
    BuildContext context,
    Widget child, {
    double start = 0,
    bool spring = false,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Interval(start, 1),
      child: child,
      builder: (context, value, child) {
        final progress = Curves.easeOutCubic.transform(value);
        return Opacity(
          opacity: progress,
          child: spring
              ? Transform.scale(
                  scale: .89 + .11 * Curves.easeOutBack.transform(value),
                  child: child,
                )
              : Transform.translate(
                  offset: Offset(0, 6 * (1 - progress)),
                  child: child,
                ),
        );
      },
    );
  }

  Widget _coverImage(BuildContext context, double heightForCover) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _parallaxCover(
          heightForCover,
          ProfileCover(
            key: coverKey,
            source: cover,
            allowViewing: true,
            alignment: Alignment.centerRight,
          ),
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x620F0A0D),
                  Colors.transparent,
                  Color(0x56220E19),
                ],
                stops: [0, .44, 1],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          end: 10,
          top: MediaQuery.paddingOf(context).top + 4,
          child:
              coverAction ??
              IconButton(
                tooltip: 'View cover photo',
                onPressed: () =>
                    ProfileCover.openViewer(context, source: cover),
                icon: const Icon(Icons.open_in_full_rounded, size: 16),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0x650F0A0D),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.square(34),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
              ),
        ),
      ],
    );
  }

  Widget _avatarFrame(BuildContext context) => Container(
    key: const ValueKey('profile-avatar-frame'),
    padding: const EdgeInsets.all(_avatarOuterEdge),
    decoration: BoxDecoration(
      color: surface(context),
      shape: BoxShape.circle,
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A270F1B),
          blurRadius: 9,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Container(
      padding: const EdgeInsets.all(_avatarRing),
      decoration: const BoxDecoration(color: _red, shape: BoxShape.circle),
      child: avatarBuilder(_avatarRadius),
    ),
  );

  Widget _profileName(BuildContext context) {
    return Semantics(
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink(context),
                fontFamily: clubFontFamily,
                fontSize: 22,
                height: 1.15,
                fontWeight: FontWeight.w600,
                letterSpacing: -.25,
              ),
            ),
          ),
          if (nameTrailing != null) ...[
            const SizedBox(width: 8),
            nameTrailing!,
          ],
        ],
      ),
    );
  }

  Widget _profileSubtitle(
    BuildContext context,
    String text, {
    required IconData icon,
    required bool isLocation,
  }) {
    final action = onSubtitleTap;
    if (action != null) {
      final actionColor = Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFF5A4BC)
          : _red;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Semantics(
              button: true,
              child: GestureDetector(
                key: const ValueKey('profile-add-location'),
                onTap: action,
                // Same metrics as the city row, so nothing shifts when a city is added.
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Transform.translate(
                      offset: const Offset(0, -1),
                      child: Icon(icon, size: 14, color: actionColor),
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: actionColor,
                          fontFamily: clubFontFamily,
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    final secondary = muted(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (isLocation)
          Transform.translate(
            offset: const Offset(0, -1),
            child: Icon(icon, size: 14, color: _red),
          )
        else if (icon == Icons.calendar_today_outlined)
          Transform.translate(
            offset: const Offset(0, -1.5),
            child: Icon(icon, size: 15, color: secondary),
          )
        else
          Icon(icon, size: 15, color: secondary),
        SizedBox(width: isLocation ? 2 : 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: secondary,
              fontFamily: clubFontFamily,
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class ProfileStatsBar extends StatelessWidget {
  const ProfileStatsBar({
    super.key,
    required this.counts,
    required this.selected,
    required this.onSelect,
    required this.inset,
    this.keyPrefix = 'profile',
  });

  final Map<String, String> counts;
  final String selected;
  final ValueChanged<String> onSelect;
  final double inset;
  final String keyPrefix;

  static const _sections = [
    ('posts', 'Posts'),
    ('followers', 'Followers'),
    ('following', 'Following'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final activeInk = dark
        ? const Color(0xFFF5CBDB)
        : ProfileIdentityHeader._red;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : appMotionDuration;
    final selectedIndex = _sections.indexWhere((entry) => entry.$1 == selected);

    return Material(
      color: ProfileIdentityHeader.surface(context),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1C1B20)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ProfileIdentityHeader.line(context)),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 2,
                child: IgnorePointer(
                  child: AnimatedAlign(
                    alignment: AlignmentDirectional(selectedIndex - 1.0, 0),
                    duration: duration,
                    curve: appMotionCurve,
                    child: FractionallySizedBox(
                      widthFactor: 1 / _sections.length,
                      heightFactor: 1,
                      child: Center(
                        child: Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 28),
                          decoration: BoxDecoration(
                            color: activeInk,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (section, label) in _sections) ...[
                    if (section != 'posts')
                      Container(
                        width: 1,
                        height: 24,
                        color: ProfileIdentityHeader.line(context),
                      ),
                    Expanded(
                      child: Semantics(
                        selected: selected == section,
                        button: true,
                        child: InkWell(
                          key: ValueKey('$keyPrefix-$section'),
                          onTap: () => onSelect(section),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(3, 8, 3, 9),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedDefaultTextStyle(
                                  duration: duration,
                                  curve: appMotionCurve,
                                  style: TextStyle(
                                    color: selected == section
                                        ? activeInk
                                        : ProfileIdentityHeader.muted(context),
                                    fontFamily: clubFontFamily,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: .08,
                                  ),
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                AnimatedDefaultTextStyle(
                                  duration: duration,
                                  curve: appMotionCurve,
                                  style: TextStyle(
                                    color: selected == section
                                        ? activeInk
                                        : ProfileIdentityHeader.ink(context),
                                    fontFamily: clubFontFamily,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                    height: 1.12,
                                    letterSpacing: -.2,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: duration,
                                    switchInCurve: appMotionCurve,
                                    transitionBuilder: (child, animation) =>
                                        FadeTransition(
                                          opacity: animation,
                                          child: SlideTransition(
                                            position: Tween<Offset>(
                                              begin: const Offset(0, .25),
                                              end: Offset.zero,
                                            ).animate(animation),
                                            child: child,
                                          ),
                                        ),
                                    child: Text(
                                      '${counts[section] ?? 0}',
                                      key: ValueKey(counts[section] ?? 0),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
