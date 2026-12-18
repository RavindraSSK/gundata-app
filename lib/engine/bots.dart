import 'dart:math';

import 'bet.dart';
import 'game_table.dart';
import 'rules.dart';

/// Four bot characters for solo mode. Each feels different at the table.
enum BotPersonality {
  /// Small bets, one pick, sometimes sits out a round.
  cautious,

  /// Big bets on 1-3 picks. Exciting to watch, often goes broke.
  bold,

  /// Bets ~5% of its coins every round. Lasts the longest.
  steady,

  /// Bets on whatever came up most in the last 10 rolls.
  /// (Pure superstition: every roll is independent. That's the joke.)
  superstitious,
}

/// A default name for each bot, used by the UI.
const Map<BotPersonality, String> kBotNames = {
  BotPersonality.cautious: 'Subbaiah Mama',
  BotPersonality.bold: 'Raju',
  BotPersonality.steady: 'Lakshmi Atta',
  BotPersonality.superstitious: 'Ganapati Babai',
};

class BotBet {
  final String option;
  final int amount;
  const BotBet(this.option, this.amount);
}

/// Everything a bot is allowed to see when deciding.
class BotContext {
  final RulePack rules;
  final int coins;
  final int minBet;
  final int maxBet;
  final List<RoundOutcome> history;
  final Random rng;

  const BotContext({
    required this.rules,
    required this.coins,
    required this.minBet,
    required this.maxBet,
    required this.history,
    required this.rng,
  });
}

abstract class BotStrategy {
  BotPersonality get personality;

  /// Bets this bot wants to place this round (may be empty).
  List<BotBet> decide(BotContext c);

  factory BotStrategy.of(BotPersonality p) => switch (p) {
        BotPersonality.cautious => CautiousBot(),
        BotPersonality.bold => BoldBot(),
        BotPersonality.steady => SteadyBot(),
        BotPersonality.superstitious => SuperstitiousBot(),
      };

  // ---- shared helpers ----

  static int clampBet(int amount, BotContext c) =>
      amount.clamp(c.minBet, c.maxBet);

  /// Rounds down to a multiple of 5 so bets look natural (25, not 23).
  static int nice(int amount, BotContext c) =>
      clampBet(max(c.minBet, amount - amount % 5), c);

  static List<String> randomOptions(BotContext c, int n) {
    final opts = List<String>.of(c.rules.options)..shuffle(c.rng);
    return opts.take(min(n, opts.length)).toList();
  }
}

class CautiousBot implements BotStrategy {
  @override
  BotPersonality get personality => BotPersonality.cautious;

  @override
  List<BotBet> decide(BotContext c) {
    if (c.rng.nextDouble() < 0.2) return const []; // sits out
    final amount = BotStrategy.nice(c.minBet + c.rng.nextInt(c.minBet + 1), c);
    return [
      for (final o in BotStrategy.randomOptions(c, 1))
        BotBet(o, min(amount, 2 * c.minBet)),
    ];
  }
}

class BoldBot implements BotStrategy {
  @override
  BotPersonality get personality => BotPersonality.bold;

  @override
  List<BotBet> decide(BotContext c) {
    final picks = 1 + c.rng.nextInt(3);
    return [
      for (final o in BotStrategy.randomOptions(c, picks))
        BotBet(
          o,
          BotStrategy.nice(
              (c.maxBet * (0.5 + c.rng.nextDouble() * 0.5)).round(), c),
        ),
    ];
  }
}

class SteadyBot implements BotStrategy {
  @override
  BotPersonality get personality => BotPersonality.steady;

  @override
  List<BotBet> decide(BotContext c) {
    final picks = c.rng.nextBool() ? 1 : 2;
    final amount = BotStrategy.nice((c.coins * 0.05).round(), c);
    return [
      for (final o in BotStrategy.randomOptions(c, picks)) BotBet(o, amount),
    ];
  }
}

class SuperstitiousBot implements BotStrategy {
  @override
  BotPersonality get personality => BotPersonality.superstitious;

  /// Scores each option by how much a 1-coin bet on it would have paid
  /// over the last 10 rolls. Works for any rule pack.
  static String favourite(BotContext c) {
    final recent = c.history.length > 10
        ? c.history.sublist(c.history.length - 10)
        : c.history;
    var best = <String>[];
    var bestScore = -1;
    for (final o in c.rules.options) {
      var score = 0;
      for (final r in recent) {
        score +=
            c.rules.payoutFor(Bet(playerId: '_', option: o, amount: 1), r.dice);
      }
      if (score > bestScore) {
        bestScore = score;
        best = [o];
      } else if (score == bestScore) {
        best.add(o);
      }
    }
    return best[c.rng.nextInt(best.length)];
  }

  @override
  List<BotBet> decide(BotContext c) {
    final amount = BotStrategy.nice(c.minBet * (2 + c.rng.nextInt(3)), c);
    return [BotBet(favourite(c), amount)];
  }
}

/// Lets [bot] place its bets on [table]. Returns how many bets went down.
/// Skips if the bot is this round's banker or can't afford the minimum.
int placeBotBets(
  GameTable table,
  Player bot,
  BotStrategy strategy, {
  Random? rng,
}) {
  if (table.banker?.id == bot.id) return 0;
  if (bot.coins < table.minBet) return 0;

  final bets = strategy.decide(BotContext(
    rules: table.rules,
    coins: bot.coins,
    minBet: table.minBet,
    maxBet: table.maxBet,
    history: table.history,
    rng: rng ?? Random(),
  ));

  var placed = 0;
  for (final b in bets) {
    if (b.amount > bot.coins) break;
    table.placeBet(bot.id, b.option, b.amount);
    placed++;
  }
  return placed;
}
