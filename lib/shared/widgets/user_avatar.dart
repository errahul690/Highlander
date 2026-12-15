import 'package:flutter/material.dart';
import 'package:Highlanders/core/media/media_cache.dart';
import 'package:Highlanders/shared/widgets/profile_photo_transition.dart';

import 'package:Highlanders/features/auth/data/otp_api.dart';
import 'package:Highlanders/features/gallery/screens/photo_viewer_screen.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/core/theme/theme.dart';

// Every view of the signed-in user follows the same saved profile photo.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.userId = '',
    this.email = '',
    this.name = '',
    this.image = '',
    this.currentUser = false,
    this.viewPhotoOnTap = true,
    this.radius = 20,
    this.backgroundColor = const Color(0xFFF7E7E5),
    this.foregroundColor = authRed,
  });
  final String userId, email, name, image;
  final bool currentUser, viewPhotoOnTap;
  final double radius;
  final Color backgroundColor, foregroundColor;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: Session.profileChanges,
    builder: (context, revision, _) {
      final own =
          currentUser ||
          (userId.isNotEmpty && userId == Session.userId) ||
          (email.isNotEmpty &&
              Session.email.isNotEmpty &&
              email.toLowerCase() == Session.email.toLowerCase());
      final photo = own ? Session.profilePhoto : image;
      final label = own ? Session.name : name;
      final url = photo.trim().isEmpty
          ? ''
          : Uri.parse(OtpApi.apiBase).resolve(photo).toString();
      final savedPhoto = MediaCache.instance.bytesFor(url);
      final ImageProvider photoProvider = savedPhoto == null
          ? NetworkImage(url)
          : MemoryImage(savedPhoto);
      final initials = JerseyAvatarFallback(name: label);
      final avatar = CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: ClipOval(
          child: SizedBox.square(
            dimension: radius * 2,
            child: url.isEmpty
                ? initials
                : Image(
                    image: photoProvider,
                    key: ValueKey(own ? '$url:$revision' : url),
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => initials,
                  ),
          ),
        ),
      );
      if (!viewPhotoOnTap) return avatar;

      return Semantics(
        button: true,
        label: label.trim().isEmpty
            ? 'View profile photo'
            : 'View $label profile photo',
        child: GestureDetector(
          onTap: () {
            final reducedMotion = MediaQuery.disableAnimationsOf(context);
            final navigator = Navigator.of(context);
            final box = context.findRenderObject()! as RenderBox;
            final overlayBox =
                navigator.overlay!.context.findRenderObject()! as RenderBox;
            final origin = overlayBox.globalToLocal(
              box.localToGlobal(Offset.zero),
            );
            final sourceRect = origin & box.size;
            navigator.push(
              PageRouteBuilder<void>(
                opaque: false,
                transitionDuration: Duration(
                  milliseconds: reducedMotion ? 0 : 520,
                ),
                reverseTransitionDuration: Duration(
                  milliseconds: reducedMotion ? 0 : 300,
                ),
                pageBuilder: (_, _, _) => PhotoViewerScreen(
                  images: const [],
                  imageProvider: url.isEmpty ? null : photoProvider,
                  authorName: label,
                  emptyMessage: 'No Profile Pic',
                ),
                transitionsBuilder: (_, animation, _, child) => url.isEmpty
                    ? FadeTransition(opacity: animation, child: child)
                    : ProfilePhotoTransition(
                        animation: animation,
                        source: sourceRect,
                        image: photoProvider,
                        child: child,
                      ),
              ),
            );
          },
          child: avatar,
        ),
      );
    },
  );
}

class JerseyAvatarFallback extends StatelessWidget {
  const JerseyAvatarFallback({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.first.characters.firstOrNull ?? 'H';
    final last = parts.length > 1 ? parts.last.characters.firstOrNull : null;
    final initials = last == null ? first : '$first$last';

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: clubRed.withValues(alpha: .08),
        border: Border.all(color: clubRed.withValues(alpha: .18)),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: .82,
          heightFactor: .82,
          child: FittedBox(
            child: SizedBox.square(
              dimension: 72,
              child: CustomPaint(
                painter: const _JerseyPainter(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 19, 18, 8),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        initials.toUpperCase(),
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: clubFontFamily,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JerseyPainter extends CustomPainter {
  const _JerseyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 72, size.height / 72);
    final jersey = Path()
      ..moveTo(25, 10)
      ..quadraticBezierTo(36, 17, 47, 10)
      ..lineTo(58, 15)
      ..lineTo(69, 28)
      ..lineTo(58, 38)
      ..lineTo(53, 33)
      ..lineTo(53, 61)
      ..quadraticBezierTo(36, 64, 19, 61)
      ..lineTo(19, 33)
      ..lineTo(14, 38)
      ..lineTo(3, 28)
      ..lineTo(14, 15)
      ..close();
    canvas.drawShadow(jersey, const Color(0x55450017), 2, false);
    canvas.drawPath(jersey, Paint()..color = const Color(0xFFA50034));
    canvas.save();
    canvas.clipPath(jersey);
    final stripe = Paint()..color = const Color(0xFF780022);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 25, 72), stripe);
    canvas.drawRect(const Rect.fromLTWH(47, 0, 25, 72), stripe);
    final trim = Paint()
      ..color = const Color(0xFFF8EAF0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawPath(
      Path()
        ..moveTo(25, 11)
        ..quadraticBezierTo(36, 22, 47, 11),
      trim,
    );
    canvas.drawLine(const Offset(5, 28), const Offset(14, 36), trim);
    canvas.drawLine(const Offset(67, 28), const Offset(58, 36), trim);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JerseyPainter oldDelegate) => false;
}
