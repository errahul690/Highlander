import 'package:Highlanders/shared/widgets/app_snack_bar.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/shared/data/club_repository.dart';

import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/network/realtime_client.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/features/chat/widgets/chat_scheduled.dart';
import 'package:Highlanders/features/posts/widgets/post_video.dart';
import 'package:Highlanders/features/posts/screens/post_image_editor.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({
    super.key,
    this.initialPost,
    this.savePost,
    this.upload,
  });
  final Map<String, dynamic>? initialPost;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>)? savePost;
  final Future<String> Function(XFile)? upload;
  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _body = TextEditingController();
  final _bodyFocus = FocusNode();
  final _picker = ImagePicker();
  final List<XFile> _images = [];
  final _originalPreviews = <String, Future<Uint8List?>>{};
  Timer? _editConfirmationTimer;
  XFile? _video;
  bool _saving = false;
  bool _rewriting = false;
  bool _editingImages = false;
  String _error = '';
  bool get _editing => widget.initialPost != null;
  late final List<String> _originalImages;
  late final String _originalVideo;
  late final String _originalBody;

  @override
  void initState() {
    super.initState();
    final post = widget.initialPost;
    _originalBody = '${post?['content'] ?? ''}';
    final images = (post?['images'] as List? ?? [])
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toList();
    final legacy = '${post?['image'] ?? ''}';
    _originalImages = images.isNotEmpty
        ? images
        : [if (legacy.isNotEmpty) legacy];
    _originalVideo = '${post?['video'] ?? ''}';
    _body.text = _originalBody;
    _images.addAll(_originalImages.map(XFile.new));
    if (_originalVideo.isNotEmpty) _video = XFile(_originalVideo);
  }

  bool get _changed =>
      _body.text.trim() != _originalBody.trim() ||
      _video?.path != (_originalVideo.isEmpty ? null : _originalVideo) ||
      _images.length != _originalImages.length ||
      List.generate(_images.length, (index) => index).any(
        (index) =>
            index >= _originalImages.length ||
            _images[index].path != _originalImages[index],
      );

  Future<String> _upload(XFile file) =>
      (widget.upload ?? PostsApi.instance.upload)(file);
  String _mediaReference(String source) {
    final path = Uri.tryParse(source)?.path ?? source;
    return path.startsWith('/uploads/') ? path : source;
  }

  Future<List<String>> _uploadPhotos() async => [
    for (final file in _images)
      _originalImages.contains(file.path)
          ? _mediaReference(file.path)
          : await _upload(file),
  ];
  Future<String> _uploadVideo() async => _video == null
      ? ''
      : _video!.path == _originalVideo
      ? _mediaReference(_originalVideo)
      : await _upload(_video!);

  Future<XFile> _localPhoto(XFile file) async {
    if (!_originalImages.contains(file.path)) return file;
    final url = ClubRepository.mediaUrl(file.path);
    final bytes = await MediaCache.instance.ensure(url);
    if (bytes == null) throw Exception('Could not load this photo. Try again.');
    if (bytes.length > 15 * 1024 * 1024)
      throw Exception('Each image must be smaller than 15 MB.');
    final folder = await Directory.systemTemp.createTemp('post-photo-');
    final local = File(
      '${folder.path}/photo.${Uri.tryParse(url)?.path.split('.').last ?? 'jpg'}',
    );
    await local.writeAsBytes(bytes);
    return XFile(local.path);
  }

  @override
  void dispose() {
    _editConfirmationTimer?.cancel();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_editingImages || _saving || _rewriting) return;
    setState(() => _editingImages = true);
    _bodyFocus.unfocus();
    try {
      final remaining = 4 - _images.length;
      if (remaining == 0) return;
      List<XFile> files;
      if (remaining == 1) {
        final file = await _picker.pickImage(source: ImageSource.gallery);
        files = file == null ? [] : [file];
      } else {
        files = await _picker.pickMultiImage(limit: remaining);
      }
      for (final file in files.take(remaining)) {
        if (await file.length() > 15 * 1024 * 1024) {
          throw Exception('Each image must be smaller than 15 MB.');
        }
      }
      if (files.isEmpty || !mounted) return;
      final edited = await Navigator.of(context).push<List<XFile>>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              PostImageEditor(images: files.take(remaining).toList()),
        ),
      );
      if (mounted && edited != null) {
        setState(() {
          _images.addAll(edited.take(remaining));
          _error = '';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingError(error));
      }
    } finally {
      if (mounted) setState(() => _editingImages = false);
    }
  }

  Future<void> _editSelectedImages(int index) async {
    if (_editingImages || _saving || _rewriting) return;
    setState(() => _editingImages = true);
    _bodyFocus.unfocus();
    try {
      final local = <XFile>[];
      final originals = <String, XFile>{};
      final downloadedFiles = await Future.wait(_images.map(_localPhoto));
      for (var index = 0; index < _images.length; index++) {
        final file = _images[index];
        final downloaded = downloadedFiles[index];
        local.add(downloaded);
        originals[downloaded.path] = file;
      }
      if (!mounted) return;
      final edited = await Navigator.of(context).push<List<XFile>>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => PostImageEditor(images: local, initialIndex: index),
        ),
      );
      if (mounted && edited != null)
        setState(() {
          _images
            ..clear()
            ..addAll(edited.map((file) => originals[file.path] ?? file));
        });
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _editingImages = false);
    }
  }

  Future<void> _pickVideo() async {
    if (_editingImages || _saving || _rewriting) return;
    setState(() => _editingImages = true);
    _bodyFocus.unfocus();
    try {
      final file = await _picker.pickVideo(source: ImageSource.gallery);
      if (file == null) return;
      if (await file.length() > 15 * 1024 * 1024) {
        throw Exception('Choose a video smaller than 15 MB.');
      }
      if (mounted) {
        setState(() {
          _video = file;
          _error = '';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingError(error));
      }
    } finally {
      if (mounted) setState(() => _editingImages = false);
    }
  }

  Future<void> _rewrite() async {
    if (_rewriting || _saving) return;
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
          () => _error = 'Your draft changed. Tap Rewrite again to create a caption from the latest text.',
        );
        return;
      }
      setState(() {
        _body.text = result['content'] as String;
        _body.selection = TextSelection.collapsed(offset: _body.text.length);
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingError(error));
      }
    } finally {
      if (mounted) setState(() => _rewriting = false);
    }
  }

  Future<void> _post() async {
    if (_saving || _rewriting || _editingImages || !_hasContent) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final images = await _uploadPhotos();
      final video = await _uploadVideo();
      final payload = <String, dynamic>{
        'content': _body.text.trim(),
        'images': images,
        'video': video,
      };
      if (_editing) {
        final updated = widget.savePost != null
            ? await widget.savePost!(payload)
            : await PostsApi.instance.updatePost(
                '${widget.initialPost!['_id']}',
                content: _body.text.trim(),
                images: images,
                video: video,
              );
        RealtimeClient.instance.dispatchSettingsUpdate({'resource': 'posts'});
        if (!mounted) return;
        final editorRoute = ModalRoute.of(context);
        if (editorRoute == null || !editorRoute.isCurrent) return;
        _bodyFocus.unfocus();
        await _showEditConfirmation();
        if (mounted && editorRoute.isCurrent) {
          Navigator.of(context).pop(updated);
        }
        return;
      }
      await PostsApi.instance.request(
        '/api/user/posts',
        method: 'POST',
        body: {'content': _body.text.trim(), 'images': images, 'video': video},
      );
      RealtimeClient.instance.dispatchSettingsUpdate({'resource': 'posts'});
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        AppSnackBar(
          content: Text('Post shared!'),
          message: 'Your post is now on the feed.',
        ),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingError(error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showEditConfirmation() async {
    final navigator = Navigator.of(context);
    final dialog = DialogRoute<void>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (_) => const _PostEditedDialog(),
    );
    final dismissed = navigator.push(dialog);
    final autoDismiss = Timer(const Duration(seconds: 2), () {
      if (dialog.isCurrent) {
        navigator.pop();
      } else if (dialog.isActive) {
        navigator.removeRoute(dialog);
      }
    });
    _editConfirmationTimer = autoDismiss;
    try {
      await dismissed;
    } finally {
      autoDismiss.cancel();
      _editConfirmationTimer = null;
    }
  }

  Widget _originalPhotoPreview(String path) {
    const unavailable = SizedBox(
      width: 70,
      height: 70,
      child: Icon(Icons.broken_image_outlined),
    );
    return FutureBuilder<Uint8List?>(
      future: _originalPreviews.putIfAbsent(
        path,
        () => MediaCache.instance.ensure(path),
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            width: 70,
            height: 70,
            child: Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final bytes = snapshot.data;
        if (bytes == null) return unavailable;
        return Image.memory(
          bytes,
          width: 70,
          height: 70,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => unavailable,
        );
      },
    );
  }

  // Uploads the media now and asks the server to publish the post at the
  // chosen time; it stays visible only to its author until then.
  Future<void> _schedule() async {
    if (_saving || _rewriting || !_hasContent) return;
    final when = await showChatSchedulePicker(
      context,
      title: 'Schedule post',
      preview: _body.text.trim().isNotEmpty
          ? _body.text.trim()
          : _video != null
          ? 'Video post'
          : _images.length == 1
          ? 'Photo post'
          : '${_images.length} photos',
    );
    if (when == null || !mounted) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final images = await _uploadPhotos();
      final video = await _uploadVideo();
      await PostsApi.instance.schedulePost(
        content: _body.text.trim(),
        images: images,
        video: video,
        publishAt: when,
      );
      RealtimeClient.instance.dispatchSettingsUpdate({
        'resource': 'scheduled-posts',
      });
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        AppSnackBar(
          content: const Text('Post scheduled'),
          message:
              'Goes live ${chatScheduleLabel(when)}. Find it on your profile.',
        ),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _hasContent =>
      _body.text.trim().isNotEmpty || _images.isNotEmpty || _video != null;

  Widget _attachment(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback? onTap,
  ) => Expanded(
    child: CustomPaint(
      painter: _DashedBorder(),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFF7F7F9),
                child: Icon(icon, color: clubRed, size: 22),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: authMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _rewriting || _editingImages;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomGap = Theme.of(context).platform == TargetPlatform.iOS
        ? 12.0
        : 20.0;
    final author = '${widget.initialPost?['authorName'] ?? ''}'.trim();
    final name = author.isNotEmpty
        ? author
        : Session.name.trim().isEmpty
        ? 'Highlander'
        : Session.name.trim();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: ClubScaffold(
        resizeToAvoidBottomInset: false,
        scrollBehindHeader: false,
        backgroundColor: Colors.white,
        appBar: ClubHeader(
          title: _editing ? 'Edit Post' : 'Create Post',
          showSearch: false,
          showSupport: false,
          showNotifications: false,
          onBack: () {
            if (!busy) Navigator.of(context).maybePop();
          },
        ),
        body: ClubPageBody(
          child: SafeArea(
            top: false,
            maintainBottomViewPadding: true,
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxHeight < 420;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!compact)
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFF3DED1),
                                        width: 3,
                                      ),
                                    ),
                                    child: const UserAvatar(
                                      currentUser: true,
                                      radius: 19,
                                      backgroundColor: Color(0xFF8C238E),
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (!compact) const SizedBox(height: 18),
                            Flexible(
                              // Keep the input connection when keyboard insets
                              // hide the preceding profile row in compact mode.
                              key: const ValueKey('post-editor-slot'),
                              child: Container(
                                key: const ValueKey('post-editor-box'),
                                height: 172,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFFD9DEE8),
                                    width: 1.2,
                                  ),
                                  borderRadius: BorderRadius.circular(19),
                                ),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        key: ValueKey(
                                          _editing
                                              ? 'edit-post-body'
                                              : 'post-body',
                                        ),
                                        controller: _body,
                                        focusNode: _bodyFocus,
                                        enabled: !busy,
                                        onTap: () => _bodyFocus.requestFocus(),
                                        maxLength: 500,
                                        maxLines: null,
                                        expands: true,
                                        textAlignVertical:
                                            TextAlignVertical.top,
                                        onChanged: (_) => setState(() {}),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          height: 1.5,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'What is on your mind?',
                                          hintStyle: TextStyle(
                                            color: authMuted,
                                            fontSize: 16,
                                          ),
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
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        0,
                                        16,
                                        12,
                                      ),
                                      child: Row(
                                        children: [
                                          const Expanded(
                                            child: Text(
                                              'Share a moment. Let the Highland roar.',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: authMuted,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            key: ValueKey(
                                              _editing
                                                  ? 'edit-post-count'
                                                  : 'post-count',
                                            ),
                                            [
                                              _body.text.characters.length,
                                              500,
                                            ].join('/'),
                                            style: const TextStyle(
                                              color: authMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _attachment(
                                  'Add Images',
                                  'Up to 4',
                                  Icons.image_outlined,
                                  busy || _images.length == 4
                                      ? null
                                      : _pickImages,
                                ),
                                const SizedBox(width: 12),
                                _attachment(
                                  'Add Video',
                                  'Up to 1',
                                  Icons.smart_display_outlined,
                                  busy ? null : _pickVideo,
                                ),
                              ],
                            ),
                            if (_images.isNotEmpty && !compact)
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _images
                                      .map(
                                        (file) => Stack(
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: InkWell(
                                                key: ValueKey(
                                                  'post-edit-image-${_images.indexOf(file)}',
                                                ),
                                                onTap: busy
                                                    ? null
                                                    : () => _editSelectedImages(
                                                        _images.indexOf(file),
                                                      ),
                                                child:
                                                    _originalImages.contains(
                                                      file.path,
                                                    )
                                                    ? _originalPhotoPreview(file.path)
                                                    : Image.file(
                                                        File(file.path),
                                                        width: 70,
                                                        height: 70,
                                                        fit: BoxFit.cover,
                                                      ),
                                              ),
                                            ),
                                            Positioned(
                                              top: 0,
                                              right: 0,
                                              child: InkWell(
                                                key: ValueKey(
                                                  'post-remove-image-${_images.indexOf(file)}',
                                                ),
                                                onTap: busy
                                                    ? null
                                                    : () => setState(
                                                        () => _images.remove(
                                                          file,
                                                        ),
                                                      ),
                                                child: const CircleAvatar(
                                                  radius: 12,
                                                  backgroundColor: authRed,
                                                  child: Icon(
                                                    Icons.close,
                                                    size: 16,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            if (_video != null) ...[
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Selected video',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ),
                                  IconButton(
                                    key: const ValueKey('post-remove-video'),
                                    tooltip: 'Remove video',
                                    onPressed: busy
                                        ? null
                                        : () => setState(() => _video = null),
                                    icon: const Icon(
                                      Icons.close,
                                      color: authRed,
                                    ),
                                  ),
                                ],
                              ),
                              if (!compact)
                                Flexible(
                                  child: PostVideo(
                                    key: ValueKey(_video!.path),
                                    source: _video!.path,
                                    local: _video!.path != _originalVideo,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Visibility(
                  visible: !keyboardOpen,
                  // Reserve the footer's space so the caption and media stay
                  // in place while the keyboard covers the bottom of the page.
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(22, 8, 22, bottomGap),
                    child: Column(
                      children: [
                        if (_error.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              _error,
                              key: ValueKey(
                                _editing ? 'edit-post-error' : 'post-error',
                              ),
                              style: const TextStyle(
                                color: authRed,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: ValueKey(
                                  _editing
                                      ? 'edit-post-rewrite'
                                      : 'post-rewrite',
                                ),
                                style: OutlinedButton.styleFrom(
                                  disabledForegroundColor: authRed,
                                  foregroundColor: authRed,
                                  side: const BorderSide(
                                    color: Color(0xFFE8C3BF),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(0, 52),
                                ),
                                onPressed: busy || _body.text.trim().isEmpty
                                    ? null
                                    : _rewrite,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome_outlined,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _rewriting
                                                ? 'Writing...'
                                                : 'Rewrite',
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                          const Text(
                                            'Football fan caption',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: authMuted,
                                            ),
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
                                key: ValueKey(
                                  _editing ? 'edit-post-save' : 'post-submit',
                                ),
                                style: FilledButton.styleFrom(
                                  disabledBackgroundColor: authRed,
                                  disabledForegroundColor: Colors.white,
                                  backgroundColor: authRed,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(0, 52),
                                ),
                                onPressed:
                                    busy ||
                                        _editingImages ||
                                        (_editing && !_changed) ||
                                        (_body.text.trim().isEmpty &&
                                            _images.isEmpty &&
                                            _video == null)
                                    ? null
                                    : _post,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.send_outlined, size: 18),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _saving
                                            ? (_editing
                                                  ? 'Saving...'
                                                  : 'Posting...')
                                            : _editing
                                            ? 'Save Changes'
                                            : 'Submit Post',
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
                        ),
                        if (!_editing) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              key: const ValueKey('post-schedule'),
                              style: TextButton.styleFrom(
                                foregroundColor: authRed,
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              onPressed: busy || !_hasContent
                                  ? null
                                  : _schedule,
                              icon: const Icon(
                                Icons.schedule_send_outlined,
                                size: 18,
                              ),
                              label: const Text('Schedule post'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PostEditedDialog extends StatelessWidget {
  const _PostEditedDialog();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Dialog(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_rounded, size: 50, color: colors.primary),
              const SizedBox(height: 12),
              Text(
                'Edited!',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Post edited successfully!',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final paint = Paint()
      ..color = const Color(0xFFD9DEE8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 10) {
        canvas.drawPath(metric.extractPath(start, start + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}
