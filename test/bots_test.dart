import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gundata/engine/bots.dart';
import 'package:gundata/engine/engine.dart';

BotContext ctx(
  RulePack rules, {
  int coins = 1000,
  List<RoundOutcome> history = const [],
  int seed = 1,
}) =>
    BotContext(
      rules: rules,
      coins: coins,
      minBet: 10,
      maxBet: 100,
      history: history,
      rng: Random(seed),
    );

/// Plays [rolls] on a table so its history fills up.
List<RoundOutcome> historyOf(RulePack rules, List<List<int>> rolls) {
  final table = GameTable(
    rules: rules,
    players: [Player(id: 'h', name: 'H', coins: 100000)],
    roller: FixedDiceRoller(rolls),
  );
  for (var i = 0; i < rolls.length; i++) {
    table.placeBet('h', rules.options.first, 10);
    table.rollAndSettle();
  }
  return table.history;
}

void main() {
  group('every personality makes legal bets', () {
    for (final rules in [ClassicRules(), BazarRules()]) {
      for (final p in BotPersonality.values) {
        test('${p.name} on ${rules.id}', () {
          final bot = BotStrategy.of(p);
          for (var seed = 0; seed < 300; seed++) {
            for (final b in bot.decide(ctx(rules, seed: seed))) {
              expect(rules.isValidOption(b.option), isTrue);
              expect(b.amount, inInclusiveRange(10, 100));
            }
          }
        });
      }
    }
  });

  test('cautious never bets more than 2x minimum', () {
    final bot = BotStrategy.of(BotPersonality.cautious);
    for (var seed = 0; seed < 300; seed++) {
      for (final b in bot.decide(ctx(ClassicRules(), seed: seed))) {
        expect(b.amount, lessThanOrEqualTo(20));
      }
    }
  });

  test('steady bets about 5% of coins', () {
    final bot = BotStrategy.of(BotPersonality.steady);
    final bets = bot.decide(ctx(ClassicRules(), coins: 1000));
    expect(bets.first.amount, 50);
  });

  test('superstitious picks the number that keeps coming', () {
    final h = historyOf(ClassicRules(), [
      [4, 4, 4, 1, 2, 3],
      [4, 4, 5, 6, 1, 2],
    ]);
    final bot = BotStrategy.of(BotPersonality.superstitious);
    expect(bot.decide(ctx(ClassicRules(), history: h)).single.option, '4');
  });

  test('superstitious follows Pedda after big totals', () {
    final h = historyOf(BazarRules(), [
      [6, 6, 6, 6, 5, 5],
      [6, 5, 5, 5, 4, 4],
    ]);
    final bot = BotStrategy.of(BotPersonality.superstitious);
    expect(bot.decide(ctx(BazarRules(), history: h)).single.option, 'pedda');
  });

  test('banker bot does not bet', () {
    final bot = Player(id: 'b', name: 'Bot', coins: 1000, isBot: true);
    final table = GameTable(
      rules: ClassicRules(),
      players: [bot, Player(id: 'p', name: 'Ravi', coins: 1000)],
      bankerMode: BankerMode.rotating,
    );
    expect(placeBotBets(table, bot, BotStrategy.of(BotPersonality.bold)), 0);
    expect(table.currentBets, isEmpty);
  });

  test('broke bot sits out', () {
    final bot = Player(id: 'b', name: 'Bot', coins: 5, isBot: true);
    final table = GameTable(rules: ClassicRules(), players: [bot]);
    expect(placeBotBets(table, bot, BotStrategy.of(BotPersonality.bold)), 0);
  });

  test('300 rounds with all 4 bots: no crashes, no negative coins', () {
    final rng = Random(7);
    final bots = [
      for (final p in BotPersonality.values)
        Player(id: p.name, name: kBotNames[p]!, coins: 1000, isBot: true),
    ];
    final table = GameTable(
      rules: ClassicRules(),
      players: bots,
      roller: SecureDiceRoller(Random(99)),
    );
    for (var round = 0; round < 300; round++) {
      for (final b in bots) {
        placeBotBets(table, b, BotStrategy.of(BotPersonality.values
            .firstWhere((p) => p.name == b.id)), rng: rng);
      }
      if (table.currentBets.isEmpty) break; // everyone broke
      table.rollAndSettle();
      for (final b in bots) {
        expect(b.coins, greaterThanOrEqualTo(0));
      }
    }
  });
}
