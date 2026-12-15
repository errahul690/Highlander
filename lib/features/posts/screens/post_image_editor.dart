import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/core/theme/app_motion.dart';
import 'package:Highlanders/features/chat/screens/chat_image_edit_screen.dart';

class _Label {
  const _Label(
    this.text,
    this.position,
    this.color, {
    this.scale = 1,
    this.fontFamily = clubFontFamily,
    this.bold = true,
    this.italic = false,
    this.isSticker = false,
  });
  final String text;
  final Offset position;
  final Color color;
  final double scale;
  final String fontFamily;
  final bool bold;
  final bool italic;
  final bool isSticker;
  _Label transformed(Offset point, double size) => _Label(
    text,
    point,
    color,
    scale: size,
    fontFamily: fontFamily,
    bold: bold,
    italic: italic,
    isSticker: isSticker,
  );
}

class _Photo {
  const _Photo(this.file, [this.labels = const []]);
  final XFile file;
  final List<_Label> labels;
}

/// Edits stay in temporary files until Create Post is submitted.
class PostImageEditor extends StatefulWidget {
  const PostImageEditor({
    super.key,
    required this.images,
    this.initialIndex = 0,
  });
  final List<XFile> images;
  final int initialIndex;
  @override
  State<PostImageEditor> createState() => _PostImageEditorState();
}

class _PostImageEditorState extends State<PostImageEditor> {
  static const _accent = clubRed;
  late List<_Photo> _photos = widget.images
      .map((file) => _Photo(file))
      .toList();
  late final List<List<_Photo>> _history = [_photos];
  int _step = 0;
  late int _index = widget.initialIndex.clamp(
    0,
    math.max(0, _photos.length - 1),
  );
  int? _selectedLabel;
  int? _gestureLabel;
  double _gestureScale = 1;
  bool _gestureChanged = false;
  bool _busy = false;
  String? _error;

  void _record(List<_Photo> photos, {int? selectedLabel}) {
    setState(() {
      _history.removeRange(_step + 1, _history.length);
      _history.add(photos);
      if (_history.length > 50) _history.removeAt(0);
      _step = _history.length - 1;
      _photos = photos;
      _index = _index.clamp(0, math.max(0, photos.length - 1));
      _selectedLabel = selectedLabel;
    });
  }

  void _replace(_Photo photo, {int? selectedLabel}) =>
      _record([..._photos]..[_index] = photo, selectedLabel: selectedLabel);

  void _restore(int step) => setState(() {
    _step = step;
    _photos = _history[step];
    _index = _index.clamp(0, math.max(0, _photos.length - 1));
    _selectedLabel = null;
  });

  void _delete() {
    if (_selectedLabel case final int label) {
      final photo = _photos[_index];
      _replace(_Photo(photo.file, [...photo.labels]..removeAt(label)));
    }
  }

  Future<void> _text() async {
    final editIndex =
        _selectedLabel != null &&
            !_photos[_index].labels[_selectedLabel!].isSticker
        ? _selectedLabel
        : null;
    final original = editIndex == null
        ? null
        : _photos[_index].labels[editIndex];
    var text = original?.text ?? '';
    var color = original?.color ?? clubInk;
    var font = original?.fontFamily ?? clubFontFamily;
    var bold = original?.bold ?? true;
    var italic = original?.italic ?? false;
    final fonts = <String, String>{
      clubFontFamily: 'Classic',
      Platform.isIOS ? 'Georgia' : 'serif': 'Serif',
      Platform.isIOS ? 'Menlo' : 'monospace': 'Mono',
    };
    const line = Color(0xFFE1E2E8);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final result = await showGeneralDialog<_Label>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: .38),
      transitionDuration: reducedMotion ? Duration.zero : appMotionDuration,
      transitionBuilder: (context, animation, secondary, child) {
        if (reducedMotion) return child;
        final eased = animation.drive(CurveTween(curve: appMotionCurve));
        return FadeTransition(
          opacity: eased,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, .025),
              end: Offset.zero,
            ).animate(eased),
            child: child,
          ),
        );
      },
      pageBuilder: (dialog, animation, secondary) => SafeArea(
        child: StatefulBuilder(
          builder: (context, update) {
            Widget styleButton(
              String tooltip,
              IconData icon,
              bool selected,
              VoidCallback toggle,
            ) => Tooltip(
              message: tooltip,
              child: SizedBox(
                width: 42,
                height: 42,
                child: IconButton(
                  isSelected: selected,
                  onPressed: toggle,
                  style: IconButton.styleFrom(
                    foregroundColor: selected ? Colors.white : clubInk,
                    backgroundColor: selected ? _accent : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: selected ? _accent : line),
                    ),
                  ),
                  icon: Icon(icon, size: 20),
                ),
              ),
            );
            return Dialog(
              insetAnimationDuration: reducedMotion
                  ? Duration.zero
                  : appMotionDuration,
              insetAnimationCurve: appMotionCurve,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: line)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              original == null ? 'Add text' : 'Edit text',
                              style: const TextStyle(
                                color: clubInk,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.pop(dialog),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: authMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'TEXT',
                                  style: TextStyle(
                                    color: authMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: .8,
                                  ),
                                ),
                                Text(
                                  '${text.characters.length} / 120',
                                  style: const TextStyle(
                                    color: authMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              initialValue: text,
                              onChanged: (value) => update(() => text = value),
                              autofocus: false,
                              maxLength: 120,
                              minLines: 2,
                              maxLines: 3,
                              cursorColor: _accent,
                              style: TextStyle(
                                color: clubInk,
                                fontSize: 17,
                                fontFamily: font,
                                fontWeight: bold
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                fontStyle: italic
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Write on your photo',
                                counterText: '',
                                filled: false,
                                contentPadding: const EdgeInsets.all(14),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: line),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: line),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: _accent,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'FONT AND STYLE',
                              style: TextStyle(
                                color: authMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            LayoutBuilder(
                              builder: (context, bounds) {
                                final fontTabs = Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F3F6),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: fonts.entries
                                        .map(
                                          (entry) => Expanded(
                                            child: TextButton(
                                              onPressed: () => update(
                                                () => font = entry.key,
                                              ),
                                              style: TextButton.styleFrom(
                                                foregroundColor: clubInk,
                                                backgroundColor:
                                                    font == entry.key
                                                    ? Colors.white
                                                    : Colors.transparent,
                                                minimumSize: const Size(0, 36),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 2,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  side: BorderSide(
                                                    color: font == entry.key
                                                        ? line
                                                        : Colors.transparent,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                entry.value,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontFamily: entry.key,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                );
                                final styles = Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    styleButton(
                                      'Bold',
                                      Icons.format_bold,
                                      bold,
                                      () => update(() => bold = !bold),
                                    ),
                                    const SizedBox(width: 6),
                                    styleButton(
                                      'Italic',
                                      Icons.format_italic,
                                      italic,
                                      () => update(() => italic = !italic),
                                    ),
                                  ],
                                );
                                if (bounds.maxWidth < 280)
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      fontTabs,
                                      const SizedBox(height: 8),
                                      styles,
                                    ],
                                  );
                                return Row(
                                  children: [
                                    Expanded(child: fontTabs),
                                    const SizedBox(width: 8),
                                    styles,
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'COLOUR',
                              style: TextStyle(
                                color: authMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .8,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children:
                                  [
                                        clubInk,
                                        Colors.white,
                                        const Color(0xFFC83B33),
                                        const Color(0xFFF0CE43),
                                        const Color(0xFF4B9E58),
                                        const Color(0xFF4D61DD),
                                      ]
                                      .map(
                                        (value) => Semantics(
                                          selected: color == value,
                                          child: InkWell(
                                            customBorder: const CircleBorder(),
                                            onTap: () =>
                                                update(() => color = value),
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              padding: const EdgeInsets.all(3),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: color == value
                                                      ? _accent
                                                      : Colors.transparent,
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: value,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: line,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFAFAFC),
                        border: Border(top: BorderSide(color: line)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialog),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: clubInk,
                                side: const BorderSide(color: line),
                                minimumSize: const Size(0, 46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              key: const ValueKey('photo-text-save'),
                              onPressed: text.trim().isEmpty
                                  ? null
                                  : () => Navigator.pop(
                                      dialog,
                                      _Label(
                                        text.trim(),
                                        original?.position ??
                                            const Offset(.5, .5),
                                        color,
                                        scale: original?.scale ?? 1,
                                        fontFamily: font,
                                        bold: bold,
                                        italic: italic,
                                      ),
                                    ),
                              style: authButtonStyle().copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                  Size(0, 46),
                                ),
                                shape: WidgetStatePropertyAll(
                                  RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              child: Text(
                                original == null ? 'Add text' : 'Save text',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (!mounted || result == null) return;
    final photo = _photos[_index];
    _replace(
      _Photo(
        photo.file,
        editIndex == null
            ? [...photo.labels, result]
            : ([...photo.labels]..[editIndex] = result),
      ),
      selectedLabel: editIndex ?? photo.labels.length,
    );
  }

  Future<void> _sticker() async {
    final sticker = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children:
                [
                      '⚽',
                      '🏆',
                      '🔥',
                      '❤️',
                      '👏',
                      '💪',
                      '🎉',
                      '⭐',
                      '😍',
                      '🙌',
                      '🥅',
                      '🥇',
                    ]
                    .map(
                      (item) => InkWell(
                        onTap: () => Navigator.pop(sheet, item),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            item,
                            style: const TextStyle(fontSize: 32),
                          ),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
      ),
    );
    if (!mounted || sticker == null) return;
    final photo = _photos[_index];
    _replace(
      _Photo(photo.file, [
        ...photo.labels,
        _Label(sticker, const Offset(.5, .5), Colors.white, isSticker: true),
      ]),
      selectedLabel: photo.labels.length,
    );
  }

  Future<ui.Image> _decode(XFile file) async {
    final bytes = await file.readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final scale = math.min(
      1.0,
      2560 / math.max(descriptor.width, descriptor.height),
    );
    try {
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * scale).round()),
        targetHeight: math.max(1, (descriptor.height * scale).round()),
      );
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  TextPainter _paintLabel(_Label label, double width) => TextPainter(
    text: TextSpan(
      text: label.text,
      style: TextStyle(
        color: label.color,
        fontFamily: label.fontFamily,
        fontSize: width * .07 * label.scale,
        fontWeight: label.bold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: label.italic ? FontStyle.italic : FontStyle.normal,
        shadows: const [
          Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(1, 1)),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout(maxWidth: width * .9);

  Future<XFile> _write(ui.Image image) async {
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Could not save photo');
      final folder = Directory('${Directory.systemTemp.path}/post-edits');
      await folder.create(recursive: true);
      final file = File(
        '${folder.path}/${DateTime.now().microsecondsSinceEpoch}-${_index}.png',
      );
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      if (await file.length() > 15 * 1024 * 1024)
        throw StateError('Edited photo is too large. Choose a smaller photo.');
      return XFile(file.path, mimeType: 'image/png');
    } finally {
      image.dispose();
    }
  }

  Future<XFile> _render(
    _Photo photo, {
    ChatImageEdit edit = const ChatImageEdit(),
    bool mirror = false,
  }) async {
    if (photo.labels.isEmpty && edit.isOriginal && !mirror) return photo.file;
    final image = await _decode(photo.file);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final turnedWidth = edit.turns.isOdd ? image.height : image.width;
      final turnedHeight = edit.turns.isOdd ? image.width : image.height;
      final crop = Rect.fromLTRB(
        edit.crop.left * turnedWidth,
        edit.crop.top * turnedHeight,
        edit.crop.right * turnedWidth,
        edit.crop.bottom * turnedHeight,
      );
      canvas.translate(-crop.left, -crop.top);
      if (mirror) {
        canvas.translate(turnedWidth.toDouble(), 0);
        canvas.scale(-1, 1);
      }
      switch (edit.turns % 4) {
        case 1:
          canvas.translate(image.height.toDouble(), 0);
          canvas.rotate(math.pi / 2);
        case 2:
          canvas.translate(image.width.toDouble(), image.height.toDouble());
          canvas.rotate(math.pi);
        case 3:
          canvas.translate(0, image.width.toDouble());
          canvas.rotate(-math.pi / 2);
      }
      canvas.drawImage(image, Offset.zero, Paint());
      for (final label in photo.labels) {
        final text = _paintLabel(label, image.width.toDouble());
        text.paint(
          canvas,
          Offset(
            label.position.dx * image.width - text.width / 2,
            label.position.dy * image.height - text.height / 2,
          ),
        );
        text.dispose();
      }
      final picture = recorder.endRecording();
      try {
        return await _write(
          await picture.toImage(
            math.max(1, crop.width.round()),
            math.max(1, crop.height.round()),
          ),
        );
      } finally {
        picture.dispose();
      }
    } finally {
      image.dispose();
    }
  }

  Future<void> _crop() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = _photos[_index];
      final flattened = await _render(photo);
      if (!mounted) return;
      final edit = await Navigator.push<ChatImageEdit>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChatImageEditScreen(path: flattened.path, useAppTheme: true),
          fullscreenDialog: true,
        ),
      );
      if (edit != null && !edit.isOriginal) {
        final file = await _render(_Photo(flattened), edit: edit);
        if (mounted) _replace(_Photo(file));
      }
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not edit this photo. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _flip() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await _render(_photos[_index], mirror: true);
      if (mounted) _replace(_Photo(file));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not flip this photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _done() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final files = <XFile>[];
      for (final photo in _photos) {
        files.add(await _render(photo));
      }
      if (mounted) Navigator.pop(context, files);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not save edits. Try a smaller photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _preview(_Photo photo) => LayoutBuilder(
    builder: (context, box) => FutureBuilder<Size>(
      // Cache the photo's aspect ratio while labels are dragged.
      future: _size(photo.file),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return Center(
            child: snapshot.hasError
                ? const Text('Could not open photo')
                : const CircularProgressIndicator(),
          );
        final size = applyBoxFit(
          BoxFit.contain,
          snapshot.data!,
          box.biggest,
        ).destination;
        return Center(
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) {
                _gestureLabel = _selectedLabel;
                _gestureChanged = false;
                if (_gestureLabel != null)
                  _gestureScale = _photos[_index].labels[_gestureLabel!].scale;
              },
              onScaleUpdate: (details) {
                final index = _gestureLabel;
                if (index == null || _busy) return;
                final current = _photos[_index];
                final label = current.labels[index];
                final point =
                    label.position +
                    Offset(
                      details.focalPointDelta.dx / size.width,
                      details.focalPointDelta.dy / size.height,
                    );
                final scale = (_gestureScale * details.scale).clamp(.4, 4.0);
                if (details.focalPointDelta == Offset.zero &&
                    scale == label.scale)
                  return;
                final labels = [...current.labels]
                  ..[index] = label.transformed(
                    Offset(point.dx.clamp(.05, .95), point.dy.clamp(.05, .95)),
                    scale,
                  );
                _gestureChanged = true;
                setState(
                  () =>
                      _photos = [..._photos]
                        ..[_index] = _Photo(current.file, labels),
                );
              },
              onScaleEnd: (_) {
                if (_gestureChanged)
                  _record(_photos, selectedLabel: _gestureLabel);
                _gestureLabel = null;
              },
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: Image.file(File(photo.file.path), fit: BoxFit.fill),
                  ),
                  for (var i = 0; i < photo.labels.length; i++)
                    Positioned(
                      left: photo.labels[i].position.dx * size.width,
                      top: photo.labels[i].position.dy * size.height,
                      child: FractionalTranslation(
                        translation: const Offset(-.5, -.5),
                        child: GestureDetector(
                          key: ValueKey('photo-overlay-$i'),
                          onTapDown: (_) => setState(() => _selectedLabel = i),
                          onTap: () => setState(() => _selectedLabel = i),
                          onDoubleTap: photo.labels[i].isSticker ? null : _text,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: size.width * .9,
                            ),
                            decoration: BoxDecoration(
                              border: _selectedLabel == i
                                  ? Border.all(color: _accent)
                                  : null,
                            ),
                            child: Text(
                              photo.labels[i].text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: photo.labels[i].color,
                                fontFamily: photo.labels[i].fontFamily,
                                fontWeight: photo.labels[i].bold
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                fontStyle: photo.labels[i].italic
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                fontSize:
                                    size.width * .07 * photo.labels[i].scale,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black54,
                                    blurRadius: 3,
                                    offset: Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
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

  final Map<String, Future<Size>> _sizes = {};
  Future<Size> _size(XFile file) => _sizes.putIfAbsent(file.path, () async {
    final image = await _decode(file);
    try {
      return Size(image.width.toDouble(), image.height.toDouble());
    } finally {
      image.dispose();
    }
  });

  Widget _tool(
    String label,
    IconData icon,
    VoidCallback action, {
    String? tooltip,
  }) => Expanded(
    child: Tooltip(
      message: tooltip ?? label,
      child: TextButton(
        onPressed: _busy || _photos.isEmpty ? null : action,
        style: TextButton.styleFrom(
          foregroundColor: clubInk,
          disabledForegroundColor: authMuted.withValues(alpha: .4),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 23,
              color: _busy || _photos.isEmpty ? authMuted : _accent,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: clubCloud,
      appBar: AppBar(
        backgroundColor: clubCloud,
        foregroundColor: clubInk,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        title: const Text(
          'Photo editor',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: .5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _busy || _step == 0 ? null : () => _restore(_step - 1),
            icon: const Icon(Icons.undo_rounded, size: 21),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Redo',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: .5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _busy || _step == _history.length - 1
                ? null
                : () => _restore(_step + 1),
            icon: const Icon(Icons.redo_rounded, size: 21),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 3,
              child: _busy
                  ? const LinearProgressIndicator(
                      color: clubRed,
                      backgroundColor: Colors.transparent,
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy || _photos.isEmpty ? null : _flip,
                    icon: const Icon(Icons.flip, size: 18),
                    label: const Text('Flip'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: clubInk,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: clubLine),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Delete',
                    child: IconButton(
                      onPressed: _busy || _selectedLabel == null
                          ? null
                          : _delete,
                      style: IconButton.styleFrom(
                        foregroundColor: _accent,
                        backgroundColor: _accent.withValues(alpha: .07),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 21),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: clubLine),
                    ),
                    child: Text(
                      _photos.isEmpty
                          ? '0 photos'
                          : '${_index + 1} / ${_photos.length}',
                      style: const TextStyle(
                        color: authMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: authRed, fontSize: 13),
                ),
              ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: clubLine.withValues(alpha: .7)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _photos.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_outlined,
                                size: 42,
                                color: authMuted,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No photos selected',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tap Undo to restore your photo.',
                                style: TextStyle(
                                  color: authMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _preview(_photos[_index]),
                ),
              ),
            ),
            if (_photos.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 66,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    scrollDirection: Axis.horizontal,
                    itemCount: _photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) => Semantics(
                      button: true,
                      selected: _index == index,
                      label: 'Photo ${index + 1}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                _index = index;
                                _selectedLabel = null;
                              }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 62,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: _index == index ? _accent : clubLine,
                              width: _index == index ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(_photos[index].file.path),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Container(
              margin: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: clubLine.withValues(alpha: .6)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x08000000),
                    blurRadius: 20,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _tool(
                    'Crop',
                    Icons.crop_rounded,
                    _crop,
                    tooltip: 'Crop and rotate',
                  ),
                  _tool('Text', Icons.text_fields_rounded, _text),
                  _tool('Stickers', Icons.emoji_emotions_outlined, _sticker),
                  Container(
                    width: 1,
                    height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: clubLine,
                  ),
                  FilledButton.icon(
                    onPressed: _busy ? null : _done,
                    style: authButtonStyle().copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Done'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
