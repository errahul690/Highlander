import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/features/chat/data/chat_media_draft.dart';
import 'package:Highlanders/features/chat/screens/chat_image_edit_screen.dart';

class ChatMediaPreviewScreen extends StatefulWidget {
  const ChatMediaPreviewScreen({
    super.key,
    required this.items,
    required this.recipient,
    required this.upload,
    required this.deliver,
    required this.addMedia,
    this.initialCaption = '',
  });

  final List<Map<String, dynamic>> items;
  final String recipient, initialCaption;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) upload;
  final Future<void> Function(Map<String, dynamic>, String) deliver;
  final Future<List<Map<String, dynamic>>> Function(int limit) addMedia;

  @override
  State<ChatMediaPreviewScreen> createState() => _ChatMediaPreviewScreenState();
}

class _ChatMediaPreviewScreenState extends State<ChatMediaPreviewScreen> {
  late final _queue = ChatMediaSendQueue(
    widget.items,
    caption: widget.initialCaption,
  );
  final _pages = PageController();
  late final _caption = TextEditingController(text: widget.initialCaption);
  int _index = 0;
  static const _platform = MethodChannel('highlanders/app_links');
  bool _busy = false, _adding = false, _rotating = false;
  String? _error;

  ChatMediaDraft get _current => _queue.items[_index];

  @override
  void dispose() {
    _pages.dispose();
    _caption.dispose();
    super.dispose();
  }

  void _pageChanged(int index) {
    setState(() {
      _index = index;
      _caption.text = _current.caption;
    });
  }

  void _close() {
    if (!_busy && !_adding) Navigator.pop(context, _queue.sentCount > 0);
  }

  void _remove() {
    if (_busy || _current.sent) return;
    if (_queue.items.length == 1) {
      _close();
      return;
    }
    setState(() {
      _queue.items.removeAt(_index);
      _index = _index.clamp(0, _queue.items.length - 1);
      _caption.text = _current.caption;
    });
    if (_queue.remaining == 0) {
      _close();
      return;
    }
    _pages.jumpToPage(_index);
  }

  bool get _canRotate {
    final type = '${_current.picked['type'] ?? ''}';
    return type.startsWith('image/') && type != 'image/gif' && !_current.sent;
  }

  /// The edit already applied to the current photo (none for a fresh pick).
  ChatImageEdit get _currentEdit =>
      _current.picked['edit'] as ChatImageEdit? ?? const ChatImageEdit();

  /// Quick 90° anticlockwise turn, like WhatsApp; keeps any crop.
  Future<void> _rotate() => _applyEdit(_currentEdit.turnedAnticlockwise());

  Future<void> _crop() async {
    if (_busy || _adding || _rotating || !_canRotate) return;
    final original = _current.picked['original'] as Map?;
    final edit = await Navigator.of(context).push<ChatImageEdit>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ChatImageEditScreen(
          path: '${(original ?? _current.picked)['path']}',
          initial: _currentEdit,
        ),
      ),
    );
    if (edit != null && mounted) await _applyEdit(edit);
  }

  /// Every edit is made from the original file, so turning and cropping
  /// repeatedly never loses quality, and resetting gives the original back.
  Future<void> _applyEdit(ChatImageEdit edit) async {
    if (_busy || _adding || _rotating || !_canRotate) return;
    final draft = _current;
    final picked = draft.picked;
    final original = Map<String, dynamic>.from(
      picked['original'] as Map? ?? picked,
    )..removeWhere((key, _) => key == 'original' || key == 'edit');
    setState(() {
      _rotating = true;
      _error = null;
    });
    try {
      final edited = edit.isOriginal
          ? original
          : await _platform.invokeMapMethod<String, dynamic>(
              'editChatImage',
              edit.toArguments('${original['path']}'),
            );
      if (!mounted) return;
      if (edited == null) throw Exception('Could not edit this photo.');
      setState(() {
        picked
          ..clear()
          ..addAll(original)
          ..addAll(edited);
        if (!edit.isOriginal) {
          picked['original'] = original;
          picked['edit'] = edit;
        }
        draft.uploaded = null;
      });
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _error = 'Photo editing needs the latest app build. Rebuild and install the app.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _rotating = false);
    }
  }

  Future<void> _add() async {
    if (_busy || _adding) return;
    setState(() => _adding = true);
    try {
      final added = await widget.addMedia(30 - _queue.items.length);
      if (!mounted) return;
      setState(() {
        final paths = _queue.items.map((item) => item.picked['path']).toSet();
        for (final item in added) {
          if (_queue.items.length >= 30) break;
          if (paths.add(item['path'])) _queue.items.add(ChatMediaDraft(item));
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _send() async {
    if (_busy || _adding || _queue.remaining == 0) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _queue.send(
        upload: widget.upload,
        deliver: widget.deliver,
        onProgress: () {
          if (mounted) setState(() {});
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_adding,
    child: Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(primary: Color(0xFFE04B7B)),
      ),
      child: Scaffold(
        key: const ValueKey('chat-media-preview'),
        backgroundColor: const Color(0xFF080D11),
        appBar: AppBar(
          backgroundColor: const Color(0xFF080D11),
          foregroundColor: Colors.white,
          leading: IconButton(
            tooltip: 'Close preview',
            onPressed: _busy || _adding ? null : _close,
            icon: const Icon(Icons.close),
          ),
          title: Text(
            '${_index + 1} / ${_queue.items.length}',
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            if (_canRotate)
              IconButton(
                key: const ValueKey('chat-preview-rotate'),
                tooltip: 'Rotate photo',
                onPressed: _busy || _adding || _rotating ? null : _rotate,
                icon: _rotating
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.rotate_90_degrees_ccw),
              ),
            if (_canRotate)
              IconButton(
                key: const ValueKey('chat-preview-crop'),
                tooltip: 'Crop and rotate',
                onPressed: _busy || _adding || _rotating ? null : _crop,
                icon: const Icon(Icons.crop_rotate),
              ),
            IconButton(
              key: const ValueKey('chat-preview-remove'),
              tooltip: 'Remove photo',
              onPressed: _busy || _adding || _current.sent ? null : _remove,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _queue.items.length,
                  onPageChanged: _pageChanged,
                  physics: _busy || _adding
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemBuilder: (context, index) {
                    final picked = _queue.items[index].picked;
                    if ('${picked['type']}'.startsWith('video/')) {
                      return _LocalVideoPreview(
                        key: ValueKey(picked['path']),
                        path: '${picked['path']}',
                        active: index == _index && !_busy && !_adding,
                      );
                    }
                    return InteractiveViewer(
                      key: ValueKey('chat-preview-photo-$index'),
                      minScale: 1,
                      maxScale: 4,
                      child: Center(
                        child: Image.file(
                          File('${picked['path']}'),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined, size: 64),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(
                height: 76,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  itemCount: _queue.items.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _queue.items.length) {
                      return IconButton(
                        key: const ValueKey('chat-preview-add'),
                        tooltip: 'Add photos',
                        onPressed: _busy || _adding || _queue.items.length >= 30
                            ? null
                            : _add,
                        icon: _adding
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.add_photo_alternate_outlined),
                      );
                    }
                    final item = _queue.items[index];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        key: ValueKey('chat-preview-thumb-$index'),
                        onTap: _busy || _adding
                            ? null
                            : () => _pages.jumpToPage(index),
                        child: Container(
                          width: 62,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: index == _index
                                  ? Colors.white
                                  : Colors.transparent,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              '${item.picked['type']}'.startsWith('video/')
                                  ? const ColoredBox(
                                      color: Color(0xFF263038),
                                      child: Icon(Icons.videocam_outlined),
                                    )
                                  : Image.file(
                                      File('${item.picked['path']}'),
                                      fit: BoxFit.cover,
                                      cacheWidth: 160,
                                      errorBuilder: (_, _, _) =>
                                          const Icon(Icons.image_outlined),
                                    ),
                              if (item.sent)
                                const ColoredBox(
                                  color: Color(0x88000000),
                                  child: Icon(
                                    Icons.check_circle,
                                    color: Colors.greenAccent,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: TextField(
                  key: const ValueKey('chat-preview-caption'),
                  controller: _caption,
                  enabled: !_busy && !_adding && !_current.sent,
                  onChanged: (text) => _current.caption = text,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 10000,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: _current.sent ? 'Sent' : 'Add a caption…',
                    counterText: '',
                    filled: true,
                    fillColor: const Color(0xFF1A242C),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  child: Text(
                    _error!,
                    key: const ValueKey('chat-preview-error'),
                    style: const TextStyle(color: Color(0xFFFFADB9)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _busy
                            ? 'Sending ${(_queue.sentCount + 1).clamp(1, _queue.items.length)} of ${_queue.items.length}…'
                            : widget.recipient,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      key: const ValueKey('chat-preview-send'),
                      onPressed: _busy || _adding ? null : _send,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _error == null
                            ? 'Send (${_queue.remaining})'
                            : 'Retry (${_queue.remaining})',
                      ),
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
}

class _LocalVideoPreview extends StatefulWidget {
  const _LocalVideoPreview({
    super.key,
    required this.path,
    required this.active,
  });
  final String path;
  final bool active;
  @override
  State<_LocalVideoPreview> createState() => _LocalVideoPreviewState();
}

class _LocalVideoPreviewState extends State<_LocalVideoPreview>
    with WidgetsBindingObserver {
  late final _controller = VideoPlayerController.file(File(widget.path));
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _controller.pause();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant _LocalVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) _controller.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed)
      return const Center(child: Text('Could not preview this video.'));
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) => value.isInitialized
          ? Center(
              child: AspectRatio(
                aspectRatio: value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_controller),
                    IconButton.filledTonal(
                      tooltip: value.isPlaying ? 'Pause video' : 'Play video',
                      onPressed: widget.active
                          ? () {
                              value.isPlaying
                                  ? _controller.pause()
                                  : _controller.play();
                            }
                          : null,
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: VideoProgressIndicator(
                        _controller,
                        allowScrubbing: widget.active,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
