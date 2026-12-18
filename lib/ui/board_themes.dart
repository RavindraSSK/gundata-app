import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Art for one dice face / board tile in a picture theme.
class FaceArt {
  final String label;
  final String emoji; // shown until real artwork exists
  final String? asset; // assets/themes/<theme>/<n>.png
  final Uint8List? bytes; // a player's own photo (My Photos theme)

  const FaceArt(this.label, this.emoji, [this.asset, this.bytes]);
}

/// A board theme. Numbers theme has no faces; picture themes map 1-6 to art.
/// Picture themes change only the look — the rules stay Classic Gundata.
class BoardTheme {
  final String id;
  final String name;
  final String preview;
  final Map<int, FaceArt>? faces;

  const BoardTheme({
    required this.id,
    required this.name,
    required this.preview,
    this.faces,
  });

  bool get isNumbers => faces == null;

  FaceArt? art(int face) => faces?[face];
}

const BoardTheme kNumbersTheme = BoardTheme(
  id: 'numbers',
  name: 'Numbers',
  preview: '1 2 3',
);

/// Original cinema characters — NOT real actors.
const BoardTheme kCinemaTheme = BoardTheme(
  id: 'cinema',
  name: 'Cinema Stars',
  preview: '🦸‍♂️💃😈',
  faces: {
    1: FaceArt('Mass Hero', '🦸‍♂️', 'assets/themes/cinema/1.png'),
    2: FaceArt('Heroine', '💃', 'assets/themes/cinema/2.png'),
    3: FaceArt('Comedy King', '😂', 'assets/themes/cinema/3.png'),
    4: FaceArt('Action Star', '🥊', 'assets/themes/cinema/4.png'),
    5: FaceArt('Family Hero', '👨‍👩‍👧', 'assets/themes/cinema/5.png'),
    6: FaceArt('Villain', '😈', 'assets/themes/cinema/6.png'),
  },
);

const BoardTheme kVillageTheme = BoardTheme(
  id: 'village',
  name: 'Sankranti Village',
  preview: '🐓🪁🐂',
  faces: {
    1: FaceArt('Kodi', '🐓', 'assets/themes/village/1.png'),
    2: FaceArt('Gangireddu', '🐂', 'assets/themes/village/2.png'),
    3: FaceArt('Gaali Patam', '🪁', 'assets/themes/village/3.png'),
    4: FaceArt('Vari Kanki', '🌾', 'assets/themes/village/4.png'),
    5: FaceArt('Haridasu', '🎶', 'assets/themes/village/5.png'),
    6: FaceArt('Gobbemma', '🌺', 'assets/themes/village/6.png'),
  },
);

const List<BoardTheme> kBoardThemes = [
  kNumbersTheme,
  kCinemaTheme,
  kVillageTheme,
];

/// Shows the artwork if the PNG exists, otherwise the emoji.
class FaceArtView extends StatelessWidget {
  final FaceArt art;
  final double size;

  const FaceArtView({super.key, required this.art, required this.size});

  @override
  Widget build(BuildContext context) {
    if (art.bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: Image.memory(
          art.bytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    final emoji = Text(art.emoji,
        style: TextStyle(fontSize: size * 0.72, height: 1.0));
    if (art.asset == null) return emoji;
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        art.asset!,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Center(child: emoji),
      ),
    );
  }
}
