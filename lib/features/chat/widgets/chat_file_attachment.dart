import 'package:Highlanders/shared/widgets/app_snack_bar.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'package:Highlanders/features/chat/data/chat_file_cache.dart';
import 'package:Highlanders/features/chat/widgets/chat_media_image.dart';
import 'package:Highlanders/features/chat/data/chat_media_metadata.dart';
import 'package:Highlanders/core/media/media_auto_download.dart';
import 'package:Highlanders/core/theme/theme.dart';

class ChatFileAttachment extends StatefulWidget {
  const ChatFileAttachment({
    super.key,
    required this.url,
    required this.name,
    required this.mime,
    this.thumbnail = '',
    this.preview = '',
    this.mediaWidth,
    this.mediaHeight,
  });
  final String url, name, mime;
  final String thumbnail, preview;
  final double? mediaWidth, mediaHeight;
  @override
  State<ChatFileAttachment> createState() => _ChatFileAttachmentState();
}

class _ChatFileAttachmentState extends State<ChatFileAttachment> {
  static const _channel = MethodChannel('highlanders/app_links');
  late final _preferences = MediaAutoDownload.instance;
  File? _file;
  bool _busy = false, _failed = false, _autoTried = false, _checking = true;
  int _version = 0;
  AudioPlayer? _audioPlayer;
  bool get _video => widget.mime.startsWith('video/');
  bool get _audio => widget.mime.startsWith('audio/');
  @override
  void initState() {
    super.initState();
    _preferences.addListener(_changed);
    unawaited(_preferences.restore());
    _resolve();
  }

  @override
  void dispose() {
    _preferences.removeListener(_changed);
    _audioPlayer?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ChatFileAttachment old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.name != widget.name) _resolve();
  }

  Future<void> _resolve() async {
    final version = ++_version;
    if (_audioPlayer != null) {
      await _audioPlayer!.dispose();
      _audioPlayer = null;
    }
    _file = null;
    _checking = true;
    _autoTried = false;
    _busy = false;
    _failed = false;
    final file = await ChatFileCache.instance.cached(widget.url, widget.name);
    if (!mounted || version != _version) return;
    setState(() {
      if (file != null && _file == null) _file = file;
      _checking = false;
    });
    _maybeAuto();
  }

  void _changed() {
    _autoTried = false;
    _maybeAuto();
  }

  void _maybeAuto() {
    if (mounted &&
        !_busy &&
        !_checking &&
        _file == null &&
        !_autoTried &&
        _preferences.allows(widget.mime)) {
      _autoTried = true;
      unawaited(_download());
    }
  }

  Future<void> _download() async {
    if (_busy) return;
    final version = _version;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final file = await ChatFileCache.instance.download(widget.url, widget.name);
    if (!mounted || version != _version) return;
    setState(() {
      _file = file;
      _busy = false;
      _failed = file == null;
    });
  }

  Future<void> _tap() async {
    if (_busy) return;
    if (_file == null) {
      await _download();
      return;
    }
    try {
      await _channel.invokeMethod('openChatFile', {
        'path': _file!.path,
        'mime': widget.mime,
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text('Could not open this file on your device.'),
          ),
        );
      }
    }
  }

  Future<void> _toggleAudio() async {
    if (_busy) return;
    if (_file == null) {
      await _download();
      if (_file == null) return;
    }
    try {
      final player = _audioPlayer ??= AudioPlayer();
      if (player.processingState == ProcessingState.idle) {
        await player.setFilePath(_file!.path);
      }
      if (player.playing) {
        await player.pause();
      } else {
        await player.play();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text('Could not play this audio file.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_audio) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: Colors.white.withValues(alpha: .72),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _toggleAudio,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 230),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: authRed,
                    ),
                    alignment: Alignment.center,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : StreamBuilder<PlayerState>(
                            stream: _audioPlayer?.playerStateStream,
                            builder: (context, snapshot) {
                              final playing = snapshot.data?.playing == true;
                              return Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 26,
                              );
                            },
                          ),
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        StreamBuilder<Duration>(
                          stream: _audioPlayer?.positionStream,
                          builder: (context, snapshot) {
                            final position = snapshot.data ?? Duration.zero;
                            final duration =
                                _audioPlayer?.duration ?? Duration.zero;
                            final label = duration.inMilliseconds > 0
                                ? '${position.inSeconds}s / ${duration.inSeconds}s'
                                : (_file == null
                                      ? 'Tap to download'
                                      : 'Ready to play');
                            return Text(
                              label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: authMuted,
                              ),
                            );
                          },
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
    if (_video &&
        (widget.thumbnail.isNotEmpty ||
            widget.preview.isNotEmpty ||
            chatMediaAspectRatio(widget.mediaWidth, widget.mediaHeight) !=
                null)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Material(
            color: Colors.black,
            child: InkWell(
              onTap: _tap,
              child: SizedBox(
                width: 230,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ChatMediaImage(
                      url: widget.url,
                      thumbnail: widget.thumbnail,
                      preview: widget.preview,
                      mediaWidth: widget.mediaWidth,
                      mediaHeight: widget.mediaHeight,
                      blurPreview: _file == null,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xD92B2227),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_busy)
                            const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          else
                            Icon(
                              _file != null
                                  ? Icons.play_arrow_rounded
                                  : _failed
                                  ? Icons.refresh
                                  : Icons.download_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          const SizedBox(width: 6),
                          Text(
                            _busy
                                ? 'Downloading…'
                                : _file != null
                                ? 'Play video'
                                : _failed
                                ? 'Retry'
                                : 'Download',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 10,
                      bottom: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.videocam_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Video',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.white.withValues(alpha: .65),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: _tap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 230),
            padding: const EdgeInsets.all(10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _video
                      ? Icons.video_file_outlined
                      : Icons.insert_drive_file_outlined,
                  size: 24,
                  color: authRed,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        _busy
                            ? 'Downloading…'
                            : _file != null
                            ? 'Tap to open'
                            : _failed
                            ? 'Retry download'
                            : 'Download',
                        style: const TextStyle(fontSize: 11, color: authMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (_busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: authRed,
                    ),
                  )
                else
                  Icon(
                    _file != null
                        ? (_video
                              ? Icons.play_circle_outline
                              : Icons.open_in_new)
                        : Icons.download_rounded,
                    size: 20,
                    color: authRed,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
