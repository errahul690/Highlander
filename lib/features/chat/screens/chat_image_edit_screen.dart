import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:Highlanders/core/theme/theme.dart';

/// What the user chose in [ChatImageEditScreen]: clockwise quarter turns and
/// a crop box in 0–1 fractions of the turned photo.
class ChatImageEdit {
  const ChatImageEdit({this.turns = 0, this.crop = full});

  static const Rect full = Rect.fromLTRB(0, 0, 1, 1);

  final int turns;
  final Rect crop;

  bool get isOriginal => turns % 4 == 0 && crop == full;

  /// Turning the photo 90° anticlockwise carries the crop box along with it.
  ChatImageEdit turnedAnticlockwise() => ChatImageEdit(
    turns: (turns + 3) % 4,
    crop: Rect.fromLTRB(crop.top, 1 - crop.right, crop.bottom, 1 - crop.left),
  );

  Map<String, dynamic> toArguments(String path) => {
    'path': path,
    'turns': turns % 4,
    'left': crop.left,
    'top': crop.top,
    'right': crop.right,
    'bottom': crop.bottom,
  };
}

/// Crop and rotate one photo before it is sent, WhatsApp style.
class ChatImageEditScreen extends StatefulWidget {
  const ChatImageEditScreen({
    super.key,
    required this.path,
    this.initial = const ChatImageEdit(),
    this.useAppTheme = false,
  });

  final String path;
  final ChatImageEdit initial;
  final bool useAppTheme;

  @override
  State<ChatImageEditScreen> createState() => _ChatImageEditScreenState();
}

enum _Drag { move, topLeft, topRight, bottomLeft, bottomRight, none }

class _ChatImageEditScreenState extends State<ChatImageEditScreen> {
  static const _minSide = .1;
  static const _handleReach = 32.0;

  late ChatImageEdit _edit = widget.initial;
  Size? _imageSize;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    if (mounted) {
      setState(
        () => _imageSize = Size(
          info.image.width.toDouble(),
          info.image.height.toDouble(),
        ),
      );
    }
  });
  _Drag _drag = _Drag.none;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream?.removeListener(_listener);
    _stream = FileImage(
      File(widget.path),
    ).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  /// Where the turned photo sits inside [box], fitted whole.
  Rect _photoRect(Size box) {
    final image = _imageSize!;
    final turned = _edit.turns.isOdd ? image.flipped : image;
    final scale = math.min(
      box.width / turned.width,
      box.height / turned.height,
    );
    final size = turned * scale;
    return Offset(
          (box.width - size.width) / 2,
          (box.height - size.height) / 2,
        ) &
        size;
  }

  Rect _cropOn(Rect photo) => Rect.fromLTRB(
    photo.left + _edit.crop.left * photo.width,
    photo.top + _edit.crop.top * photo.height,
    photo.left + _edit.crop.right * photo.width,
    photo.top + _edit.crop.bottom * photo.height,
  );

  void _start(Offset point, Rect photo) {
    final crop = _cropOn(photo);
    bool near(Offset corner) => (corner - point).distance <= _handleReach;
    _drag = near(crop.topLeft)
        ? _Drag.topLeft
        : near(crop.topRight)
        ? _Drag.topRight
        : near(crop.bottomLeft)
        ? _Drag.bottomLeft
        : near(crop.bottomRight)
        ? _Drag.bottomRight
        : crop.contains(point)
        ? _Drag.move
        : _Drag.none;
  }

  void _update(Offset delta, Rect photo) {
    if (_drag == _Drag.none) return;
    final dx = delta.dx / photo.width, dy = delta.dy / photo.height;
    var r = _edit.crop;
    switch (_drag) {
      case _Drag.move:
        final x = dx.clamp(-r.left, 1 - r.right);
        final y = dy.clamp(-r.top, 1 - r.bottom);
        r = r.shift(Offset(x, y));
      case _Drag.topLeft:
        r = Rect.fromLTRB(
          (r.left + dx).clamp(0, r.right - _minSide),
          (r.top + dy).clamp(0, r.bottom - _minSide),
          r.right,
          r.bottom,
        );
      case _Drag.topRight:
        r = Rect.fromLTRB(
          r.left,
          (r.top + dy).clamp(0, r.bottom - _minSide),
          (r.right + dx).clamp(r.left + _minSide, 1),
          r.bottom,
        );
      case _Drag.bottomLeft:
        r = Rect.fromLTRB(
          (r.left + dx).clamp(0, r.right - _minSide),
          r.top,
          r.right,
          (r.bottom + dy).clamp(r.top + _minSide, 1),
        );
      case _Drag.bottomRight:
        r = Rect.fromLTRB(
          r.left,
          r.top,
          (r.right + dx).clamp(r.left + _minSide, 1),
          (r.bottom + dy).clamp(r.top + _minSide, 1),
        );
      case _Drag.none:
        return;
    }
    setState(() => _edit = ChatImageEdit(turns: _edit.turns, crop: r));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('chat-image-edit'),
    backgroundColor: widget.useAppTheme ? clubCloud : Colors.black,
    appBar: AppBar(
      backgroundColor: widget.useAppTheme ? Colors.white : Colors.black,
      foregroundColor: widget.useAppTheme ? clubInk : Colors.white,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        tooltip: 'Cancel',
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        TextButton(
          onPressed: _edit.isOriginal
              ? null
              : () => setState(() => _edit = const ChatImageEdit()),
          style: TextButton.styleFrom(
            foregroundColor: widget.useAppTheme ? clubRed : Colors.white,
          ),
          child: const Text('Reset'),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _imageSize == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final photo = _photoRect(constraints.biggest);
                        final crop = _cropOn(photo);
                        return GestureDetector(
                          onPanStart: (d) => _start(d.localPosition, photo),
                          onPanUpdate: (d) => _update(d.delta, photo),
                          onPanEnd: (_) => _drag = _Drag.none,
                          child: Stack(
                            children: [
                              Positioned.fromRect(
                                rect: photo,
                                child: RotatedBox(
                                  quarterTurns: _edit.turns,
                                  child: Image.file(
                                    File(widget.path),
                                    fit: BoxFit.fill,
                                    filterQuality: FilterQuality.medium,
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(painter: _CropPainter(crop)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('chat-image-edit-rotate'),
                  tooltip: 'Rotate',
                  color: widget.useAppTheme ? clubRed : Colors.white,
                  iconSize: 28,
                  onPressed: () =>
                      setState(() => _edit = _edit.turnedAnticlockwise()),
                  icon: const Icon(Icons.rotate_90_degrees_ccw),
                ),
                const Spacer(),
                FilledButton(
                  style: widget.useAppTheme
                      ? authButtonStyle().copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size(100, 48),
                          ),
                        )
                      : null,
                  key: const ValueKey('chat-image-edit-done'),
                  onPressed: () => Navigator.pop(context, _edit),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.crop);
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(crop);
    canvas.drawPath(shade, Paint()..color = const Color(0x99000000));
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(crop, line);
    final grid = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = crop.left + crop.width * i / 3;
      final y = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), grid);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), grid);
    }
    final corner = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.square;
    const arm = 18.0;
    for (final (point, sx, sy) in [
      (crop.topLeft, 1.0, 1.0),
      (crop.topRight, -1.0, 1.0),
      (crop.bottomLeft, 1.0, -1.0),
      (crop.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(point, point + Offset(arm * sx, 0), corner);
      canvas.drawLine(point, point + Offset(0, arm * sy), corner);
    }
  }

  @override
  bool shouldRepaint(_CropPainter oldDelegate) => oldDelegate.crop != crop;
}
