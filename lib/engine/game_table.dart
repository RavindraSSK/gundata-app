import 'bet.dart';
import 'dice.dart';
import 'rules.dart';

class Player {
  final String id;
  final String name;
  final bool isBot;
  int coins;

  Player({
    required this.id,
    required this.name,
    required this.coins,
    this.isBot = false,
  });
}

/// house    = the game is the banker (solo vs bots, online).
/// rotating = one player is banker each round (family pass-and-play).
enum BankerMode { house, rotating }

class RoundOutcome {
  final List<int> dice;
  final List<BetResult> results;

  /// Coin change this round per player id (banker included).
  final Map<String, int> netByPlayer;
  final String? bankerId;

  /// True if the banker couldn't cover all wins and paid a share.
  final bool bankerBust;

  const RoundOutcome({
    required this.dice,
    required this.results,
    required this.netByPlayer,
    required this.bankerId,
    required this.bankerBust,
  });
}

/// One table: players, a rule pack, a roller and the current bets.
class GameTable {
  final RulePack rules;
  final DiceRoller roller;
  final BankerMode bankerMode;
  final int minBet;
  final int maxBet;
  final List<Player> players;

  /// Last 50 rounds, newest last. Powers the "Fair roll" history screen.
  final List<RoundOutcome> history = [];
  static const int historyLimit = 50;

  final List<Bet> _bets = [];
  int _bankerIndex = 0;

  GameTable({
    required this.rules,
    required this.players,
    DiceRoller? roller,
    this.bankerMode = BankerMode.house,
    this.minBet = 10,
    this.maxBet = 100,
  }) : roller = roller ?? SecureDiceRoller() {
    if (players.isEmpty) throw ArgumentError('Need at least one player');
    if (bankerMode == BankerMode.rotating && players.length < 2) {
      throw ArgumentError('Rotating banker needs 2+ players');
    }
    if (minBet <= 0 || maxBet < minBet) {
      throw ArgumentError('Bad bet limits');
    }
  }

  Player? get banker =>
      bankerMode == BankerMode.rotating ? players[_bankerIndex] : null;

  List<Bet> get currentBets => List.unmodifiable(_bets);

  Player playerById(String id) => players.firstWhere(
        (p) => p.id == id,
        orElse: () => throw BetException('Unknown player $id'),
      );

  /// Puts coins on the board (deducted right away, like real chips).
  void placeBet(String playerId, String option, int amount) {
    final player = playerById(playerId);
    if (banker?.id == playerId) {
      throw const BetException('Banker cannot bet this round');
    }
    if (!rules.isValidOption(option)) {
      throw BetException('Invalid option "$option" for ${rules.name}');
    }
    if (amount < minBet || amount > maxBet) {
      throw BetException('Bet must be between $minBet and $maxBet');
    }
    if (player.coins < amount) {
      throw const BetException('Not enough coins');
    }
    player.coins -= amount;
    _bets.add(Bet(playerId: playerId, option: option, amount: amount));
  }

  /// Takes back all of a player's bets before the roll.
  void clearBets(String playerId) {
    final player = playerById(playerId);
    _bets.removeWhere((b) {
      if (b.playerId != playerId) return false;
      player.coins += b.amount;
      return true;
    });
  }

  RoundOutcome rollAndSettle() {
    if (_bets.isEmpty) throw StateError('No bets placed');

    final dice = roller.roll();
    final owed = [for (final b in _bets) rules.payoutFor(b, dice)];
    final bankerPlayer = banker;
    var paid = owed;
    var bust = false;

    if (bankerPlayer != null) {
      // Banker collects every stake, then pays the winners.
      final stakes = _bets.fold<int>(0, (s, b) => s + b.amount);
      final totalOwed = owed.fold<int>(0, (s, p) => s + p);
      final available = bankerPlayer.coins + stakes;
      if (totalOwed > available) {
        // Banker can't cover everything: winners share what's there.
        bust = true;
        paid = [for (final p in owed) p * available ~/ totalOwed];
      }
      final totalPaid = paid.fold<int>(0, (s, p) => s + p);
      bankerPlayer.coins = available - totalPaid;
    }

    final results = <BetResult>[];
    final net = <String, int>{for (final p in players) p.id: 0};
    for (var i = 0; i < _bets.length; i++) {
      final bet = _bets[i];
      final r = BetResult(bet, paid[i]);
      results.add(r);
      playerById(bet.playerId).coins += r.payout;
      net[bet.playerId] = net[bet.playerId]! + r.net;
      if (bankerPlayer != null) {
        net[bankerPlayer.id] = net[bankerPlayer.id]! - r.net;
      }
    }

    final outcome = RoundOutcome(
      dice: dice,
      results: results,
      netByPlayer: net,
      bankerId: bankerPlayer?.id,
      bankerBust: bust,
    );
    history.add(outcome);
    if (history.length > historyLimit) history.removeAt(0);

    _bets.clear();
    if (bankerPlayer != null) {
      _bankerIndex = (_bankerIndex + 1) % players.length;
    }
    return outcome;
  }
}
