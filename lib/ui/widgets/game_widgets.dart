import 'package:flutter/material.dart';

import '../theme.dart';
import 'effects.dart';

/// Big colorful betting tile: "3", or "Pedda Bazar".
class NumberTile extends StatelessWidget {
  final String option;
  final String title;
  final String? subtitle;
  final Widget? art; // picture themes
  final double titleSize;
  final int myBet;
  final String? badge; // e.g. "×3" after a win
  final bool glow;
  final bool dim; // faded after a roll when this number lost
  final int? winAmount; // "+60" shown on a winning tile
  final VoidCallback onTap;

  const NumberTile({
    super.key,
    required this.option,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.art,
    this.titleSize = 48,
    this.myBet = 0,
    this.badge,
    this.glow = false,
    this.dim = false,
    this.winAmount,
  });

  @override
  Widget build(BuildContext context) {
    final colors = kOptionColors[option] ?? const [Colors.grey, Colors.black];
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: dim ? 0.35 : 1,
        duration: const Duration(milliseconds: 350),
        child: AnimatedScale(
        scale: glow ? 1.06 : 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: glow
                ? Colors.white
                : (myBet > 0 ? GColors.turmeric : Colors.white24),
            width: glow ? 4 : (myBet > 0 ? 3 : 1.5),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: glow ? 0.9 : 0.45),
              blurRadius: glow ? 22 : 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (art != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: art!,
                    ),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: titleSize,
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      shadows: const [
                        Shadow(
                            blurRadius: 6,
                            color: Colors.black54,
                            offset: Offset(2, 3)),
                      ],
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(subtitle!,
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            if (myBet > 0)
              Positioned(
                top: 6,
                right: 6,
                child: CoinBadge(key: ValueKey('mybet-$option'), amount: myBet),
              ),
            if (winAmount != null)
              Positioned(
                top: 6,
                left: 6,
                child: PopIn(
                  child: Text('+$winAmount',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(color: GColors.win, blurRadius: 10),
                            Shadow(color: Colors.black, blurRadius: 3),
                          ])),
                ),
              ),
            if (badge != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 6,
                child: Center(
                  child: PopIn(child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(badge!,
                        style: const TextStyle(
                            color: GColors.leaf,
                            fontWeight: FontWeight.w900,
                            fontSize: 14)),
                  )),
                ),
              ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}

/// Small gold coin showing an amount.
class CoinBadge extends StatelessWidget {
  final int amount;
  const CoinBadge({super.key, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: kGoldButton,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4)],
      ),
      child: Text('🪙 $amount',
          style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 12)),
    );
  }
}

/// Round casino-style chip for picking bet size.
class CoinChip extends StatelessWidget {
  final int value;
  final bool selected;
  final VoidCallback onTap;

  const CoinChip({
    super.key,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = kChipColors[value] ?? Colors.blueGrey;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.18 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: selected ? GColors.turmeric : Colors.white,
              width: selected ? 4 : 3,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? GColors.turmeric.withValues(alpha: 0.7)
                    : Colors.black54,
                blurRadius: selected ? 14 : 5,
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70, width: 1.5),
              ),
              child: Center(
                child: Text('$value',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Big gold gradient button.
class GoldButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 58,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            gradient: kGoldButton,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: [
              BoxShadow(
                color: GColors.marigold.withValues(alpha: 0.6),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(height / 2),
            onTap: onPressed,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.black87),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          maxLines: 1,
                          style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1)),
                    ),
                  ),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Player avatar with a colored ring, name and coins.
class PlayerBadge extends StatelessWidget {
  final String name;
  final int coins;
  final Color ring;
  final int? net;
  final int popKey; // changes every round so the +/- pops again

  const PlayerBadge({
    super.key,
    required this.name,
    required this.coins,
    required this.ring,
    this.net,
    this.popKey = 0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: GColors.cream,
                  child: Text(name[0],
                      style: const TextStyle(
                          color: GColors.maroon,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                ),
              ),
              if (net != null && net != 0)
                Positioned(
                  right: -10,
                  top: -6,
                  child: PopIn(
                    key: ValueKey('net-$popKey'),
                    child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: net! > 0 ? GColors.win : GColors.kumkum,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(net! > 0 ? '+$net' : '$net',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  )),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
          TweenAnimationBuilder<double>(
            tween: Tween(end: coins.toDouble()),
            duration: const Duration(milliseconds: 900),
            builder: (_, v, __) => Text('🪙 ${v.round()}',
                style: const TextStyle(
                    color: GColors.turmeric,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
