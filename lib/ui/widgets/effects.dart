import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'game_widgets.dart';

/// Springs its child in from zero with a bouncy overshoot.
class PopIn extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const PopIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 650),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.elasticOut,
      builder: (_, v, c) => Transform.scale(scale: v, child: c),
      child: child,
    );
  }
}

/// Quick side-to-side shake (used on a loss).
class Shake extends StatelessWidget {
  final bool active;
  final Widget child;

  const Shake({super.key, required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      builder: (_, v, c) => Transform.translate(
        offset: Offset(sin(v * pi * 6) * 10 * (1 - v), 0),
        child: c,
      ),
      child: child,
    );
  }
}

/// Coin balance that counts up/down smoothly.
class AnimatedCoins extends StatelessWidget {
  final int value;
  const AnimatedCoins({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => CoinBadge(amount: v.round()),
    );
  }
}

/// Marigolds, kites and coins raining down.
class Confetti extends StatefulWidget {
  final int seed;
  final bool jackpot;

  const Confetti({super.key, required this.seed, this.jackpot = false});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  final double x, delay, speed, drift, spin, size;
  final String emoji;
  _Piece(this.x, this.delay, this.speed, this.drift, this.spin, this.size,
      this.emoji);
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  static const _emojis = ['🌼', '🪁', '🪙', '✨', '🎉', '🌼', '🪙'];
  late final AnimationController _c;
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    final rng = Random(widget.seed);
    final n = widget.jackpot ? 70 : 36;
    _pieces = List.generate(
      n,
      (_) => _Piece(
        rng.nextDouble(),
        rng.nextDouble() * 0.35,
        0.75 + rng.nextDouble() * 0.6,
        (rng.nextDouble() - 0.5) * 0.3,
        (rng.nextDouble() - 0.5) * 8,
        16 + rng.nextDouble() * 18,
        _emojis[rng.nextInt(_emojis.length)],
      ),
    );
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.jackpot ? 3400 : 2400),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            return Stack(
              children: [
                for (final p in _pieces)
                  if (t > p.delay)
                    _piece(p, ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0),
                        box),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _piece(_Piece p, double tt, BoxConstraints box) {
    final opacity = tt < 0.75 ? 1.0 : ((1 - tt) / 0.25).clamp(0.0, 1.0);
    return Positioned(
      left: (p.x + p.drift * tt) * box.maxWidth,
      top: -40 + tt * p.speed * (box.maxHeight + 80),
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: p.spin * tt,
          child: Text(p.emoji, style: TextStyle(fontSize: p.size)),
        ),
      ),
    );
  }
}

/// Big "+150" burst in the middle of the screen. Jackpot adds spinning rays.
class WinBurst extends StatelessWidget {
  final int amount;
  final bool jackpot;

  const WinBurst({super.key, required this.amount, this.jackpot = false});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        color: Colors.black.withValues(alpha: 0.25),
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (jackpot)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(seconds: 3),
                builder: (_, v, __) => Transform.rotate(
                  angle: v * pi,
                  child: Container(
                    width: 360,
                    height: 360,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          for (var i = 0; i < 24; i++)
                            i.isEven
                                ? GColors.turmeric.withValues(alpha: 0.55)
                                : Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            PopIn(
              duration: const Duration(milliseconds: 900),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (jackpot) _glowText('JACKPOT!', 46, Colors.white),
                  _glowText('+$amount', 72, GColors.turmeric),
                  const Text('🪙  🪙  🪙', style: TextStyle(fontSize: 30)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glowText(String s, double size, Color color) => Text(
        s,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color,
          shadows: const [
            Shadow(color: GColors.marigold, blurRadius: 24),
            Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(3, 4)),
          ],
        ),
      );
}
