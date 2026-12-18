import 'package:flutter/material.dart';

/// Sankranti palette.
class GColors {
  static const maroon = Color(0xFF7B1E1E);
  static const deepMaroon = Color(0xFF3E0F0F);
  static const turmeric = Color(0xFFF2B705);
  static const marigold = Color(0xFFFF8F00);
  static const leaf = Color(0xFF2E7D32);
  static const felt = Color(0xFF1B5E20);
  static const cream = Color(0xFFFFF4DC);
  static const soil = Color(0xFF5D4037);
  static const kumkum = Color(0xFFC62828);
  static const win = Color(0xFF00C853);
}

/// One bright gradient per number on the board.
const Map<String, List<Color>> kOptionColors = {
  '1': [Color(0xFFFF5252), Color(0xFFB71C1C)],
  '2': [Color(0xFFFFA726), Color(0xFFE65100)],
  '3': [Color(0xFFFFCA28), Color(0xFFFF8F00)],
  '4': [Color(0xFF66BB6A), Color(0xFF1B5E20)],
  '5': [Color(0xFF42A5F5), Color(0xFF0D47A1)],
  '6': [Color(0xFFBA68C8), Color(0xFF4A148C)],
  'chinna': [Color(0xFF26C6DA), Color(0xFF006064)],
  'pedda': [Color(0xFFFF7043), Color(0xFFBF360C)],
};

/// Ring colors for up to 8 players.
const List<Color> kPlayerColors = [
  Color(0xFF42A5F5),
  Color(0xFFFF7043),
  Color(0xFF66BB6A),
  Color(0xFFBA68C8),
  Color(0xFFFFCA28),
  Color(0xFF26C6DA),
  Color(0xFFEC407A),
  Color(0xFF8D6E63),
];

/// Coin chip colors by value.
const Map<int, Color> kChipColors = {
  10: Color(0xFF1E88E5),
  25: Color(0xFF43A047),
  50: Color(0xFFE53935),
  100: Color(0xFF212121),
};

const LinearGradient kBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [GColors.deepMaroon, GColors.maroon, GColors.deepMaroon],
);

const LinearGradient kGoldButton = LinearGradient(
  colors: [Color(0xFFFFE082), GColors.turmeric, GColors.marigold],
);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: GColors.maroon,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: GColors.deepMaroon,
    );
