import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:Highlanders/features/chat/data/chat_updates.dart';
import 'package:Highlanders/app/shell.dart';
import 'package:Highlanders/features/notifications/screens/alerts_screen.dart';
import 'package:Highlanders/features/search/screens/search_screen.dart';
import 'package:Highlanders/features/support/widgets/customer_support_button.dart';
import 'package:Highlanders/shared/widgets/header_action_icon.dart';

/// Shared club branding, navigation, search, support and notifications.
class ClubHeader extends StatelessWidget implements PreferredSizeWidget {
  const ClubHeader({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.showBack = true,
    this.onBack,
    this.backKey,
    this.embedded = false,
    this.showNotifications = true,
    this.showSearch = true,
    this.showLogo = false,
    this.showSupport = true,
    this.uppercaseTitle = false,
    this.titleFontSize,
    this.toolbarHeight = 72,
    this.toolbarContentOffset,
    this.background,
    this.backButtonWidth = 44,
    this.trailingPadding = 16,
    this.actions = const [],
    this.trailing = const [],
  });

  final String title;
  final Widget? titleWidget;
  final String? subtitle;
  final bool showBack, embedded, showNotifications, showSearch, showLogo;
  final bool showSupport, uppercaseTitle;
  final double? titleFontSize;
  final double toolbarHeight;
  final Offset? toolbarContentOffset;
  final Widget? background;
  final double backButtonWidth;
  final double trailingPadding;
  final VoidCallback? onBack;
  final Key? backKey;
  final List<Widget> actions;
  final List<Widget> trailing;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + 8 + (actions.isEmpty ? 0 : 44));

  @override
  Widget build(BuildContext context) {
    const actionWidth = 30.0;
    final toolbarOffset =
        toolbarContentOffset ??
        Offset(0, Theme.of(context).platform == TargetPlatform.iOS ? -10 : 0);
    Widget alignToolbar(Widget child) =>
        Transform.translate(offset: toolbarOffset, child: child);
    final bar = AppBar(
      toolbarHeight: toolbarHeight,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: showBack ? 4 : 18,
      leadingWidth: backButtonWidth,
      leading: showBack
          ? alignToolbar(
              IconButton(
                key: backKey,
                tooltip: 'Back',
                padding: EdgeInsets.zero,
                onPressed:
                    onBack ??
                    () async {
                      final handled = await Navigator.of(context).maybePop();
                      if (!handled && context.mounted) {
                        AppShell.openTab(context, 2);
                      }
                    },
                icon: const Icon(Icons.arrow_back, size: 22),
              ),
            )
          : null,
      flexibleSpace:
          background ??
          Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/header-edge.png',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
              Positioned.fill(
                bottom: 4,
                child: Image.asset(
                  'assets/images/header-background.png',
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
              const CustomPaint(painter: _HeaderStripes()),
            ],
          ),
      title: alignToolbar(
        titleWidget ??
            Row(
              children: [
                if (showLogo) ...[
                  Image.asset(
                    'assets/images/header-logo.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.contain,
                    semanticLabel: 'NEUFC logo',
                  ),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 26, color: Colors.white54),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          uppercaseTitle
                              ? title.toUpperCase()
                              : _titleCase(title),
                          maxLines: 1,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: titleFontSize ?? (showLogo ? 18 : 22),
                            fontWeight: FontWeight.w700,
                            letterSpacing: showLogo ? .2 : .4,
                          ),
                        ),
                      ),
                      if (subtitle?.isNotEmpty == true) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            letterSpacing: .15,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
      ),
      actions: [
        for (final action in <Widget>[
          ...trailing,
          if (showSearch)
            IconButton(
              key: const ValueKey('header-search'),
              tooltip: 'Search',
              constraints: BoxConstraints.tightFor(
                width: actionWidth,
                height: 40,
              ),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: Size(actionWidth, 40),
                padding: EdgeInsets.zero,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
              icon: const ClubHeaderIcon(icon: Icons.search_rounded, size: 26),
            ),
          if (showSupport) const CustomerSupportButton(),
          if (showNotifications)
            IconButton(
              tooltip: 'Notifications',
              constraints: BoxConstraints.tightFor(
                width: actionWidth,
                height: 40,
              ),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: Size(actionWidth, 40),
                padding: EdgeInsets.zero,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => AlertsScreen.open(context),
              icon: ValueListenableBuilder<int>(
                valueListenable: ChatUpdates.instance.unreadNotifications,
                builder: (_, count, _) => ClubHeaderIcon(
                  key: const ValueKey('header-notifications'),
                  icon: count > 0
                      ? Icons.notifications_rounded
                      : Icons.notifications_outlined,
                  unreadCount: count,
                ),
              ),
            ),
          SizedBox(width: trailingPadding),
        ])
          alignToolbar(action),
      ],
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(8 + (actions.isEmpty ? 0 : 44)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (actions.isNotEmpty)
              SizedBox(
                height: 44,
                child: IconTheme(
                  data: const IconThemeData(color: Colors.white, size: 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [...actions, const SizedBox(width: 16)],
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    return embedded
        ? SizedBox(
            height: MediaQuery.paddingOf(context).top + preferredSize.height,
            child: bar,
          )
        : bar;
  }
}

String _titleCase(String title) =>
    title.replaceAllMapped(RegExp(r"[A-Za-z][A-Za-z']*"), (match) {
      final word = match.group(0)!;
      final rest = word == word.toUpperCase() ? word.toLowerCase() : word;
      return rest[0].toUpperCase() + rest.substring(1);
    });

class _HeaderStripes extends CustomPainter {
  const _HeaderStripes();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height - 40));
    for (final start in [.38, .72]) {
      canvas.drawPath(
        Path()
          ..moveTo(size.width * start, size.height - 40)
          ..lineTo(size.width * (start + .23), 0)
          ..lineTo(size.width * (start + .39), 0)
          ..lineTo(size.width * (start + .16), size.height - 40)
          ..close(),
        Paint()..color = const Color(0x188F193F),
      );
    }
  }

  @override
  bool shouldRepaint(_HeaderStripes oldDelegate) => false;
}
