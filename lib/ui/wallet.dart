import 'package:shared_preferences/shared_preferences.dart';

/// The player's solo-mode coins, saved on the phone, plus the daily bonus.
class Wallet {
  static const int startCoins = 1000;
  static const String _coinsKey = 'wallet_coins';
  static const String _lastBonusKey = 'wallet_last_bonus';
  static const String _streakKey = 'wallet_streak';

  static Future<int> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getInt(_coinsKey) ?? startCoins;
    } catch (_) {
      return startCoins;
    }
  }

  static Future<void> save(int coins) async {
    try {
      (await SharedPreferences.getInstance()).setInt(_coinsKey, coins);
    } catch (_) {}
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Gives today's bonus once per day. Returns (bonus, streak) or null if
  /// already claimed today. Streak: 200, 250, 300 … up to 500 on day 7+.
  static Future<({int bonus, int streak})?> claimDailyBonus({
    DateTime? now,
  }) async {
    final p = await SharedPreferences.getInstance();
    final today = _day(now ?? DateTime.now());
    final last = p.getString(_lastBonusKey);
    if (last == today) return null;

    final yesterday =
        _day((now ?? DateTime.now()).subtract(const Duration(days: 1)));
    final streak = last == yesterday ? (p.getInt(_streakKey) ?? 0) + 1 : 1;
    final bonus = 200 + 50 * ((streak - 1).clamp(0, 6));

    final coins = (p.getInt(_coinsKey) ?? startCoins) + bonus;
    await p.setInt(_coinsKey, coins);
    await p.setString(_lastBonusKey, today);
    await p.setInt(_streakKey, streak);
    return (bonus: bonus, streak: streak);
  }
}
