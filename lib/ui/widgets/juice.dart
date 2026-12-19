import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'dice_view.dart';

/// Global switches. Tests turn the looping/sensor effects off.
class Juice {
  static bool ambient = true; // festival sky behind screens
  static bool sensors = true; // shake-the-phone to roll
}

// ---------------------------------------------------------------------------
// Festival sky: kites drifting, marigold petals falling, stars at night.
// ---------------------------------------------------------------------------

class AmbientSky extends StatefulWidget {
  final double opacity;
  const AmbientSky({super.key, this.opacity = 0.32});

  @override
  State<AmbientSky> createState() => _AmbientSkyState();
}

class _SkyItem {
  final double x, y, speed, size, phase;
  final String emoji;
  _SkyItem(this.x, this.y, this.speed, this.size, this.phase, this.emoji);
}

class _AmbientSkyState extends State<AmbientSky>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_SkyItem> _kites;
  late final List<_SkyItem> _petals;
  late final List<_SkyItem> _stars;
  final bool _night = DateTime.now().hour >= 19 || DateTime.now().hour < 6;

  @override
  void initState() {
    super.initState();
    final r = Random(42);
    _kites = List.generate(
      4,
      (i) => _SkyItem(r.nextDouble(), 0.05 + r.nextDouble() * 0.35,
          0.6 + r.nextDouble() * 0.8, 26 + r.nextDouble() * 18, r.nextDouble() * 6, '🪁'),
    );
    _petals = List.generate(
      9,
      (i) => _SkyItem(r.nextDouble(), r.nextDouble(), 0.5 + r.nextDouble(),
          12 + r.nextDouble() * 8, r.nextDouble() * 6, i.isEven ? '🌼' : '🏵️'),
    );
    _stars = _night
        ? List.generate(
            14,
            (i) => _SkyItem(r.nextDouble(), r.nextDouble() * 0.5, 1,
                8 + r.nextDouble() * 6, r.nextDouble() * 6, '✦'),
          )
        : const [];
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 40));
    if (Juice.ambient) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Juice.ambient) return const SizedBox.shrink();
    return IgnorePointer(
      child: Opacity(
        opacity: widget.opacity,
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final w = box.maxWidth, h = box.maxHeight;
              return Stack(
                children: [
                  for (final s in _stars)
                    Positioned(
                      left: s.x * w,
                      top: s.y * h,
                      child: Opacity(
                        opacity: 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 60 + s.phase)).abs(),
                        child: Text(s.emoji,
                            style: TextStyle(
                                fontSize: s.size, color: GColors.turmeric)),
                      ),
                    ),
                  for (final k in _kites)
                    Positioned(
                      left: (((k.x + t * k.speed * 0.6) % 1.2) - 0.1) * w,
                      top: k.y * h + sin(t * 40 * k.speed + k.phase) * 18,
                      child: Transform.rotate(
                        angle: sin(t * 30 + k.phase) * 0.25,
                        child: Text(k.emoji, style: TextStyle(fontSize: k.size)),
                      ),
                    ),
                  for (final p in _petals)
                    Positioned(
                      left: p.x * w + sin(t * 50 * p.speed + p.phase) * 24,
                      top: (((p.y + t * p.speed * 2) % 1.1) - 0.05) * h,
                      child: Transform.rotate(
                        angle: t * 40 * p.speed + p.phase,
                        child: Text(p.emoji, style: TextStyle(fontSize: p.size)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3D tumbling die.
// ---------------------------------------------------------------------------

/// A die that tumbles in 3D while [tumbling], then lands with a wobble.
/// [seed] changes every animation tick so each frame gets a new pose.
class TumblingDie extends StatelessWidget {
  final int value;
  final double size;
  final bool tumbling;
  final bool highlight;
  final Widget? picture;
  final int seed;
  final Object landKey; // changes when this die lands -> plays the wobble

  const TumblingDie({
    super.key,
    required this.value,
    required this.tumbling,
    required this.seed,
    required this.landKey,
    this.size = 42,
    this.highlight = false,
    this.picture,
  });

  @override
  Widget build(BuildContext context) {
    final face = DiceFace(
        value: value, size: size, highlight: highlight, picture: picture);
    if (tumbling) {
      final r = Random(seed);
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.003)
        ..translate((r.nextDouble() - 0.5) * 18, (r.nextDouble() - 0.5) * 12)
        ..rotateX((r.nextDouble() - 0.5) * 2.4)
        ..rotateY((r.nextDouble() - 0.5) * 2.4)
        ..rotateZ(r.nextDouble() * 2 * pi);
      return Transform(alignment: Alignment.center, transform: m, child: face);
    }
    // Land: drop in big, bounce, and wobble to rest.
    return TweenAnimationBuilder<double>(
      key: ValueKey(landKey),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      builder: (_, v, child) {
        final scale = 1 + 0.45 * (1 - Curves.bounceOut.transform(v));
        final wobble = sin(v * pi * 4) * 0.28 * (1 - v);
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.003)
          ..rotateX(wobble * 0.6)
          ..rotateZ(wobble)
          ..scale(scale, scale);
        return Transform(alignment: Alignment.center, transform: m, child: child);
      },
      child: face,
    );
  }
}

// ---------------------------------------------------------------------------
// Brass gundu bowl that covers the dice while shaking, then lifts away.
// ---------------------------------------------------------------------------

class GunduBowl extends StatelessWidget {
  final bool visible; // covering the dice
  final bool shaking;
  final int tick;

  const GunduBowl({
    super.key,
    required this.visible,
    required this.shaking,
    required this.tick,
  });

  @override
  Widget build(BuildContext context) {
    final wobble = shaking ? sin(tick * 1.7) * 0.12 : 0.0;
    final dx = shaking ? sin(tick * 2.3) * 8 : 0.0;
    return IgnorePointer(
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, -1.6),
        duration: const Duration(milliseconds: 380),
        curve: visible ? Curves.easeOutBack : Curves.easeInCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 380),
          child: Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.rotate(
              angle: wobble,
              child: const CustomPaint(
                size: Size(190, 96),
                painter: _BowlPainter(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BowlPainter extends CustomPainter {
  const _BowlPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.02, h * 0.05, w * 0.5, h * 0.02)
      ..quadraticBezierTo(w * 0.98, h * 0.05, w, h * 0.78)
      ..close();
    canvas.drawShadow(body, Colors.black, 8, false);
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE29A), Color(0xFFD4A017), Color(0xFF8A5A00)],
        ).createShader(Offset.zero & size),
    );
    // shine
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.18, h * 0.6)
        ..quadraticBezierTo(w * 0.2, h * 0.18, w * 0.45, h * 0.12),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    // rim
    final rim = Rect.fromLTWH(-4, h * 0.68, w + 8, h * 0.28);
    canvas.drawOval(
      rim,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8A5A00), Color(0xFFFFD54F), Color(0xFF8A5A00)],
        ).createShader(rim),
    );
    // little decorative band
    final band = Paint()
      ..color = GColors.kumkum
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawArc(Rect.fromLTWH(w * 0.08, h * 0.3, w * 0.84, h * 0.7),
        pi * 1.08, pi * 0.84, false, band);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Flying coins between two points (bets to tiles, winnings to wallet).
// ---------------------------------------------------------------------------

class _Flight {
  final int id;
  final Offset from, to;
  final Duration delay;
  _Flight(this.id, this.from, this.to, this.delay);
}

class CoinFlights extends ChangeNotifier {
  final List<_Flight> _flights = [];
  int _next = 0;

  void launch(Offset from, Offset to, {int count = 1, int staggerMs = 70}) {
    for (var i = 0; i < count; i++) {
      _flights.add(_Flight(_next++, from, to, Duration(milliseconds: i * staggerMs)));
    }
    notifyListeners();
  }

  void _done(int id) {
    _flights.removeWhere((f) => f.id == id);
    notifyListeners();
  }
}

/// Put this in a Stack above the screen. Positions are in this layer's space.
class CoinFlightLayer extends StatelessWidget {
  final CoinFlights flights;
  const CoinFlightLayer({super.key, required this.flights});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: flights,
        builder: (context, _) => Stack(
          children: [
            for (final f in flights._flights)
              _FlyingCoin(
                key: ValueKey('coin-${f.id}'),
                flight: f,
                onDone: () => flights._done(f.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _FlyingCoin extends StatefulWidget {
  final _Flight flight;
  final VoidCallback onDone;
  const _FlyingCoin({super.key, required this.flight, required this.onDone});

  @override
  State<_FlyingCoin> createState() => _FlyingCoinState();
}

class _FlyingCoinState extends State<_FlyingCoin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.flight.delay, () {
      if (mounted) _c.forward().whenComplete(widget.onDone);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        if (_c.value == 0) return const SizedBox.shrink();
        final v = Curves.easeInOutCubic.transform(_c.value);
        final p = Offset.lerp(widget.flight.from, widget.flight.to, v)!;
        final arc = -sin(v * pi) * 70;
        return Positioned(
          left: p.dx - 12,
          top: p.dy - 12 + arc,
          child: Transform.scale(
            scale: 0.8 + 0.5 * sin(v * pi),
            child: const Text('🪙', style: TextStyle(fontSize: 22)),
          ),
        );
      },
    );
  }
}

/// Centre of [key]'s widget, in the coordinate space of [layer].
Offset? centerIn(GlobalKey key, GlobalKey layer) {
  final box = key.currentContext?.findRenderObject() as RenderBox?;
  final layerBox = layer.currentContext?.findRenderObject() as RenderBox?;
  if (box == null || layerBox == null || !box.hasSize) return null;
  final global = box.localToGlobal(box.size.center(Offset.zero));
  return layerBox.globalToLocal(global);
}

// ---------------------------------------------------------------------------
// Camera shake + golden flash for jackpots.
// ---------------------------------------------------------------------------

class CameraShake extends StatelessWidget {
  final bool active;
  final Object shakeKey;
  final Widget child;

  const CameraShake({
    super.key,
    required this.active,
    required this.shakeKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(shakeKey),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 750),
      builder: (_, v, c) => Transform.translate(
        offset: Offset(sin(v * 46) * 14 * (1 - v), cos(v * 38) * 9 * (1 - v)),
        child: c,
      ),
      child: child,
    );
  }
}

class GoldFlash extends StatelessWidget {
  final Object flashKey;
  const GoldFlash({super.key, required this.flashKey});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(flashKey),
        tween: Tween(begin: 0.85, end: 0),
        duration: const Duration(milliseconds: 700),
        builder: (_, v, __) => Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                Colors.white.withValues(alpha: v),
                GColors.turmeric.withValues(alpha: v * 0.6),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Floating reactions (online rooms).
// ---------------------------------------------------------------------------

class FloatingReaction {
  final int id;
  final String text;
  final double x; // 0..1 across the screen
  FloatingReaction(this.id, this.text, this.x);
}

class ReactionLayer extends StatelessWidget {
  final List<FloatingReaction> items;
  final void Function(int id) onDone;

  const ReactionLayer({super.key, required this.items, required this.onDone});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            for (final r in items)
              TweenAnimationBuilder<double>(
                key: ValueKey('react-${r.id}'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 2200),
                onEnd: () => onDone(r.id),
                builder: (_, v, child) => Positioned(
                  left: r.x * (box.maxWidth - 120) + sin(v * 9) * 14,
                  top: box.maxHeight * (0.78 - 0.55 * v),
                  child: Opacity(
                    opacity: v < 0.75 ? 1 : (1 - v) / 0.25,
                    child: Transform.scale(
                      scale: v < 0.12 ? v / 0.12 * 1.2 : 1.2 - 0.2 * v,
                      child: child,
                    ),
                  ),
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(r.text,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
