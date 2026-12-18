import 'package:flutter/material.dart';

import '../theme.dart';

/// One die with pips. 1 and 4 have red pips, like traditional Indian dice.
class DiceFace extends StatelessWidget {
  final int value;
  final double size;
  final bool highlight;
  final Widget? picture; // picture themes draw this instead of pips

  const DiceFace({
    super.key,
    required this.value,
    this.size = 44,
    this.highlight = false,
    this.picture,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.18),
        border: Border.all(
          color: highlight ? GColors.turmeric : Colors.black26,
          width: highlight ? 3 : 1,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(2, 3)),
        ],
      ),
      child: picture != null
          ? Center(child: picture)
          : CustomPaint(painter: _PipPainter(value)),
    );
  }
}

class _PipPainter extends CustomPainter {
  final int value;
  _PipPainter(this.value);

  static const Map<int, List<List<double>>> _pips = {
    1: [
      [.5, .5]
    ],
    2: [
      [.27, .27],
      [.73, .73]
    ],
    3: [
      [.25, .25],
      [.5, .5],
      [.75, .75]
    ],
    4: [
      [.27, .27],
      [.73, .27],
      [.27, .73],
      [.73, .73]
    ],
    5: [
      [.25, .25],
      [.75, .25],
      [.5, .5],
      [.25, .75],
      [.75, .75]
    ],
    6: [
      [.28, .22],
      [.72, .22],
      [.28, .5],
      [.72, .5],
      [.28, .78],
      [.72, .78]
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (value == 1 || value == 4) ? GColors.kumkum : Colors.black87;
    final r = size.width * (value == 1 ? 0.13 : 0.085);
    for (final p in _pips[value] ?? const <List<double>>[]) {
      canvas.drawCircle(Offset(p[0] * size.width, p[1] * size.height), r, paint);
    }
  }

  @override
  bool shouldRepaint(_PipPainter old) => old.value != value;
}
