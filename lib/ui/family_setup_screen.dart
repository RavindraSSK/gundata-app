import 'package:flutter/material.dart';

import '../engine/engine.dart';
import 'board_themes.dart';
import 'family_table_screen.dart';
import 'theme.dart';
import 'widgets/game_widgets.dart';

/// Pick 2-8 players, their names, and who is banker.
class FamilySetupScreen extends StatefulWidget {
  final RulePack rules;
  final BoardTheme boardTheme;

  const FamilySetupScreen({
    super.key,
    required this.rules,
    required this.boardTheme,
  });

  @override
  State<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends State<FamilySetupScreen> {
  static const int minPlayers = 2;
  static const int maxPlayers = 8;

  int _count = 4;
  bool _rotating = true;
  final List<TextEditingController> _names = List.generate(
    maxPlayers,
    (i) => TextEditingController(text: 'Player ${i + 1}'),
  );

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _start() {
    final names = [
      for (var i = 0; i < _count; i++)
        _names[i].text.trim().isEmpty ? 'Player ${i + 1}' : _names[i].text.trim(),
    ];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => FamilyTableScreen(
          rules: widget.rules,
          boardTheme: widget.boardTheme,
          names: names,
          rotatingBanker: _rotating,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: kBackground),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Expanded(child: Text('👨‍👩‍👧  Family Mode',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: GColors.turmeric,
                          fontSize: 20,
                          fontWeight: FontWeight.w900))),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  children: [
                    Text(
                      'One phone, whole family. Pass the phone — '
                      'each player bets on their turn.  •  ${widget.rules.name}',
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    _label('HOW MANY PLAYERS'),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _roundButton(Icons.remove,
                            _count > minPlayers ? () => setState(() => _count--) : null),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text('$_count',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 44,
                                  fontWeight: FontWeight.w900)),
                        ),
                        _roundButton(Icons.add,
                            _count < maxPlayers ? () => setState(() => _count++) : null),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label('NAMES'),
                    for (var i = 0; i < _count; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextField(
                          key: ValueKey('name-$i'),
                          controller: _names[i],
                          maxLength: 12,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: Colors.white10,
                            prefixIcon: Padding(
                              padding: const EdgeInsets.all(8),
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor:
                                    kPlayerColors[i % kPlayerColors.length],
                                child: Text('${i + 1}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    _label('WHO IS THE BANKER'),
                    Row(
                      children: [
                        Expanded(
                          child: _choice(
                            selected: _rotating,
                            emoji: '👑',
                            title: 'Rotating banker',
                            subtitle: 'Village style — changes every round',
                            onTap: () => setState(() => _rotating = true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _choice(
                            selected: !_rotating,
                            emoji: '🏦',
                            title: 'Game is banker',
                            subtitle: 'Everyone plays against the house',
                            onTap: () => setState(() => _rotating = false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: GoldButton(
                  label: 'START GAME',
                  icon: Icons.play_arrow,
                  onPressed: _start,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s,
            style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                letterSpacing: 2,
                fontWeight: FontWeight.bold)),
      );

  Widget _roundButton(IconData icon, VoidCallback? onTap) => Material(
        color: onTap == null ? Colors.white10 : GColors.turmeric,
        shape: const CircleBorder(),
        child: IconButton(
          icon: Icon(icon,
              color: onTap == null ? Colors.white30 : Colors.black87),
          onPressed: onTap,
        ),
      );

  Widget _choice({
    required bool selected,
    required String emoji,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? GColors.turmeric.withValues(alpha: 0.25)
              : Colors.white10,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? GColors.turmeric : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(height: 4),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
            const SizedBox(height: 2),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
