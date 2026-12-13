import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/features/posts/widgets/post_video.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

const _maxLength = 500;

/// Opens the caption editor for [post], laid out like Create Post. Returns the
/// updated post once saved, or null when the person backs out.
Future<Map<String, dynamic>?> openEditPost(
  BuildContext context,
  Map<String, dynamic> post,
) => Navigator.of(context).push<Map<String, dynamic>>(
  MaterialPageRoute(builder: (_) => EditPostScreen(post: post)),
);

class EditPostScreen extends StatefulWidget {
  const EditPostScreen({super.key, required this.post, this.save});

  final Map<String, dynamic> post;

  /// Sends the new caption; defaults to the posts API.
  final Future<Map<String, dynamic>> Function(String content)? save;

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final String _original = '${widget.post['content'] ?? ''}';
  late final TextEditingController _body = TextEditingController(
    text: _original,
  );
  bool _saving = false;
  bool _rewriting = false;
  String _error = '';

  List<String> get _photos {
    final images = (widget.post['images'] as List?)
        ?.map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    if (images != null && images.isNotEmpty) return images;
    final image = '${widget.post['image'] ?? ''}'.trim();
    return image.isEmpty ? const [] : [image];
  }

  String get _video => '${widget.post['video'] ?? ''}'.trim();
  bool get _hasMedia => _photos.isNotEmpty || _video.isNotEmpty;
  bool get _busy => _saving || _rewriting;
  bool get _canSave {
    final text = _body.text.trim();
    return !_busy && text != _original.trim() && (text.isNotEmpty || _hasMedia);
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _rewrite() async {
    if (_busy) return;
    final draft = _body.text;
    setState(() {
      _rewriting = true;
      _error = '';
    });
    try {
      final result = await PostsApi.instance.request(
        '/api/user/posts/rewrite',
        timeout: const Duration(seconds: 30),
        method: 'POST',
        body: {'content': draft.trim()},
      );
      if (!mounted) return;
      if (_body.text != draft) {
        setState(
          () => _error =
              'Your text changed. Tap Rewrite again to use the latest text.',
        );
        return;
      }
      setState(() {
        _body.text = result['content'] as String;
        _body.selection = TextSelection.collapsed(offset: _body.text.length);
      });
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _rewriting = false);
    }
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final content = _body.text.trim();
      final updated = await (widget.save != null
          ? widget.save!(content)
          : PostsApi.instance.updatePost(
              '${widget.post['_id']}',
              content: content,
            ));
      if (mounted) Navigator.of(context).pop(updated);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = userFacingError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomGap = keyboardOpen
        ? 8.0
        : Theme.of(context).platform == TargetPlatform.iOS
        ? 12.0
        : 20.0;
    final author = '${widget.post['authorName'] ?? ''}'.trim();
    final name = author.isNotEmpty
        ? author
        : (Session.name.trim().isEmpty ? 'Highlander' : Session.name.trim());
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: PopScope(
        canPop: !_saving,
        child: ClubScaffold(
          scrollBehindHeader: false,
          backgroundColor: Colors.white,
          appBar: ClubHeader(
            title: 'Edit Post',
            showSearch: false,
            showSupport: false,
            showNotifications: false,
            onBack: () {
              if (!_saving) Navigator.of(context).maybePop();
            },
          ),
          body: ClubPageBody(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxHeight < 420;
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!compact) ...[
                                _author(name),
                                const SizedBox(height: 18),
                              ],
                              Flexible(child: _editor()),
                              if (_hasMedia && !compact && !keyboardOpen) ...[
                                const SizedBox(height: 16),
                                _mediaLabel(),
                                const SizedBox(height: 10),
                                Flexible(child: _media()),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(22, 8, 22, bottomGap),
                    child: Column(
                      children: [
                        if (_error.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _error,
                              key: const ValueKey('edit-post-error'),
                              style: const TextStyle(
                                color: authRed,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        _buttons(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _author(String name) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFF3DED1), width: 3),
        ),
        child: UserAvatar(
          userId: '${widget.post['authorId'] ?? widget.post['userId'] ?? ''}',
          email: '${widget.post['authorEmail'] ?? ''}',
          currentUser: true,
          name: name,
          image: '${widget.post['authorImage'] ?? ''}',
          radius: 19,
          backgroundColor: const Color(0xFF8C238E),
          foregroundColor: Colors.white,
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );

  Widget _editor() => Container(
    key: const ValueKey('edit-post-editor'),
    height: 172,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFD9DEE8), width: 1.2),
      borderRadius: BorderRadius.circular(19),
    ),
    child: Column(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('edit-post-body'),
            controller: _body,
            enabled: !_busy,
            maxLength: _maxLength,
            maxLines: null,
            expands: true,
            cursorColor: authRed,
            textCapitalization: TextCapitalization.sentences,
            textAlignVertical: TextAlignVertical.top,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 16, height: 1.5),
            decoration: const InputDecoration(
              hintText: 'What is on your mind?',
              hintStyle: TextStyle(color: authMuted, fontSize: 16),
              counterText: '',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.all(16),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _body.text.trim().isEmpty && !_hasMedia
                      ? 'Write something to save this post.'
                      : 'Share a moment. Let the Highland roar.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _body.text.trim().isEmpty && !_hasMedia
                        ? authRed
                        : authMuted,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_body.text.characters.length}/$_maxLength',
                key: const ValueKey('edit-post-count'),
                style: const TextStyle(color: authMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _mediaLabel() => Row(
    key: const ValueKey('edit-post-media-label'),
    children: [
      Expanded(
        child: Text(
          _video.isNotEmpty
              ? 'Video'
              : _photos.length == 1
              ? 'Photo'
              : 'Photos (${_photos.length})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(width: 8),
      const Icon(Icons.lock_outline_rounded, size: 14, color: authMuted),
      const SizedBox(width: 4),
      const Flexible(
        child: Text(
          "Media can't be changed",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: authMuted),
        ),
      ),
    ],
  );

  Widget _media() {
    if (_video.isNotEmpty && _photos.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: PostVideo(key: ValueKey(_video), source: _video),
      );
    }
    final photos = _photos;
    if (photos.length == 1) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: SizedBox(width: double.infinity, child: _photo(photos.first)),
      );
    }
    final shown = photos.take(4).toList();
    return SizedBox(
      height: 110,
      child: Row(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _photo(shown[i])),
          ],
        ],
      ),
    );
  }

  Widget _photo(String source) {
    final url = ClubRepository.mediaUrl(source);
    final bytes = MediaCache.instance.bytesFor(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: const Color(0xFFF5F4F3),
        child: Image(
          image: bytes == null ? NetworkImage(url) : MemoryImage(bytes),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Center(child: Icon(Icons.image_outlined, color: authMuted)),
        ),
      ),
    );
  }

  Widget _buttons() => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: OutlinedButton(
          key: const ValueKey('edit-post-rewrite'),
          style: OutlinedButton.styleFrom(
            disabledForegroundColor: authRed,
            foregroundColor: authRed,
            side: const BorderSide(color: Color(0xFFE8C3BF)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: const Size(0, 52),
          ),
          onPressed: _busy || _body.text.trim().isEmpty ? null : _rewrite,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome_outlined, size: 18),
              const SizedBox(width: 7),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _rewriting ? 'Writing...' : 'Rewrite',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const Text(
                      'Football fan caption',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: authMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: FilledButton(
          key: const ValueKey('edit-post-save'),
          style: FilledButton.styleFrom(
            backgroundColor: authRed,
            disabledBackgroundColor: _saving
                ? authRed
                : authRed.withValues(alpha: .4),
            disabledForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            minimumSize: const Size(0, 52),
          ),
          onPressed: _canSave ? _save : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_rounded, size: 19),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _saving ? 'Saving...' : 'Save Changes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
