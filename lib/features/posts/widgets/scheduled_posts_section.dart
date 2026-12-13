import 'dart:async';

import 'package:flutter/material.dart';

import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/network/realtime_client.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/chat/widgets/chat_scheduled.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/features/posts/screens/edit_post_screen.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/shared/widgets/app_snack_bar.dart';

const _ink = Color(0xFF171717);
const _muted = Color(0xFF6D7383);
const _failedRed = Color(0xFFC0392B);

/// The signed-in person's posts waiting to be published, shown on their own
/// profile. Renders nothing when there are none.
class ScheduledPostsSection extends StatefulWidget {
  const ScheduledPostsSection({super.key, this.api});

  final PostsApi? api;

  @override
  State<ScheduledPostsSection> createState() => _ScheduledPostsSectionState();
}

class _ScheduledPostsSectionState extends State<ScheduledPostsSection> {
  PostsApi get _api => widget.api ?? PostsApi.instance;
  List<Map<String, dynamic>> _posts = const [];
  final Set<String> _busy = {};
  StreamSubscription<Map<String, dynamic>>? _changes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _changes = RealtimeClient.instance.settingsChanges.listen((event) {
      final resource = event['resource'];
      if (resource == 'scheduled-posts' ||
          resource == 'all' ||
          (resource == 'posts' && event['action'] != 'liked')) {
        unawaited(_load());
      }
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final posts = await _api.scheduledPosts();
      if (mounted) setState(() => _posts = posts);
    } catch (_) {
      // Keep what is shown; the next change or visit tries again.
    }
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        AppSnackBar(
          tone: error ? AppSnackBarTone.error : AppSnackBarTone.info,
          content: Text(text),
        ),
      );
  }

  Future<void> _run(String id, Future<void> Function() work) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await work();
    } catch (error) {
      if (mounted) _snack(userFacingError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
      await _load();
    }
  }

  Future<void> _actions(Map<String, dynamic> post) async {
    final id = '${post['_id']}';
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ActionsSheet(post: post),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'publish':
        await _run(id, () async {
          await _api.publishScheduledPost(id);
          RealtimeClient.instance.dispatchSettingsUpdate({
            'resource': 'posts',
            'action': 'created',
          });
          if (mounted) _snack('Post published');
        });
      case 'reschedule':
        final when = await showChatSchedulePicker(
          context,
          title: 'Change time',
          initial: chatScheduledAt({'sendAt': post['publishAt']}),
          preview: _previewText(post),
        );
        if (when == null || !mounted) return;
        await _run(id, () async {
          await _api.updateScheduledPost(id, publishAt: when);
          if (mounted) _snack('Now going live ${chatScheduleLabel(when)}');
        });
      case 'edit':
        final updated = await Navigator.of(context).push<Map<String, dynamic>>(
          MaterialPageRoute(
            builder: (_) => EditPostScreen(
              post: post,
              save: (content) => _api.updateScheduledPost(id, content: content),
            ),
          ),
        );
        if (updated != null && mounted) {
          _snack('Caption updated');
          await _load();
        }
      case 'delete':
        final sure = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text('Delete scheduled post?'),
            content: const Text('It will not be published.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                key: const ValueKey('scheduled-post-delete-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: _failedRed),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (sure != true || !mounted) return;
        await _run(id, () async {
          await _api.deleteScheduledPost(id);
          if (mounted) _snack('Scheduled post deleted');
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_posts.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('scheduled-posts'),
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Scheduled',
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : _ink,
                    fontFamily: clubFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7E8ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_posts.length}/10',
                  style: const TextStyle(
                    color: authRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Only you can see these',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final post in _posts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ScheduledPostTile(
                post: post,
                busy: _busy.contains('${post['_id']}'),
                onTap: () => _actions(post),
              ),
            ),
        ],
      ),
    );
  }
}

String _previewText(Map<String, dynamic> post) {
  final text = '${post['content'] ?? ''}'.trim();
  if (text.isNotEmpty) return text;
  if ('${post['video'] ?? ''}'.isNotEmpty) return 'Video post';
  final photos = (post['images'] as List?)?.length ?? 0;
  return photos > 1 ? '$photos photos' : 'Photo post';
}

class _ScheduledPostTile extends StatelessWidget {
  const _ScheduledPostTile({
    required this.post,
    required this.busy,
    required this.onTap,
  });

  final Map<String, dynamic> post;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final failed = post['status'] == 'failed';
    final when = chatScheduledAt({'sendAt': post['publishAt']});
    final image = '${post['image'] ?? ''}';
    final video = '${post['video'] ?? ''}';
    final photos = (post['images'] as List?)?.length ?? 0;
    final caption = '${post['content'] ?? ''}'.trim();
    return Material(
      color: failed ? const Color(0xFFFFF6F5) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: failed ? const Color(0xFFF2C4BF) : const Color(0xFFEBDDE2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('scheduled-post-${post['_id']}'),
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _Thumb(image: image, video: video.isNotEmpty, photos: photos),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caption.isNotEmpty ? caption : _previewText(post),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: caption.isNotEmpty ? _ink : _muted,
                        fontSize: 14.5,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          failed
                              ? Icons.error_outline_rounded
                              : Icons.schedule_rounded,
                          size: 14,
                          color: failed ? _failedRed : authRed,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            failed
                                ? 'Not posted · tap to retry'
                                : when == null
                                ? 'Scheduled'
                                : chatScheduleLabel(when),
                            key: ValueKey('scheduled-post-time-${post['_id']}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: failed ? _failedRed : authRed,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (failed && '${post['error'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${post['error']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: authRed,
                      ),
                    )
                  : const Icon(Icons.more_vert_rounded, color: _muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.image,
    required this.video,
    required this.photos,
  });

  final String image;
  final bool video;
  final int photos;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (image.isNotEmpty) {
      final url = ClubRepository.mediaUrl(image);
      final bytes = MediaCache.instance.bytesFor(url);
      child = Image(
        image: bytes == null ? NetworkImage(url) : MemoryImage(bytes),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.image_outlined, color: _muted),
      );
    } else if (video) {
      child = const ColoredBox(
        color: Color(0xFF1E1A1C),
        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
      );
    } else {
      child = const Icon(Icons.notes_rounded, color: authRed, size: 24);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 56,
        height: 56,
        child: ColoredBox(
          color: const Color(0xFFF7E8ED),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (photos > 1)
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xB3000000),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$photos',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({required this.post});

  final Map<String, dynamic> post;

  Widget _row(
    BuildContext context, {
    required String value,
    required IconData icon,
    required String label,
    Color color = _ink,
  }) => ListTile(
    key: ValueKey('scheduled-post-$value'),
    leading: Icon(icon, color: color),
    title: Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    ),
    onTap: () => Navigator.pop(context, value),
  );

  @override
  Widget build(BuildContext context) {
    final failed = post['status'] == 'failed';
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        8,
        10,
        8,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFDCD6D8),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _row(
                  context,
                  value: 'publish',
                  icon: Icons.send_rounded,
                  label: failed ? 'Try posting now' : 'Post now',
                  color: authRed,
                ),
                _row(
                  context,
                  value: 'reschedule',
                  icon: Icons.schedule_rounded,
                  label: 'Change time',
                ),
                _row(
                  context,
                  value: 'edit',
                  icon: Icons.edit_outlined,
                  label: 'Edit caption',
                ),
                _row(
                  context,
                  value: 'delete',
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete',
                  color: _failedRed,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
