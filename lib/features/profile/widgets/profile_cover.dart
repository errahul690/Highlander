import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/features/gallery/screens/photo_viewer_screen.dart';

/// Shared cover artwork for profile setup, your profile and other users.
class ProfileCover extends StatelessWidget {
  static const defaultAsset = 'assets/images/profile-cover.png';

  const ProfileCover({
    super.key,
    this.source = '',
    this.preview,
    this.fallbackAsset = defaultAsset,
    this.onEdit,
    this.busy = false,
    this.editLabel,
    this.allowViewing = false,
    this.alignment = Alignment.center,
  });

  final String source, fallbackAsset;
  final ImageProvider? preview;
  final VoidCallback? onEdit;
  final bool busy;
  final bool allowViewing;
  final Alignment alignment;
  final String? editLabel;

  static Future<void> openViewer(
    BuildContext context, {
    required String source,
    String fallbackAsset = defaultAsset,
    ImageProvider? preview,
  }) {
    final cover = source.trim();
    final cached = cover.isEmpty ? null : MediaCache.instance.bytesFor(cover);
    final image = preview ?? (cached == null ? null : MemoryImage(cached));
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 260),
        reverseTransitionDuration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: animation.drive(
              Tween(
                begin: .97,
                end: 1.0,
              ).chain(CurveTween(curve: Curves.easeOutCubic)),
            ),
            child: child,
          ),
        ),
        pageBuilder: (_, _, _) => PhotoViewerScreen(
          images: image == null && cover.isNotEmpty
              ? [ClubRepository.mediaUrl(cover)]
              : const [],
          imageProvider:
              image ?? (cover.isEmpty ? AssetImage(fallbackAsset) : null),
          authorName: 'Cover Photo',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover = source.trim();
    final fallback = Image.asset(
      fallbackAsset,
      fit: BoxFit.cover,
      alignment: alignment,
    );
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            key: const ValueKey('view-profile-cover'),
            behavior: HitTestBehavior.opaque,
            onTap: !allowViewing
                ? null
                : () => openViewer(
                    context,
                    source: source,
                    fallbackAsset: fallbackAsset,
                    preview: preview,
                  ),
            child: preview != null
                ? Image(
                    image: preview!,
                    fit: BoxFit.cover,
                    alignment: alignment,
                    errorBuilder: (_, _, _) => fallback,
                  )
                : cover.isNotEmpty
                ? _CachedCover(
                    key: ValueKey(cover),
                    source: cover,
                    alignment: alignment,
                    fallback: fallback,
                  )
                : fallback,
          ),
          if (onEdit != null || busy)
            Positioned(
              right: 12,
              top: editLabel == null ? null : 8,
              bottom: editLabel == null ? 16 : null,
              child: Material(
                color: const Color(0xCCFFFFFF),
                elevation: editLabel == null ? 0 : 2,
                shape: editLabel == null
                    ? const CircleBorder()
                    : const StadiumBorder(),
                child: editLabel != null
                    ? TextButton.icon(
                        key: const ValueKey('edit-profile-cover'),
                        onPressed: busy ? null : onEdit,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFAA1640),
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(editLabel!),
                      )
                    : IconButton(
                        key: const ValueKey('edit-profile-cover'),
                        tooltip: 'Change cover photo',
                        onPressed: busy ? null : onEdit,
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.add_a_photo_outlined,
                                color: Color(0xFF222222),
                                size: 22,
                              ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CachedCover extends StatefulWidget {
  const _CachedCover({
    super.key,
    required this.source,
    required this.alignment,
    required this.fallback,
  });

  final String source;
  final Alignment alignment;
  final Widget fallback;

  @override
  State<_CachedCover> createState() => _CachedCoverState();
}

class _CachedCoverState extends State<_CachedCover> {
  Uint8List? _initialBytes;
  Future<Uint8List?>? _request;

  @override
  void initState() {
    super.initState();
    final cache = MediaCache.instance;
    _initialBytes = cache.bytesFor(widget.source);
    if (_initialBytes == null) _request = cache.ensure(widget.source);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _request,
    initialData: _initialBytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) return widget.fallback;
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        alignment: widget.alignment,
        frameBuilder: (_, child, frame, synchronous) =>
            synchronous || frame != null ? child : widget.fallback,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}
