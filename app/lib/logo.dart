import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The Green Bus mark: a simple bus with a leaf. Same drawing as the app icon (brand/*.svg).
/// Dark by default (black tile, lime bus); the light version (white tile, black bus, green leaf)
/// follows the theme.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 64, this.round = false});
  final double size;

  /// A round crop, for avatars.
  final bool round;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Green Bus',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF111311) : Colors.white,
          borderRadius: BorderRadius.circular(round ? size : size * 0.31),
          border: dark ? null : Border.all(color: const Color(0xFFDFE1DB)),
        ),
        child: CustomPaint(painter: _BusMarkPainter(dark: dark)),
      ),
    );
  }
}

class _BusMarkPainter extends CustomPainter {
  _BusMarkPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final body = dark ? const Color(0xFFC6F135) : const Color(0xFF111311);
    final glass = dark ? const Color(0xFF111311) : Colors.white;
    final leaf = dark ? const Color(0xFFC6F135) : GB.accent;
    canvas.scale(size.width / 100);
    canvas.translate(5, 0.6);
    canvas.scale(0.9);
    Paint p(Color c) => Paint()..color = c;
    RRect rr(double x, double y, double w, double h, double r) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

    canvas.drawPath(
      Path()
        ..moveTo(50, 25)
        ..cubicTo(50, 12, 60, 8, 72, 10)
        ..cubicTo(72, 22, 61, 28, 50, 25)
        ..close(),
      p(leaf),
    );
    canvas.drawPath(
      Path()
        ..moveTo(26, 37)
        ..quadraticBezierTo(26, 27, 36, 27)
        ..lineTo(64, 27)
        ..quadraticBezierTo(74, 27, 74, 37)
        ..lineTo(74, 84)
        ..quadraticBezierTo(74, 87, 71, 87)
        ..lineTo(29, 87)
        ..quadraticBezierTo(26, 87, 26, 84)
        ..close(),
      p(body),
    );
    canvas.drawRRect(rr(39, 33, 22, 6, 3), p(glass));
    canvas.drawRRect(rr(26, 45, 48, 24, 9), p(glass));
    canvas.drawRRect(rr(21, 45, 5, 17, 1.2), p(body));
    canvas.drawRRect(rr(74, 45, 5, 17, 1.2), p(body));
    canvas.drawRRect(rr(26, 75, 10, 5, 1.2), p(glass));
    canvas.drawRRect(rr(64, 75, 10, 5, 1.2), p(glass));
    canvas.drawCircle(const Offset(50, 77), 2.2, p(glass));
    final skirt = Path()
      ..moveTo(33, 87)
      ..lineTo(38, 80.5)
      ..lineTo(62, 80.5)
      ..lineTo(67, 87)
      ..close();
    canvas.drawPath(skirt, p(glass));
    canvas.drawPath(
      skirt,
      Paint()
        ..color = glass
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BusMarkPainter old) => old.dark != dark;
}

/// The profile circle: the rider's initial (lime on black) or, with no name, the logo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.size = 48});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (name.trim().isEmpty) return LogoTile(size: size, round: true);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: GB.ink, shape: BoxShape.circle),
      child: Text(
        name.trim().characters.first.toUpperCase(),
        style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: GB.accent),
      ),
    );
  }
}
