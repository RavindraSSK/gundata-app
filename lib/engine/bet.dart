/// One bet placed on the board: [amount] coins on [option].
///
/// [option] is a face ("1".."6") in Classic mode, or "chinna"/"pedda"
/// in Bazar mode.
class Bet {
  final String playerId;
  final String option;
  final int amount;

  const Bet({
    required this.playerId,
    required this.option,
    required this.amount,
  });

  @override
  String toString() => 'Bet($playerId, $option, $amount)';
}

/// What happened to one bet after the dice landed.
class BetResult {
  final Bet bet;

  /// Coins handed back to the player. 0 = lost. On a win this
  /// includes the original stake.
  final int payout;

  const BetResult(this.bet, this.payout);

  bool get won => payout > 0;

  /// Profit (+) or loss (-) for the player on this bet.
  int get net => payout - bet.amount;
}

/// Thrown when a bet breaks the table rules.
class BetException implements Exception {
  final String message;
  const BetException(this.message);

  @override
  String toString() => 'BetException: $message';
}
