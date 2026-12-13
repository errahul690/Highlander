import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/shared/widgets/app_popup_menu.dart';
import 'package:Highlanders/features/posts/widgets/post_like_burst.dart';
import 'package:Highlanders/shared/widgets/startup_loader.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/features/posts/widgets/post_reaction.dart';
import 'package:Highlanders/features/posts/widgets/post_share_sheet.dart';
import 'package:Highlanders/features/posts/services/post_link_router.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/posts/screens/post_detail_screen.dart';
import 'package:Highlanders/features/posts/screens/post_activity_screen.dart';
import 'package:Highlanders/features/posts/screens/repost_screen.dart';
import 'package:Highlanders/features/profile/screens/user_profile_screen.dart';
import 'package:Highlanders/features/posts/screens/reels_screen.dart';
import 'package:Highlanders/features/gallery/screens/photo_viewer_screen.dart';
import 'package:Highlanders/features/matches/screens/match_preview_screen.dart';
import 'package:Highlanders/features/matches/screens/match_report_screen.dart';
import 'package:Highlanders/features/posts/screens/edit_post_screen.dart';
import 'package:Highlanders/features/posts/widgets/post_video.dart';
import 'package:Highlanders/features/posts/widgets/post_photo_carousel.dart';
import 'package:Highlanders/features/posts/widgets/post_media_gate.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

const _postRed = brandAccent;

class FeedPostCard extends StatefulWidget {
  const FeedPostCard({
    super.key,
    required this.post,
    this.showActions = true,
    this.openComments = true,
    this.onChanged,
    this.videoPosts = const [],
    this.embedded = false,
    this.subtleSurface = false,
    this.viewedProfileId,
  });
  final Map<String, dynamic> post;
  final bool embedded;
  final bool subtleSurface;
  final String? viewedProfileId;
  final bool showActions;
  final bool openComments;
  final VoidCallback? onChanged;
  final List<Map<String, dynamic>> videoPosts;
  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  late Map<String, dynamic> _post;
  bool _busy = false;
  bool _deleted = false;
  final _likeButtonKey = GlobalKey();
  int _likeAnimation = 0;

  String get _postId =>
      _post['_id']?.toString() ?? _post['id']?.toString() ?? '';

  Future<void> _openMatchStory(String id, bool preview) async {
    final club = await ClubRepository.instance.load();
    if (!mounted) return;
    final fixtures = club.fixtures.where((fixture) => fixture.id == id);
    if (fixtures.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: AppSnackBarTone.info,
          content: Text('Match details unavailable.'),
        ),
      );
      return;
    }
    final fixture = fixtures.first;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => preview
            ? MatchPreviewScreen(fixture: fixture)
            : MatchReportScreen(fixture: fixture),
      ),
    );
  }

  bool get _isOwnPost {
    if (_post['isOwnPost'] == true) return true;
    final authorId =
        _post['authorId'] as String? ?? _post['userId'] as String? ?? '';
    if (authorId.isNotEmpty &&
        Session.userId.isNotEmpty &&
        authorId == Session.userId) {
      return true;
    }
    final authorEmail = _post['authorEmail'] as String? ?? '';
    if (authorEmail.isNotEmpty &&
        Session.email.isNotEmpty &&
        authorEmail.toLowerCase() == Session.email.toLowerCase()) {
      return true;
    }
    return false;
  }

  Color _hexToColor(String hex, {Color fallback = Colors.black}) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      }
      if (clean.length == 8) {
        return Color(int.parse(clean, radix: 16));
      }
      if (clean.length == 3) {
        final r = clean[0];
        final g = clean[1];
        final b = clean[2];
        return Color(int.parse('FF$r$r$g$g$b$b', radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _showEditDialog() async {
    final messenger = ScaffoldMessenger.of(context);
    final updated = await openEditPost(context, _post);
    if (updated == null || !mounted) return;
    setState(() => _post = updated);
    messenger.showSnackBar(
      AppSnackBar(content: Text('Post updated successfully')),
    );
    widget.onChanged?.call();
  }

  Future<void> _showDeleteDialog() async {
    final messenger = ScaffoldMessenger.of(context);
    bool deleting = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          Future<void> delete() async {
            setDlgState(() => deleting = true);
            try {
              await PostsApi.instance.deletePost(_post['_id'] as String);
              if (!mounted) return;
              setState(() => _deleted = true);
              if (ctx.mounted) Navigator.pop(ctx);
              messenger.showSnackBar(
                AppSnackBar(content: Text('Post deleted successfully')),
              );
              widget.onChanged?.call();
            } catch (e) {
              if (ctx.mounted) setDlgState(() => deleting = false);
              _error(e);
            }
          }

          return PopScope(
            canPop: !deleting,
            child: Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: clubRed.withValues(alpha: 0.06),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: clubRed.withValues(alpha: 0.12),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: clubRed,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Delete this post?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF1C1B22),
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This post will be permanently removed from your '
                      'profile and the feed. This can’t be undone.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF6E6875),
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: deleting ? null : delete,
                      style: FilledButton.styleFrom(
                        backgroundColor: clubRed,
                        disabledBackgroundColor: clubRed.withValues(alpha: 0.5),
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: deleting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.delete_rounded, size: 19),
                      label: Text(
                        deleting ? 'Deleting…' : 'Delete post',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: deleting ? null : () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF55505C),
                        backgroundColor: const Color(0xFFF4F2F5),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showReportDialog() async {
    final messenger = ScaffoldMessenger.of(context);
    String selectedReason = 'Spam or Misleading';
    const reasons = <(String, String, IconData)>[
      (
        'Spam or Misleading',
        'Fake news, scams or repeated content',
        Icons.report_gmailerrorred_rounded,
      ),
      (
        'Harassment or Bullying',
        'Targeting or insulting someone',
        Icons.sentiment_very_dissatisfied_rounded,
      ),
      (
        'Hate Speech',
        'Attacks on identity or beliefs',
        Icons.record_voice_over_rounded,
      ),
      (
        'Violence or Dangerous',
        'Threats, violence or harmful acts',
        Icons.warning_amber_rounded,
      ),
      (
        'Inappropriate Content',
        'Nudity, graphic or offensive media',
        Icons.visibility_off_rounded,
      ),
      ('Other', 'Something else is wrong', Icons.more_horiz_rounded),
    ];
    bool reporting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> submit() async {
            setSheetState(() => reporting = true);
            try {
              await PostsApi.instance.reportPost(
                _post['_id'] as String,
                reason: selectedReason,
              );
              if (!mounted) return;
              if (ctx.mounted) Navigator.pop(ctx);
              messenger.showSnackBar(
                AppSnackBar(
                  content: Text(
                    'Report submitted. Thank you for keeping Highlanders safe.',
                  ),
                ),
              );
            } catch (e) {
              if (ctx.mounted) setSheetState(() => reporting = false);
              _error(e);
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              16 + MediaQuery.paddingOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2DEE3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: clubRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.flag_rounded,
                          color: clubRed,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Report post',
                              style: TextStyle(
                                color: Color(0xFF1C1B22),
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Why are you reporting this post?',
                              style: TextStyle(
                                color: Color(0xFF8A8590),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: reporting ? null : () => Navigator.pop(ctx),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF4F2F5),
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF55505C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  for (final (reason, hint, icon) in reasons) ...[
                    _reportReasonTile(
                      title: reason,
                      hint: hint,
                      icon: icon,
                      selected: selectedReason == reason,
                      onTap: reporting
                          ? null
                          : () => setSheetState(() => selectedReason = reason),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 4),
                  const Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 15,
                        color: Color(0xFF8A8590),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Our team will review this post.',
                          style: TextStyle(
                            color: Color(0xFF8A8590),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: reporting
                              ? null
                              : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF55505C),
                            side: const BorderSide(color: Color(0xFFE2DEE3)),
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: reporting ? null : submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: clubRed,
                            disabledBackgroundColor: clubRed.withValues(
                              alpha: 0.5,
                            ),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: reporting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            reporting ? 'Submitting…' : 'Submit report',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _reportReasonTile({
    required String title,
    required String hint,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
  }) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? clubRed.withValues(alpha: 0.06) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? clubRed : const Color(0xFFECE9ED),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected ? clubRed : const Color(0xFFF4F2F5),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: selected ? Colors.white : const Color(0xFF6E6875),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: const Color(0xFF1C1B22),
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      hint,
                      style: const TextStyle(
                        color: Color(0xFF8A8590),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? clubRed : Colors.transparent,
                  border: Border.all(
                    color: selected ? clubRed : const Color(0xFFCFCAD2),
                    width: 1.6,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _showBlockDialog() async {
    final messenger = ScaffoldMessenger.of(context);
    final author = _post['authorName'] as String? ?? 'this user';
    bool blocking = false;

    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFF4F2F5),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: const Color(0xFF6E6875)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                text,
                style: const TextStyle(
                  color: Color(0xFF55505C),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          Future<void> block() async {
            setDlgState(() => blocking = true);
            try {
              await PostsApi.instance.blockUser(_post['_id'] as String);
              if (!mounted) return;
              setState(() => _deleted = true);
              if (ctx.mounted) Navigator.pop(ctx);
              messenger.showSnackBar(
                AppSnackBar(content: Text('$author has been blocked.')),
              );
              widget.onChanged?.call();
            } catch (e) {
              if (ctx.mounted) setDlgState(() => blocking = false);
              _error(e);
            }
          }

          return PopScope(
            canPop: !blocking,
            child: Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: brandAccent.withValues(alpha: 0.1),
                            ),
                            child: UserAvatar(
                              userId:
                                  '${_post['authorId'] ?? _post['userId'] ?? ''}',
                              email: '${_post['authorEmail'] ?? ''}',
                              name: author,
                              image: _post['authorImage'] as String? ?? '',
                              radius: 34,
                              viewPhotoOnTap: false,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                color: brandAccent,
                                shape: BoxShape.circle,
                                border: Border.fromBorderSide(
                                  BorderSide(color: Colors.white, width: 3),
                                ),
                              ),
                              child: const Icon(
                                Icons.block_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Block $author?',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1C1B22),
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 18),
                    point(
                      Icons.visibility_off_outlined,
                      'You won’t see posts from this user anymore.',
                    ),
                    point(
                      Icons.settings_outlined,
                      'You can unblock them anytime from Settings → '
                      'Blocked users.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: blocking ? null : block,
                      style: FilledButton.styleFrom(
                        backgroundColor: brandAccent,
                        disabledBackgroundColor: brandAccent.withValues(
                          alpha: 0.5,
                        ),
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: blocking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.block_rounded, size: 19),
                      label: Text(
                        blocking ? 'Blocking…' : 'Block user',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: blocking ? null : () => Navigator.pop(ctx),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF55505C),
                        backgroundColor: const Color(0xFFF4F2F5),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _post = widget.post;
  }

  @override
  void didUpdateWidget(FeedPostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _post = widget.post;
  }

  void _error(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: AppSnackBarTone.error,
          content: Text(userFacingError(error)),
        ),
      );
    }
  }

  Future<void> _pickReaction() async {
    if (_busy) return;
    final button = _likeButtonKey.currentContext?.findRenderObject();
    if (button is! RenderBox || !button.hasSize) return;
    final reaction = await showPostReactionPicker(
      context,
      anchor: button.localToGlobal(Offset.zero) & button.size,
    );
    if (mounted && reaction != null) await _like(reaction: reaction);
  }

  Future<void> _like({PostReaction? reaction}) async {
    final id = _postId;
    if (id.isEmpty || _busy) return;
    if (Session.token.isEmpty) {
      _error('Please log in to like posts.');
      return;
    }
    if (widget.subtleSurface) await HapticFeedback.selectionClick();
    final wasLiked = _post['liked'] == true;
    final previousReaction = _post['reactionType'];
    final currentLikes = (_post['likes'] as num?)?.toInt() ?? 0;
    final nextLiked = reaction != null || !wasLiked;
    final nextReaction = nextLiked
        ? (reaction ?? PostReaction.like).name
        : null;
    final nextLikes = nextLiked == wasLiked
        ? currentLikes
        : nextLiked
        ? currentLikes + 1
        : (currentLikes > 0 ? currentLikes - 1 : 0);

    setState(() {
      _busy = true;
      if (nextLiked && (!wasLiked || previousReaction != nextReaction)) {
        _likeAnimation++;
      }
      _post['liked'] = nextLiked;
      _post['likes'] = nextLikes;
      _post['reactionType'] = nextReaction;
    });

    try {
      final result = await PostsApi.instance.request(
        '/api/user/posts/$id/like',
        method: 'PUT',
        body: {'liked': nextLiked, 'reactionType': nextReaction},
      );
      if (mounted && result['post'] is Map) {
        final updated = Map<String, dynamic>.from(result['post'] as Map);
        _post.addAll(updated);
        setState(() {});
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _post['liked'] = wasLiked;
          _post['likes'] = currentLikes;
          _post['reactionType'] = previousReaction;
        });
      }
      _error(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _comments() async {
    final id = _postId;
    if (id.isEmpty) return;
    await PostDetailScreen.showComments(context, id);
    await _reload();
    widget.onChanged?.call();
  }

  Future<void> _repost() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RepostScreen(post: _post)),
    );
    await _reload();
    widget.onChanged?.call();
  }

  Future<void> _reload() async {
    final id = _postId;
    if (id.isEmpty) return;
    try {
      final post = await PostsApi.instance.getPost(id);
      if (mounted) setState(() => _post = post);
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _share() async {
    try {
      final changed = await showPostShareSheet(context, _post);
      if (mounted && changed) await _reload();
    } catch (error) {
      _error(error);
    }
  }

  String _time() {
    final date = DateTime.tryParse(_post['createdAt'] as String? ?? '');
    if (date == null) return '';
    final age = DateTime.now().difference(date);
    if (age.inMinutes < 1) return 'Just now';
    if (age.inMinutes < 60) return '${age.inMinutes}m ago';
    if (age.inHours < 24) return '${age.inHours}h ago';
    return '${age.inDays}d ago';
  }

  Widget _postImage(String source, {BoxFit fit = BoxFit.contain}) =>
      _CachedPostImage(source: source, fit: fit);

  @override
  Widget build(BuildContext context) {
    if (_deleted) return const SizedBox.shrink();
    final card = _buildCard(context);
    // The parent gate also prepares repost media before revealing this card.
    if (widget.embedded) return card;
    return PostMediaGate(post: _post, child: card);
  }

  Widget _buildCard(BuildContext context) {
    final official = _post['official'] == true;
    final rawBg = _post['backgroundColor'] as String?;
    Color? customBg;
    if (rawBg != null && rawBg.isNotEmpty) {
      try {
        final hex = rawBg.replaceFirst('#', '');
        if (hex.length == 6) {
          customBg = Color(int.parse('FF$hex', radix: 16));
        } else if (hex.length == 8) {
          customBg = Color(int.parse(hex, radix: 16));
        }
      } catch (_) {}
    }
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final cardBg =
        (widget.embedded
            ? (isDarkTheme ? const Color(0xFF202024) : const Color(0xFFF7F6F5))
            : null) ??
        customBg ??
        (widget.subtleSurface && isDarkTheme
            ? const Color(0xFF1C1B20)
            : official
            ? const Color(0xFF131313)
            : Colors.white);
    final isDarkBg = cardBg.computeLuminance() < 0.5;
    final color = isDarkBg
        ? Colors.white
        : widget.subtleSurface
        ? const Color(0xFF201D22)
        : clubInk;
    final mutedColor = isDarkBg
        ? const Color(0xFFC9C9C9)
        : widget.subtleSurface
        ? const Color(0xFF757078)
        : const Color(0xFF77727D);
    final actionColor = isDarkBg ? Colors.white : const Color(0xFF171717);
    final time = _time();
    final avatar = _post['authorImage'] as String? ?? '';
    final avatarUrl = Uri.parse(OtpApi.apiBase).resolve(avatar).toString();
    final savedAvatar = MediaCache.instance.bytesFor(avatarUrl);
    final logoBackground = _hexToColor(
      _post['authorImageBackgroundColor'] as String? ?? '',
      fallback: Colors.white,
    );
    final image = (_post['image'] as String? ?? '').trim();
    final rawImages =
        (_post['images'] as List?)
            ?.map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    final images = rawImages.isNotEmpty
        ? rawImages.toSet().toList()
        : (image.isNotEmpty ? <String>[image] : <String>[]);
    final maxImageHeight = MediaQuery.sizeOf(context).height * .42;
    final video = _post['video'] as String? ?? '';
    final hasMatchLink =
        _post['source'] == 'match' && _post['matchId'] is String;
    final isTextOnly =
        images.isEmpty &&
        video.isEmpty &&
        !hasMatchLink &&
        _post['repost'] is! Map &&
        _post['original_unavailable'] != true;
    final author = _post['authorName'] as String? ?? 'Highlander';
    final authorId = '${_post['authorId'] ?? ''}';
    final feedLayout = widget.viewedProfileId == null;
    final onAuthorTap =
        official || authorId.isEmpty || authorId == widget.viewedProfileId
        ? null
        : () => openUserProfile(context, authorId);
    // Photos sit 4 from the card's sides; the header, caption and actions
    // keep their usual 12 (feed) or 14 (profile). A repost shown inside
    // another card keeps its plain padding.
    const mediaKey = ValueKey('post-photo-media');
    final insetReposted = widget.subtleSurface && widget.embedded;
    final contentInset = EdgeInsets.symmetric(
      horizontal: widget.subtleSurface ? 10 : 8,
    );
    return Container(
      key: ValueKey('post-card-${_post['_id']}'),
      padding: insetReposted
          ? const EdgeInsets.fromLTRB(14, 10, 14, 4)
          : widget.subtleSurface
          ? EdgeInsets.fromLTRB(4, 10, 4, widget.showActions ? 2 : 4)
          : EdgeInsets.fromLTRB(4, 8, 4, widget.showActions ? 2 : 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(
          widget.embedded
              ? 16
              : widget.subtleSurface
              ? 18
              : 22,
        ),
        border: Border.fromBorderSide(
          BorderSide(
            color: widget.embedded
                ? (isDarkBg ? const Color(0x3FFFFFFF) : const Color(0xFFE5E1E2))
                : isDarkBg
                ? const Color(0x26FFFFFF)
                : widget.subtleSurface
                ? (isDarkTheme
                      ? const Color(0xFF38343A)
                      : const Color(0xFFEAE5E7))
                : const Color(0x80F0DCE5),
            width: widget.embedded ? 1 : (feedLayout ? .8 : .6),
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        boxShadow: widget.subtleSurface || widget.embedded
            ? [
                BoxShadow(
                  color: feedLayout
                      ? const Color(0x0C24131E)
                      : const Color(0x0824131E),
                  blurRadius: feedLayout ? 11 : 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : [
                BoxShadow(
                  color: isDarkBg
                      ? const Color(0x1AE4003B)
                      : const Color(0x12900F32),
                  blurRadius: 26,
                  spreadRadius: 1,
                  offset: const Offset(0, 3),
                ),
                const BoxShadow(
                  color: Color(0x120F172A),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
                const BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 3,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final child in <Widget>[
            Row(
              children: [
                official
                    ? CircleAvatar(
                        radius: 20,
                        backgroundColor: logoBackground,
                        child: avatar.isEmpty
                            ? JerseyAvatarFallback(name: author)
                            : ClipOval(
                                child: Image(
                                  image: savedAvatar == null
                                      ? NetworkImage(avatarUrl)
                                      : MemoryImage(savedAvatar),
                                  key: ValueKey(
                                    'post-avatar-$avatar-${MediaCache.instance.generation.value}',
                                  ),
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, error, stack) =>
                                      JerseyAvatarFallback(name: author),
                                ),
                              ),
                      )
                    : Container(
                        padding: EdgeInsets.all(
                          feedLayout ? 1 : (widget.subtleSurface ? 1.5 : 2),
                        ),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _postRed, width: 1.5),
                        ),
                        child: UserAvatar(
                          userId:
                              '${_post['authorId'] ?? _post['userId'] ?? ''}',
                          email: '${_post['authorEmail'] ?? ''}',
                          currentUser: _isOwnPost,
                          name: author,
                          image: avatar,
                          radius: feedLayout ? 17.5 : 21,
                        ),
                      ),
                SizedBox(width: feedLayout ? 8 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: GestureDetector(
                              onTap: onAuthorTap,
                              child: Text(
                                author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: color,
                                  fontFamily: clubFontFamily,
                                  fontSize: 16,
                                  height: 1.1875,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0,
                                ),
                              ),
                            ),
                          ),
                          if (official) ...[
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.check_circle_outline,
                              color: clubRed,
                              size: 16,
                              semanticLabel: 'Verified admin',
                            ),
                          ],
                        ],
                      ),
                      if (time.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          time,
                          style: TextStyle(
                            color: mutedColor,
                            fontFamily: clubFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 1.23,
                          ),
                        ),
                      ],
                      // if (official) ...[
                      //   const SizedBox(height: 5),
                      //   Container(
                      //     padding: const EdgeInsets.symmetric(
                      //       horizontal: 10,
                      //       vertical: 3,
                      //     ),
                      //     decoration: BoxDecoration(
                      //       color: const Color(0xFFB80C1C),
                      //       borderRadius: BorderRadius.circular(12),
                      //     ),
                      //     // child: const Text(
                      //     //   'CLUB UPDATE',
                      //     //   style: TextStyle(
                      //     //     color: Colors.white,
                      //     //     fontSize: 10,
                      //     //     fontWeight: FontWeight.w700,
                      //     //   ),
                      //     // ),
                      //   ),
                      // ],
                    ],
                  ),
                ),
                if (!official)
                  AppPopupMenu<String>(
                    buttonSize: widget.subtleSurface ? 40 : 32,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: actionColor,
                      size: widget.viewedProfileId == null
                          ? (widget.subtleSurface ? 20 : 22)
                          : 24,
                    ),
                    onSelected: (value) async {
                      if (value == 'copy') {
                        final messenger = ScaffoldMessenger.of(context);
                        final configured = '${_post['share_url'] ?? ''}'.trim();
                        final link = configured.isNotEmpty
                            ? configured
                            : sharedPostUrl(
                                '${_post['_id']}',
                                await OtpApi.instance.loadFrontendUrl(),
                              );
                        await Clipboard.setData(ClipboardData(text: link));
                        if (!mounted) return;
                        messenger.showSnackBar(
                          AppSnackBar(
                            content: Text('Link copied to clipboard'),
                          ),
                        );
                      } else if (value == 'edit') {
                        await _showEditDialog();
                      } else if (value == 'delete') {
                        await _showDeleteDialog();
                      } else if (value == 'report') {
                        await _showReportDialog();
                      } else if (value == 'block') {
                        await _showBlockDialog();
                      }
                    },
                    itemBuilder: (_) {
                      if (_isOwnPost) {
                        return [
                          AppMenuItem<String>(
                            value: 'edit',
                            label: 'Edit Post',
                            icon: Icons.edit_outlined,
                          ),
                          AppMenuItem<String>(
                            value: 'delete',
                            label: 'Delete Post',
                            icon: Icons.delete_outline,
                            danger: true,
                          ),
                          // PopupMenuItem(
                          //   value: 'copy',
                          //   child: Row(
                          //     children: [
                          //       Icon(Icons.link, size: 18),
                          //       SizedBox(width: 10),
                          //       Text('Copy post link'),
                          //     ],
                          //   ),
                          // ),
                        ];
                      } else {
                        return [
                          AppMenuItem<String>(
                            value: 'report',
                            label: 'Report Post',
                            icon: Icons.flag_outlined,
                          ),
                          AppMenuItem<String>(
                            value: 'block',
                            label: 'Block User',
                            icon: Icons.block_outlined,
                            danger: true,
                          ),
                          // PopupMenuItem(
                          //   value: 'copy',
                          //   child: Row(
                          //     children: [
                          //       Icon(Icons.link, size: 18),
                          //       SizedBox(width: 10),
                          //       Text('Copy post link'),
                          //     ],
                          //   ),
                          // ),
                        ];
                      }
                    },
                  ),
              ],
            ),
            if ((_post['content'] as String? ?? '').isNotEmpty) ...[
              SizedBox(height: feedLayout ? 8 : 6),
              _PostText(
                text: _post['content'] as String,
                color: isDarkBg ? Colors.white : const Color(0xFF171717),
                collapsedLines: isTextOnly ? 4 : (widget.subtleSurface ? 3 : 2),
                fontSize: 16,
              ),
            ],
            if (hasMatchLink)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _openMatchStory(
                    _post['matchId'] as String,
                    _post['matchStoryType'] == 'preview',
                  ),
                  child: Text(
                    _post['matchStoryType'] == 'preview'
                        ? 'Read Match Preview'
                        : 'Read Match Report',
                  ),
                ),
              ),
            if (images.isNotEmpty) ...[
              const SizedBox(height: 12),
              ConstrainedBox(
                key: mediaKey,
                constraints: BoxConstraints(
                  minWidth: double.infinity,
                  maxHeight: maxImageHeight,
                ),
                child: images.length == 1
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(
                          widget.subtleSurface ? 15 : 18,
                        ),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PhotoViewerScreen(
                                  images: images,
                                  initialIndex: 0,
                                  authorName: author,
                                  content: _post['content'] as String?,
                                ),
                              ),
                            );
                          },
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: maxImageHeight,
                            ),
                            child: ColoredBox(
                              color: isDarkBg
                                  ? const Color(0xFF29292E)
                                  : const Color(0xFFF5F4F3),
                              child: _postImage(
                                images.first,
                                fit: insetReposted
                                    ? BoxFit.contain
                                    : BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      )
                    : PostPhotoCarousel(
                        images: images,
                        borderRadius: widget.subtleSurface ? 15 : 18,
                        imageBuilder: (src) => _postImage(
                          src,
                          fit: insetReposted ? BoxFit.contain : BoxFit.cover,
                        ),
                        isDark: isDarkBg,
                        onPhotoTap: (index) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PhotoViewerScreen(
                                images: images,
                                initialIndex: index,
                                authorName: author,
                                content: _post['content'] as String?,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
            if (video.isNotEmpty) ...[
              const SizedBox(height: 12),
              PostVideo(
                key: ValueKey(video),
                source: video,
                onOpen: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReelsScreen(
                        initialPost: _post,
                        initialPosts: widget.videoPosts,
                      ),
                    ),
                  );
                  if (mounted) {
                    await _reload();
                    widget.onChanged?.call();
                  }
                },
              ),
            ],
            if (_post['repost'] is Map) ...[
              const SizedBox(height: 12),
              FeedPostCard(
                post: Map<String, dynamic>.from(_post['repost'] as Map),
                showActions: false,
                embedded: true,
                subtleSurface: true,
                viewedProfileId: widget.viewedProfileId,
              ),
            ],
            if (_post['original_unavailable'] == true)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Original post unavailable',
                  style: TextStyle(color: authMuted),
                ),
              ),
            if (widget.showActions) ...[
              const SizedBox(height: 2),
              _postActionBar(context, official: official, color: actionColor),
            ],
          ])
            if (insetReposted || child.key == mediaKey)
              child
            else
              Padding(padding: contentInset, child: child),
        ],
      ),
    );
  }

  Widget _postActionBar(
    BuildContext context, {
    required bool official,
    required Color color,
  }) {
    const iconSize = 23.0;
    final likes = (_post['likes'] as num?)?.toInt() ?? 0;
    void viewReactions() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PostActivityScreen(post: _post)),
    );

    final likeAction = SizedBox(
      key: _likeButtonKey,
      width: 40,
      child: PostLikeBurst(
        trigger: _likeAnimation,
        reaction:
            PostReaction.fromValue(_post['reactionType']) ?? PostReaction.like,
        child: _PostAction(
          tooltip: 'Like post',
          onPressed: _busy ? null : _like,
          onLongPress: _busy ? null : _pickReaction,
          asset: 'unlike-ic.png',
          reaction: _post['liked'] == true
              ? PostReaction.fromValue(_post['reactionType']) ??
                    PostReaction.like
              : null,
          color: color,
          selected: _post['liked'] == true,
          iconSize: iconSize,
        ),
      ),
    );
    final actions = <Widget>[
      likeAction,
      _PostAction(
        tooltip: 'Comment on post',
        onPressed: widget.openComments ? _comments : null,
        asset: 'comment-ic.png',
        color: color,
        label: (_post['comments'] ?? 0).toString(),
        iconSize: iconSize,
      ),
      if (!official)
        _PostAction(
          tooltip: 'Repost',
          onPressed: _repost,
          asset: 'repost.png',
          color: color,
          iconSize: iconSize,
        ),
      _PostAction(
        tooltip: 'Share post',
        onPressed: _share,
        asset: 'share-ic.png',
        color: color,
        iconSize: iconSize,
      ),
    ];
    final reactions = <Widget>[
      if (likes > 0)
        _PostAction(
          tooltip: 'View reactions',
          iconSize: 20,
          onPressed: viewReactions,
          asset: 'unlike-ic.png',
          reaction:
              PostReaction.fromValue(_post['reactionType']) ??
              PostReaction.like,
          color: color,
          label: likes.toString(),
        ),
    ];

    return Row(children: [...actions, const Spacer(), ...reactions]);
  }
}

class _CachedPostImage extends StatefulWidget {
  const _CachedPostImage({required this.source, required this.fit});
  final String source;
  final BoxFit fit;

  @override
  State<_CachedPostImage> createState() => _CachedPostImageState();
}

class _CachedPostImageState extends State<_CachedPostImage> {
  Uint8List? _bytes;
  bool _failed = false;
  late String _url;
  late int _generation;

  @override
  void initState() {
    super.initState();
    _generation = MediaCache.instance.generation.value;
    _url = ClubRepository.mediaUrl(widget.source);
    _bytes = MediaCache.instance.bytesFor(_url);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bytes = PreparedPostMedia.maybeOf(context)?.photos[_url] ?? _bytes;
    if (_bytes == null && _url.isNotEmpty) _load();
  }

  @override
  void didUpdateWidget(covariant _CachedPostImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final url = ClubRepository.mediaUrl(widget.source);
    final generation = MediaCache.instance.generation.value;
    if (url == _url && generation == _generation) return;
    _generation = generation;
    _url = url;
    _failed = false;
    _bytes =
        PreparedPostMedia.maybeOf(context)?.photos[url] ??
        MediaCache.instance.bytesFor(url);
    if (_bytes == null && url.isNotEmpty) _load();
  }

  Future<void> _load() async {
    final url = _url;
    final bytes = await MediaCache.instance.ensure(url);
    if (!mounted || url != _url) return;
    setState(() {
      _bytes = bytes;
      _failed = bytes == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(480, 1440);
    final bytes = _bytes;
    if (bytes == null) {
      return ColoredBox(
        color: const Color(0xFFF3F4F8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 48 || constraints.maxHeight < 48) {
              return const SizedBox.shrink();
            }
            return Center(
              child: _failed
                  ? const Icon(
                      Icons.image_not_supported_outlined,
                      color: authMuted,
                    )
                  : const StartupLoader(),
            );
          },
        ),
      );
    }
    return Image.memory(
      bytes,
      width: double.infinity,
      fit: widget.fit,
      alignment: Alignment.center,
      gaplessPlayback: true,
      cacheWidth: width,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, error, stack) => const SizedBox(
        height: 180,
        child: Center(
          child: Icon(Icons.image_not_supported_outlined, color: authMuted),
        ),
      ),
    );
  }
}

class _PostText extends StatefulWidget {
  const _PostText({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.collapsedLines,
  });

  final String text;
  final Color color;
  final double fontSize;
  final int collapsedLines;

  @override
  State<_PostText> createState() => _PostTextState();
}

class _PostTextState extends State<_PostText> {
  static final _hashtag = RegExp(r'(?<![\w])#[\w]+', unicode: true);
  bool _expanded = false;

  TextStyle get _style => TextStyle(
    fontFamily: clubFontFamily,
    color: widget.color,
    fontSize: widget.fontSize,
    fontWeight: FontWeight.w400,
    height: 1.3125,
    letterSpacing: 0,
  );

  TextSpan _spanFor(String text) {
    final children = <InlineSpan>[];
    var start = 0;
    for (final match in _hashtag.allMatches(text)) {
      if (match.start > start) {
        children.add(TextSpan(text: text.substring(start, match.start)));
      }
      children.add(
        TextSpan(
          text: match.group(0),
          style: const TextStyle(color: _postRed),
        ),
      );
      start = match.end;
    }
    if (start < text.length) {
      children.add(TextSpan(text: text.substring(start)));
    }
    return TextSpan(children: children, style: _style);
  }

  bool _overflows(double maxWidth) {
    if (!maxWidth.isFinite) return false;
    final painter = TextPainter(
      text: _spanFor(widget.text),
      maxLines: widget.collapsedLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: maxWidth);
    final overflows = painter.didExceedMaxLines;
    painter.dispose();
    return overflows;
  }

  void _toggle() => setState(() => _expanded = !_expanded);

  Widget _toggleButton(bool expanded) => Semantics(
    button: true,
    child: InkWell(
      key: ValueKey(expanded ? 'post-show-less' : 'post-show-more'),
      borderRadius: BorderRadius.circular(8),
      onTap: _toggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              expanded ? 'Show less' : 'Show more',
              style: _style.copyWith(
                color: _postRed,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              color: _postRed,
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );

  @override
  void didUpdateWidget(_PostText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final overflows = _overflows(constraints.maxWidth);
        final expanded = _expanded && overflows;
        if (!overflows) return Text.rich(_spanFor(widget.text));
        final scaler = MediaQuery.textScalerOf(context);
        final labelPainter = TextPainter(
          text: TextSpan(
            text: expanded ? 'Show less' : 'Show more',
            style: _style.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        final toggleSize = Size(
          labelPainter.width + 27,
          labelPainter.height + 4,
        );
        labelPainter.dispose();
        final toggle = WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _toggleButton(expanded),
        );
        var visibleText = widget.text;
        if (!expanded) {
          // Reserve space for the inline control when finding the cutoff.
          // Characters keeps emoji and joined Unicode characters intact.
          final characters = widget.text.characters.toList();
          var low = 0;
          var high = characters.length;
          while (low < high) {
            final mid = (low + high + 1) ~/ 2;
            final candidate = '${characters.take(mid).join().trimRight()}...  ';
            final painter =
                TextPainter(
                    text: TextSpan(
                      style: _style,
                      children: [_spanFor(candidate), toggle],
                    ),
                    textDirection: Directionality.of(context),
                    textScaler: scaler,
                    maxLines: widget.collapsedLines,
                  )
                  ..setPlaceholderDimensions([
                    PlaceholderDimensions(
                      size: toggleSize,
                      alignment: PlaceholderAlignment.middle,
                    ),
                  ])
                  ..layout(maxWidth: constraints.maxWidth);
            final fits = !painter.didExceedMaxLines;
            painter.dispose();
            if (fits) {
              low = mid;
            } else {
              high = mid - 1;
            }
          }
          visibleText = '${characters.take(low).join().trimRight()}...';
        }
        return Text.rich(
          TextSpan(
            style: _style,
            children: [_spanFor('$visibleText  '), toggle],
          ),
        );
      },
    );
  }
}

class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.tooltip,
    required this.asset,
    required this.color,
    required this.onPressed,
    this.label,
    this.selected = false,
    this.onLongPress,
    this.reaction,
    this.iconSize = 24,
  });
  final String tooltip, asset;
  final Color color;
  final VoidCallback? onPressed, onLongPress;
  final String? label;
  final bool selected;
  final PostReaction? reaction;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      selected: selected,
      child: TextButton(
        onPressed: onPressed,
        onLongPress: onLongPress,
        style: TextButton.styleFrom(
          foregroundColor: selected ? _postRed : color,
          alignment: Alignment.center,
          minimumSize: const Size(40, 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reaction != null)
              PostReactionIcon(reaction: reaction!, size: iconSize)
            else
              Image.asset(
                'assets/icons/post-actions/$asset',
                width: iconSize,
                height: iconSize,
                fit: BoxFit.contain,
                color: selected ? _postRed : color,
                excludeFromSemantics: true,
              ),
            if (label != null) ...[
              const SizedBox(width: 5),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  height: 1.1,
                  color: selected ? _postRed : color,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
