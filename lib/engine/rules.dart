import 'bet.dart';

/// A game mode. New modes plug in without touching the table logic.
abstract class RulePack {
  String get id;
  String get name;

  /// Options a player can bet on.
  List<String> get options;

  bool isValidOption(String option) => options.contains(option);

  /// Coins returned for [bet] given the landed [dice]. 0 = lost.
  /// A win must include the stake.
  int payoutFor(Bet bet, List<int> dice);
}

/// Classic Gundata: bet on a face; need 2+ matching dice.
/// 2 matches = 2x winnings, 3 = 3x ... 6 = 6x, plus stake back.
class ClassicRules extends RulePack {
  /// matches -> winnings multiplier. Tunable later via Remote Config.
  final Map<int, int> multipliers;

  ClassicRules({Map<int, int>? multipliers})
      : multipliers = multipliers ?? const {2: 2, 3: 3, 4: 4, 5: 5, 6: 6};

  @override
  String get id => 'classic';

  @override
  String get name => 'Classic Gundata';

  @override
  List<String> get options => const ['1', '2', '3', '4', '5', '6'];

  static int countMatches(int face, List<int> dice) =>
      dice.where((d) => d == face).length;

  @override
  int payoutFor(Bet bet, List<int> dice) {
    final face = int.parse(bet.option);
    final mult = multipliers[countMatches(face, dice)];
    if (mult == null) return 0;
    return bet.amount + bet.amount * mult;
  }
}

/// Pedda Bazar / Chinna Bazar: add all 6 dice (6-36).
/// Chinna wins on 6..20, Pedda on 22..36, 21 = both lose.
class BazarRules extends RulePack {
  static const String chinna = 'chinna';
  static const String pedda = 'pedda';

  final int chinnaMax;
  final int peddaMin;
  final int multiplier;

  BazarRules({this.chinnaMax = 20, this.peddaMin = 22, this.multiplier = 1});

  @override
  String get id => 'bazar';

  @override
  String get name => 'Pedda Bazar / Chinna Bazar';

  @override
  List<String> get options => const [chinna, pedda];

  static int total(List<int> dice) => dice.fold(0, (a, b) => a + b);

  @override
  int payoutFor(Bet bet, List<int> dice) {
    final t = total(dice);
    final wins = bet.option == chinna ? t <= chinnaMax : t >= peddaMin;
    return wins ? bet.amount * (1 + multiplier) : 0;
  }
}
