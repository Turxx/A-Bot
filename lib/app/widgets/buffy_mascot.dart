import 'package:flutter/material.dart';

import '../theme.dart';

/// Pixel-art Buffy: a green bot with a headband, on a skateboard.
///
/// Drawn from a small pixel map, so it stays sharp at any size and needs
/// no image files. [bodyColor] changes the robot colour; the shades are
/// made from it. [blink] closes the eyes for one frame.
class BuffyMascot extends StatelessWidget {
  /// Height of the drawing in logical pixels.
  final double size;

  /// Colour of the robot body. Defaults to the theme purple.
  final Color bodyColor;

  /// True while the eyes are closed.
  final bool blink;

  const BuffyMascot({
    super.key,
    this.size = 72,
    this.bodyColor = BuffyColors.body,
    this.blink = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * _cols / _rows.length,
      height: size,
      child: CustomPaint(
        painter: _BuffyPainter(bodyColor, blink),
        isComplex: true,
      ),
    );
  }
}

const int _cols = 20;

const List<String> _rows = [
  '....OOOOOOOOOOOO....',
  '...OGGGGGGGGGGGGO...',
  '..OGGGGGGGGGGGGGGO..',
  '..OLLLLLLLLLLLLLLO..',
  '..OGGGGGGGGGGGGGGO..',
  '..OGGLLLLGGGLLLLGO..',
  '..OGGLKKLGGGLKKLGO..',
  '..OGGLKKLGGGLKKLGO..',
  '..OGGLLLLGGGLLLLGO..',
  '..OGGGGGGGDDGGGGGO..',
  '..OGGGGGGGGGGGGGGO..',
  '...OGGGGGGGGGGGGO...',
  '....LLOGGGGGGGGOLL..',
  '...LLLOGGGGGGGGOLLL.',
  '....LLOGGGGGGGGOLL..',
  '......OGGGGGGGGO....',
  '.......LLL..LLL.....',
  '.BBBBBBBBBBBBBBBBBB.',
  '..BB............BB..',
];

class _BuffyPainter extends CustomPainter {
  final Color body;
  final bool blink;

  _BuffyPainter(this.body, this.blink);

  @override
  void paint(Canvas canvas, Size size) {
    final palette = <String, Color>{
      'O': Color.lerp(body, Colors.black, 0.45)!,
      'G': body,
      'D': Color.lerp(body, Colors.black, 0.2)!,
      'L': Color.lerp(body, Colors.white, 0.55)!,
      'K': BuffyColors.ink,
      'B': BuffyColors.board,
    };
    final px = size.height / _rows.length;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < _rows.length; y++) {
      final row = _rows[y];
      for (var x = 0; x < row.length; x++) {
        final color = palette[row[x]];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(Rect.fromLTWH(x * px, y * px, px + 0.5, px + 0.5), paint);
      }
    }
    if (blink) {
      // Draw the closed eyes as a dark line over the pupil rows.
      paint.color = BuffyColors.ink;
      for (final x in [5, 13]) {
        canvas.drawRect(
          Rect.fromLTWH(x * px, 7 * px, 3 * px, px + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BuffyPainter oldDelegate) =>
      oldDelegate.body != body || oldDelegate.blink != blink;
}
