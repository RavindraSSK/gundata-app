import 'dart:math';

const int kDiceCount = 6;
const int kFaces = 6;

/// Anything that can roll the 6 dice. Online play will use a server
/// roller; offline v1 uses [SecureDiceRoller].
abstract class DiceRoller {
  List<int> roll();
}

/// Fair roller backed by the OS secure random generator.
class SecureDiceRoller implements DiceRoller {
  final Random _rng;

  /// Pass a seeded [Random] only in tests.
  SecureDiceRoller([Random? rng]) : _rng = rng ?? Random.secure();

  @override
  List<int> roll() =>
      List<int>.generate(kDiceCount, (_) => _rng.nextInt(kFaces) + 1);
}

/// Returns pre-set rolls in order (loops). For tests and tutorials.
class FixedDiceRoller implements DiceRoller {
  final List<List<int>> _rolls;
  int _next = 0;

  FixedDiceRoller(this._rolls) {
    if (_rolls.isEmpty) {
      throw ArgumentError('Need at least one roll');
    }
    for (final r in _rolls) {
      if (r.length != kDiceCount || r.any((f) => f < 1 || f > kFaces)) {
        throw ArgumentError('Invalid roll: $r');
      }
    }
  }

  @override
  List<int> roll() => List<int>.of(_rolls[_next++ % _rolls.length]);
}
