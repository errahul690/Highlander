import 'package:flutter/material.dart';

import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/gallery/data/gallery_repository.dart';
import 'package:Highlanders/features/gallery/screens/gallery_screen.dart';
import 'package:Highlanders/features/gallery/widgets/gallery_image.dart';

/// Feed section of the latest club videos.
///
/// Matches "Recent results": a plain heading on the feed background, then a
/// swipeable row of video cards with the next card peeking in.
class FeedFocusShowcase extends StatefulWidget {
  const FeedFocusShowcase({
    super.key,
    required this.items,
    required this.title,
    required this.subtitle,
  });

  final List<GalleryItem> items;
  final String title, subtitle;

  @override
  State<FeedFocusShowcase> createState() => _FeedFocusShowcaseState();
}

class _FeedFocusShowcaseState extends State<FeedFocusShowcase> {
  static const _ink = Color(0xFF191B24);
  static const _muted = Color(0xFF818181);
  static const _posterSurface = Color(0xFF28121D);
  static const _gap = 12.0;
  static const _radius = 18.0;

  final _pages = PageController(viewportFraction: .9);
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  String _videoTitle(GalleryItem item) =>
      item.title.trim().isEmpty ? 'Highlanders video' : item.title.trim();

  void _viewAll() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const GalleryScreen(initialTab: 'videos'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final single = widget.items.length == 1;
    return Padding(
      key: const ValueKey('feed-focus-section'),
      padding: const EdgeInsets.only(top: 10, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _heading(),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fraction = single ? 1.0 : _pages.viewportFraction;
                final cardWidth = constraints.maxWidth * fraction - _gap;
                if (cardWidth <= 0) return const SizedBox.shrink();
                return SizedBox(
                  height: (single ? constraints.maxWidth : cardWidth) * 9 / 16,
                  child: single
                      ? _poster(widget.items.first)
                      : PageView.builder(
                          controller: _pages,
                          padEnds: false,
                          allowImplicitScrolling: true,
                          onPageChanged: (index) =>
                              setState(() => _index = index),
                          itemCount: widget.items.length,
                          itemBuilder: (context, index) => Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: _gap,
                            ),
                            child: _poster(widget.items[index]),
                          ),
                        ),
                );
              },
            ),
          ),
          if (!single) ...[const SizedBox(height: 10), _dots()],
        ],
      ),
    );
  }

  Widget _heading() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: _ink,
                letterSpacing: -.6,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerRight,
            ),
            onPressed: _viewAll,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View all', style: TextStyle(color: brandAccent)),
                Icon(Icons.chevron_right, color: brandAccent, size: 20),
              ],
            ),
          ),
        ],
      ),
      if (widget.subtitle.trim().isNotEmpty)
        Text(
          widget.subtitle.trim(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _muted, fontSize: 14),
        ),
    ],
  );

  Widget _dots() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < widget.items.length; i++)
        AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2.5),
          width: i == _index ? 18 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: i == _index ? brandAccent : const Color(0x33900F32),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
    ],
  );

  Widget _poster(GalleryItem item) {
    final title = _videoTitle(item);
    final tagline = item.tagline.trim();
    void play() => showGalleryVideoPopup(context, item);
    return Semantics(
      button: true,
      label: 'Play $title',
      excludeSemantics: true,
      onTap: play,
      child: GestureDetector(
        onTap: play,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GalleryImage(
                url: item.thumbnail,
                decodeWidth: 1024,
                placeholder: _posterSurface,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00000000),
                      Color(0x14000000),
                      Color(0xD9140A10),
                    ],
                    stops: [0, .45, 1],
                  ),
                ),
              ),
              PositionedDirectional(start: 12, top: 12, child: _chip()),
              PositionedDirectional(
                start: 14,
                end: 14,
                bottom: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (tagline.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              tagline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xCCFFFFFF),
                                fontSize: 12,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const _PlayButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip() => Container(
    padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
    decoration: BoxDecoration(
      color: const Color(0x66000000),
      borderRadius: BorderRadius.circular(999),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.videocam_rounded, size: 13, color: Colors.white),
        SizedBox(width: 4),
        Text(
          'Video',
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: const Icon(Icons.play_arrow_rounded, size: 26, color: brandAccent),
  );
}
