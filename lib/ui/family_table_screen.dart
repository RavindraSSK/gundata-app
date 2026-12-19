import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/engine.dart';
import 'board_themes.dart';
import 'sound_fx.dart';
import 'theme.dart';
import 'widgets/dice_view.dart';
import 'widgets/effects.dart';
import 'widgets/game_widgets.dart';
import 'widgets/juice.dart';

enum _Phase { betting, rolling, result }

/// Pass-and-play: 2-8 players on one phone, each bets on their turn.
class FamilyTableScreen extends StatefulWidget {
  final RulePack rules;
  final BoardTheme boardTheme;
  final List<String> names;
  final bool rotatingBanker;

  const FamilyTableScreen({
    super.key,
    required this.rules,
    required this.boardTheme,
    required this.names,
    this.rotatingBanker = true,
  });

  @override
  State<FamilyTableScreen> createState() => _FamilyTableScreenState();
}

class _FamilyTableScreenState extends State<FamilyTableScreen> {
  static const List<int> chips = [10, 25, 50, 100];

  final Random _rng = Random();
  late final List<Player> _players;
  late final GameTable _table;

  int _chip = 10;
  _Phase _phase = _Phase.betting;
  List<Player> _order = []; // who bets this round, in turn order
  int _turn = 0;
  String? _roundBanker;
  int _round = 0;

  List<int> _dice = [1, 2, 3, 4, 5, 6];
  int _landed = 6;
  int _tick = 0;
  RoundOutcome? _last;
  Map<String, int>? _frozen;

  bool _celebrate = false;
  String? _burstName;
  int _burstAmount = 0;
  Timer? _timer;
  Timer? _burstTimer;
  Timer? _fxTimer;

  bool get _isClassic => widget.rules is ClassicRules;
  BoardTheme get _theme => _isClassic ? widget.boardTheme : kNumbersTheme;
  Player? get _current =>
      _phase == _Phase.betting && _turn < _order.length ? _order[_turn] : null;

  @override
  void initState() {
    super.initState();
    _players = [
      for (var i = 0; i < widget.names.length; i++)
        Player(id: 'p$i', name: widget.names[i], coins: 1000),
    ];
    _table = GameTable(
      rules: widget.rules,
      players: _players,
      bankerMode:
          widget.rotatingBanker ? BankerMode.rotating : BankerMode.house,
    );
    _startRound();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _burstTimer?.cancel();
    _fxTimer?.cancel();
    super.dispose();
  }

  // ---------- flow ----------

  void _startRound() {
    _roundBanker = _table.banker?.id;
    _order = _players
        .where((p) => p.id != _roundBanker && p.coins >= _table.minBet)
        .toList();
    _turn = 0;
    _phase = _Phase.betting;
  }

  int _coins(Player p) => _frozen?[p.id] ?? p.coins;

  int _betOf(String playerId, String option) => _table.currentBets
      .where((b) => b.playerId == playerId && b.option == option)
      .fold(0, (s, b) => s + b.amount);

  int _totalOn(String option) => _table.currentBets
      .where((b) => b.option == option)
      .fold(0, (s, b) => s + b.amount);

  List<Player> _bettorsOn(String option) => _players
      .where((p) => _table.currentBets
          .any((b) => b.playerId == p.id && b.option == option))
      .toList();

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(msg), duration: const Duration(milliseconds: 1200)));
  }

  void _bet(String option) {
    final p = _current;
    if (p == null) return;
    try {
      _table.placeBet(p.id, option, _chip);
    } on BetException catch (e) {
      _snack(e.message);
      return;
    }
    HapticFeedback.selectionClick();
    SoundFx.chip();
    setState(() {});
  }

  void _clearMine() {
    final p = _current;
    if (p == null) return;
    setState(() => _table.clearBets(p.id));
  }

  void _done() => setState(() => _turn++);

  void _roll() {
    if (_table.currentBets.isEmpty) {
      _snack('Nobody has bet yet');
      return;
    }
    _frozen = {for (final p in _players) p.id: p.coins};
    final outcome = _table.rollAndSettle();
    _round++;
    setState(() {
      _phase = _Phase.rolling;
      _landed = 0;
      _tick = 0;
      _celebrate = false;
      _burstName = null;
    });
    HapticFeedback.lightImpact();
    SoundFx.roll();

    _timer = Timer.periodic(const Duration(milliseconds: 70), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      _tick++;
      final landNow = _tick >= 12 && _tick.isEven && _landed < 6;
      if (landNow) {
        HapticFeedback.selectionClick();
        SoundFx.land();
      }
      setState(() {
        if (landNow) _landed++;
        _dice = [
          for (var i = 0; i < 6; i++)
            i < _landed ? outcome.dice[i] : _rng.nextInt(6) + 1,
        ];
      });
      if (_landed == 6 && _tick >= 28) {
        t.cancel();
        _reveal(outcome);
      }
    });
  }

  void _reveal(RoundOutcome o) {
    String? bestId;
    var best = 0;
    o.netByPlayer.forEach((id, n) {
      if (id != o.bankerId && n > best) {
        best = n;
        bestId = id;
      }
    });
    setState(() {
      _phase = _Phase.result;
      _frozen = null;
      _last = o;
      _dice = o.dice;
      _celebrate = best > 0;
      if (best > 0) {
        _burstName = _players.firstWhere((p) => p.id == bestId).name;
        _burstAmount = best;
      }
    });
    if (best > 0) {
      HapticFeedback.heavyImpact();
      SoundFx.win();
    }
    _burstTimer?.cancel();
    _burstTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _burstName = null);
    });
    _fxTimer?.cancel();
    _fxTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _celebrate = false);
    });
  }

  void _nextRound() => setState(_startRound);

  void _refillBroke() => setState(() {
        for (final p in _players) {
          if (p.coins < _table.minBet) p.coins += 500;
        }
        _startRound();
      });

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(gradient: kBackground),
            child: Stack(
              children: [
                const Positioned.fill(child: AmbientSky()),
                SafeArea(
                  child: Column(
                    children: [
                      _header(),
                      _playersStrip(),
                      _diceMat(),
                      _banner(),
                      Expanded(child: _board()),
                      _controls(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_celebrate)
            Positioned.fill(
              child: Confetti(key: ValueKey('confetti-$_round'), seed: _round),
            ),
          if (_burstName != null)
            Positioned.fill(child: _winnerBurst()),
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(
                'Family • ${widget.rules.name}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: GColors.turmeric,
                    fontSize: 17,
                    fontWeight: FontWeight.w900),
              ),
            ),
            Text('Round ${_round + (_phase == _Phase.betting ? 1 : 0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ],
        ),
      );

  Widget _playersStrip() {
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        children: [
          for (var i = 0; i < _players.length; i++) _playerChip(i),
        ],
      ),
    );
  }

  Widget _playerChip(int i) {
    final p = _players[i];
    final isTurn = _current?.id == p.id;
    final isBanker = p.id == _roundBanker;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: isTurn
            ? GColors.turmeric.withValues(alpha: 0.25)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isTurn ? GColors.turmeric : Colors.transparent, width: 2),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PlayerBadge(
            name: p.name,
            coins: _coins(p),
            ring: kPlayerColors[i % kPlayerColors.length],
            net: _phase == _Phase.result ? _last?.netByPlayer[p.id] : null,
            popKey: _round,
          ),
          if (isBanker)
            const Positioned(
              left: 4,
              top: -4,
              child: Text('👑', style: TextStyle(fontSize: 18)),
            ),
        ],
      ),
    );
  }

  Widget _diceMat() {
    final rolling = _phase == _Phase.rolling;
    final shake = rolling
        ? Offset(sin(_tick * 1.9) * 3, cos(_tick * 2.7) * 2)
        : Offset.zero;
    return Transform.translate(
      offset: shake,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          gradient: const RadialGradient(
            colors: [Color(0xFF388E3C), GColors.felt],
            radius: 1.2,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: GColors.turmeric, width: 3),
          boxShadow: const [
            BoxShadow(
                color: Colors.black54, blurRadius: 12, offset: Offset(0, 6)),
          ],
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [for (var i = 0; i < 6; i++) _die(i)],
        ),
      ),
    );
  }

  Widget _die(int i) {
    final d = _dice[i];
    final landed = i < _landed;
    final rolling = _phase == _Phase.rolling;
    final art = _theme.art(d);
    final hit = _phase == _Phase.result &&
        _isClassic &&
        _last != null &&
        ClassicRules.countMatches(d, _last!.dice) >= 2;
    final face = TumblingDie(
      value: d,
      size: 42,
      tumbling: rolling && !landed,
      seed: _round * 1009 + i * 97 + _tick,
      landKey: 'land-$_round-$i',
      highlight: hit,
      picture: art == null ? null : FaceArtView(art: art, size: 30),
    );
    return AnimatedScale(
      scale: hit ? 1.15 : 1.0,
      duration: const Duration(milliseconds: 300),
      child: face,
    );
  }

  Widget _banner() {
    String text;
    List<Color> colors = const [Colors.white12, Colors.white10];
    switch (_phase) {
      case _Phase.betting:
        final p = _current;
        if (_order.isEmpty) {
          text = 'Everyone is out of coins!';
        } else if (p != null) {
          text = "🎯 ${p.name}'s turn — place bets";
          colors = const [Color(0xFFFFB300), Color(0xFFE65100)];
        } else {
          text = 'All bets placed — ROLL! 🎲';
          colors = const [Color(0xFF00E676), Color(0xFF00897B)];
        }
      case _Phase.rolling:
        text = 'Rolling…';
      case _Phase.result:
        text = _resultSummary();
        colors = const [Color(0xFF7C4DFF), Color(0xFF311B92)];
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(
        scale: Tween(begin: 0.85, end: 1.0).animate(a),
        child: FadeTransition(opacity: a, child: c),
      ),
      child: Container(
        key: ValueKey(text),
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800)),
      ),
    );
  }

  String _resultSummary() {
    final o = _last;
    if (o == null) return '';
    if (!_isClassic) {
      final t = BazarRules.total(o.dice);
      final side =
          t <= 20 ? 'CHINNA BAZAR' : (t >= 22 ? 'PEDDA BAZAR' : 'HOUSE');
      return 'Total $t → $side wins';
    }
    final hits = [
      for (var f = 1; f <= 6; f++)
        if (ClassicRules.countMatches(f, o.dice) >= 2)
          '${_theme.art(f)?.emoji ?? f} ×${ClassicRules.countMatches(f, o.dice)}',
    ];
    return hits.isEmpty ? 'No pairs — banker wins!' : hits.join('   ');
  }

  Widget _board() {
    if (_isClassic) {
      return GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.0,
        children: [
          for (var i = 1; i <= 6; i++)
            _theme.isNumbers
                ? _tile('$i', '$i', 46)
                : _tile('$i', _theme.art(i)!.label, 12,
                    art: FaceArtView(art: _theme.art(i)!, size: 44)),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(child: _tile(BazarRules.chinna, 'Chinna\nBazar', 28)),
          const SizedBox(width: 12),
          Expanded(child: _tile(BazarRules.pedda, 'Pedda\nBazar', 28)),
        ],
      ),
    );
  }

  Widget _tile(String option, String title, double size, {Widget? art}) {
    final current = _current;
    final total = _totalOn(option);
    final bettors = _bettorsOn(option);
    String? subtitle;
    if (bettors.isNotEmpty) {
      subtitle =
          '${bettors.map((p) => p.name[0]).join('·')}  🪙$total';
    }

    String? badge;
    var glow = false;
    var dim = false;
    if (_phase == _Phase.result && _last != null) {
      final hit = widget.rules.payoutFor(
              Bet(playerId: '_', option: option, amount: 1), _last!.dice) >
          0;
      if (hit) {
        badge = _isClassic
            ? '×${ClassicRules.countMatches(int.parse(option), _last!.dice)}'
            : 'WIN';
      }
      glow = hit && _last!.results.any((r) => r.bet.option == option);
      dim = !hit;
      final roundBets = _last!.results
          .where((r) => r.bet.option == option)
          .map((r) => r.bet.playerId)
          .toSet();
      subtitle = roundBets.isEmpty
          ? null
          : _players
              .where((p) => roundBets.contains(p.id))
              .map((p) => p.name[0])
              .join('·');
    }

    return NumberTile(
      key: ValueKey('tile-$option'),
      option: option,
      title: title,
      subtitle: subtitle,
      art: art,
      titleSize: size,
      myBet: current == null ? 0 : _betOf(current.id, option),
      badge: badge,
      glow: glow,
      dim: dim,
      onTap: () => _bet(option),
    );
  }

  Widget _controls() {
    Widget body;
    final current = _current;
    if (_phase == _Phase.betting && _order.isEmpty) {
      body = GoldButton(
        label: 'GIVE EVERYONE 500 🪙',
        onPressed: _refillBroke,
      );
    } else if (_phase == _Phase.betting && current != null) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in chips)
                CoinChip(
                  value: c,
                  selected: _chip == c,
                  onTap: () => setState(() => _chip = c),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                height: 58,
                child: OutlinedButton(
                  onPressed: _clearMine,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38, width: 2),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('CLEAR',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GoldButton(label: 'DONE ✓', onPressed: _done),
              ),
            ],
          ),
        ],
      );
    } else if (_phase == _Phase.betting) {
      body = GoldButton(label: 'ROLL 🎲', onPressed: _roll);
    } else if (_phase == _Phase.rolling) {
      body = const GoldButton(label: 'ROLLING…', onPressed: null);
    } else {
      body = GoldButton(label: 'NEXT ROUND ▶', onPressed: _nextRound);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF2A0A0A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10)],
      ),
      child: body,
    );
  }

  Widget _winnerBurst() => IgnorePointer(
        child: Container(
          color: Colors.black.withValues(alpha: 0.25),
          alignment: Alignment.center,
          child: PopIn(
            key: ValueKey('winner-$_round'),
            duration: const Duration(milliseconds: 900),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🏆 $_burstName',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        shadows: [
                          Shadow(color: GColors.marigold, blurRadius: 20)
                        ])),
                Text('+$_burstAmount',
                    style: const TextStyle(
                        color: GColors.turmeric,
                        fontSize: 64,
                        fontWeight: FontWeight.w900,
                        shadows: [
                          Shadow(color: GColors.marigold, blurRadius: 24),
                          Shadow(
                              color: Colors.black87,
                              blurRadius: 6,
                              offset: Offset(3, 4)),
                        ])),
              ],
            ),
          ),
        ),
      );
}
