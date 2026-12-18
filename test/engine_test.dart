import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gundata/engine/engine.dart';

Bet bet(String option, int amount) =>
    Bet(playerId: 'p1', option: option, amount: amount);

List<Player> twoPlayers({int coins = 1000}) => [
      Player(id: 'p1', name: 'Ravi', coins: coins),
      Player(id: 'p2', name: 'Amma', coins: coins),
    ];

void main() {
  group('ClassicRules', () {
    final rules = ClassicRules();

    test('0 or 1 match loses', () {
      expect(rules.payoutFor(bet('3', 10), [1, 2, 4, 5, 6, 1]), 0);
      expect(rules.payoutFor(bet('3', 10), [3, 2, 4, 5, 6, 1]), 0);
    });

    test('2 matches = 2x winnings + stake back', () {
      expect(rules.payoutFor(bet('3', 10), [3, 3, 4, 5, 6, 1]), 30);
    });

    test('3 matches = 3x winnings + stake back', () {
      expect(rules.payoutFor(bet('5', 10), [5, 5, 5, 1, 2, 4]), 40);
    });

    test('all 6 matching = 6x jackpot + stake back', () {
      expect(rules.payoutFor(bet('6', 10), [6, 6, 6, 6, 6, 6]), 70);
    });

    test('exact average return is ~86.1% (house edge ~13.9%)', () {
      double p(int k) =>
          _comb(6, k) * pow(1 / 6, k) * pow(5 / 6, 6 - k).toDouble();
      final ret = [for (var k = 2; k <= 6; k++) p(k) * (1 + k)]
          .reduce((a, b) => a + b);
      expect(ret, closeTo(0.8613, 0.0005));
    });
  });

  group('BazarRules', () {
    final rules = BazarRules();

    test('total 20 -> Chinna wins, Pedda loses', () {
      final dice = [6, 6, 5, 1, 1, 1]; // 20
      expect(rules.payoutFor(bet('chinna', 10), dice), 20);
      expect(rules.payoutFor(bet('pedda', 10), dice), 0);
    });

    test('total 21 -> both lose', () {
      final dice = [6, 6, 6, 1, 1, 1]; // 21
      expect(rules.payoutFor(bet('chinna', 10), dice), 0);
      expect(rules.payoutFor(bet('pedda', 10), dice), 0);
    });

    test('total 22 -> Pedda wins', () {
      expect(rules.payoutFor(bet('pedda', 10), [6, 6, 6, 2, 1, 1]), 20);
    });
  });

  group('GameTable - house banker', () {
    test('win and loss update coins', () {
      final players = twoPlayers();
      final table = GameTable(
        rules: ClassicRules(),
        players: players,
        roller: FixedDiceRoller([
          [3, 3, 1, 2, 4, 5],
        ]),
      );
      table.placeBet('p1', '3', 100); // wins 2x
      table.placeBet('p2', '6', 50); // loses
      final out = table.rollAndSettle();

      expect(players[0].coins, 1200);
      expect(players[1].coins, 950);
      expect(out.netByPlayer, {'p1': 200, 'p2': -50});
      expect(table.currentBets, isEmpty);
      expect(table.history.length, 1);
    });

    test('bets on several numbers in one round', () {
      final players = twoPlayers();
      final table = GameTable(
        rules: ClassicRules(),
        players: players,
        roller: FixedDiceRoller([
          [1, 1, 2, 2, 2, 6],
        ]),
      );
      table.placeBet('p1', '1', 10); // 2 matches -> +20
      table.placeBet('p1', '2', 10); // 3 matches -> +30
      table.placeBet('p1', '6', 10); // 1 match -> -10
      table.rollAndSettle();
      expect(players[0].coins, 1040);
    });
  });

  group('GameTable - rotating banker', () {
    test('banker collects losses and pays wins, then rotates', () {
      final players = [
        Player(id: 'b', name: 'Nanna', coins: 1000),
        Player(id: 'p1', name: 'Ravi', coins: 1000),
        Player(id: 'p2', name: 'Amma', coins: 1000),
      ];
      final table = GameTable(
        rules: ClassicRules(),
        players: players,
        bankerMode: BankerMode.rotating,
        roller: FixedDiceRoller([
          [4, 4, 1, 2, 3, 5],
        ]),
      );
      expect(table.banker!.id, 'b');
      table.placeBet('p1', '4', 100); // wins 200
      table.placeBet('p2', '6', 100); // loses 100
      final out = table.rollAndSettle();

      expect(players[0].coins, 900); // banker: +100 -200
      expect(players[1].coins, 1200);
      expect(players[2].coins, 900);
      expect(out.netByPlayer['b'], -100);
      expect(out.bankerBust, isFalse);
      expect(table.banker!.id, 'p1');
    });

    test('banker bust: winners share what the banker has', () {
      final players = [
        Player(id: 'b', name: 'Nanna', coins: 50),
        Player(id: 'p1', name: 'Ravi', coins: 1000),
      ];
      final table = GameTable(
        rules: ClassicRules(),
        players: players,
        bankerMode: BankerMode.rotating,
        roller: FixedDiceRoller([
          [2, 2, 2, 2, 2, 2],
        ]),
      );
      table.placeBet('p1', '2', 100); // owed 700, banker has 50+100
      final out = table.rollAndSettle();

      expect(out.bankerBust, isTrue);
      expect(players[0].coins, 0);
      expect(players[1].coins, 1050);
    });

    test('banker cannot bet', () {
      final table = GameTable(
        rules: ClassicRules(),
        players: twoPlayers(),
        bankerMode: BankerMode.rotating,
      );
      expect(() => table.placeBet('p1', '1', 10),
          throwsA(isA<BetException>()));
    });
  });

  group('Bet validation', () {
    late GameTable table;
    late List<Player> players;
    setUp(() {
      players = twoPlayers(coins: 50);
      table = GameTable(rules: ClassicRules(), players: players);
    });

    test('rejects bad option, limits and missing coins', () {
      expect(() => table.placeBet('p1', '7', 10),
          throwsA(isA<BetException>()));
      expect(() => table.placeBet('p1', '1', 5),
          throwsA(isA<BetException>()));
      expect(() => table.placeBet('p1', '1', 500),
          throwsA(isA<BetException>()));
      table.placeBet('p1', '1', 50);
      expect(() => table.placeBet('p1', '2', 10),
          throwsA(isA<BetException>()));
    });

    test('clearBets refunds coins', () {
      table.placeBet('p1', '1', 30);
      expect(players[0].coins, 20);
      table.clearBets('p1');
      expect(players[0].coins, 50);
      expect(table.currentBets, isEmpty);
    });

    test('rolling with no bets is an error', () {
      expect(() => table.rollAndSettle(), throwsStateError);
    });
  });

  test('SecureDiceRoller is fair over 60,000 rolls', () {
    final roller = SecureDiceRoller(Random(42));
    final counts = List<int>.filled(7, 0);
    for (var i = 0; i < 10000; i++) {
      for (final f in roller.roll()) {
        counts[f]++;
      }
    }
    for (var f = 1; f <= 6; f++) {
      expect(counts[f] / 60000, closeTo(1 / 6, 0.01));
    }
  });
}

double _comb(int n, int k) {
  var r = 1.0;
  for (var i = 0; i < k; i++) {
    r = r * (n - i) / (i + 1);
  }
  return r;
}
