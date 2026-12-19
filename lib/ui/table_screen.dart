import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../engine/engine.dart';
import 'board_themes.dart';
import 'sound_fx.dart';
import 'theme.dart';
import 'wallet.dart';
import 'widgets/dice_view.dart';
import 'widgets/effects.dart';
import 'widgets/game_widgets.dart';
import 'widgets/juice.dart';

enum _Mood { neutral, win, loss }

/// Solo table: you + 4 bots, the game is the banker.
class TableScreen extends StatefulWidget {
  final RulePack rules;
  final BoardTheme boardTheme;
  const TableScreen({
    super.key,
    required this.rules,
    this.boardTheme = kNumbersTheme,
  });

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  static const String me = 'you';
  static const List<int> chips = [10, 25, 50, 100];
  static const List<Color> _rings = [
    Color(0xFF42A5F5),
    Color(0xFFFF7043),
    Color(0xFF66BB6A),
    Color(0xFFBA68C8),
  ];

  final Random _rng = Random();
  final List<Player> _players = [];
  final Map<String, BotStrategy> _strategies = {};
  late final GameTable _table;

  int _chip = 10;
  List<int> _dice = [1, 2, 3, 4, 5, 6];
  bool _rolling = false;
  bool _showResult = false;
  RoundOutcome? _last;
  Map<String, int>? _frozenCoins; // hides results until dice stop
  String _message = 'Pick a chip, tap a number to bet';
  _Mood _mood = _Mood.neutral;
  Timer? _timer;
  Timer? _burstTimer;
  Timer? _fxTimer;

  // Animation state
  int _round = 0; // bumps every roll, re-triggers pop animations
  int _tick = 0;
  int _landed = 6; // dice that have stopped this roll
  bool _celebrate = false;
  int? _burst; // "+150" amount while the burst is on screen
  bool _jackpot = false;

  // Shake-to-roll + juice
  bool _shaking = false;
  bool _bowlDown = false;
  bool _slowMo = false;
  Timer? _shakeTimer;
  Timer? _releaseTimer;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  final CoinFlights _flights = CoinFlights();
  final GlobalKey _layerKey = GlobalKey();
  final GlobalKey _walletKey = GlobalKey();
  final Map<String, GlobalKey> _tileKeys = {};
  final Map<int, GlobalKey> _chipKeys = {for (final c in chips) c: GlobalKey()};

  bool get _isClassic => widget.rules is ClassicRules;
  // Pictures only in Classic; Bazar needs numbers to add up.
  BoardTheme get _theme => _isClassic ? widget.boardTheme : kNumbersTheme;
  Player get _you => _players.first;

  @override
  void initState() {
    super.initState();
    _players.add(Player(id: me, name: 'You', coins: 1000));
    for (final p in BotPersonality.values) {
      _players.add(
          Player(id: p.name, name: kBotNames[p]!, coins: 1000, isBot: true));
      _strategies[p.name] = BotStrategy.of(p);
    }
    _table = GameTable(rules: widget.rules, players: _players);
    Wallet.load().then((c) {
      if (mounted) setState(() => _you.coins = c);
    });
    _listenForPhoneShake();
  }

  void _listenForPhoneShake() {
    if (!Juice.sensors) return;
    try {
      _accelSub = userAccelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        (e) {
          final force = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
          if (force > 14) _onPhoneShake();
        },
        onError: (_) {},
        cancelOnError: true,
      );
    } catch (_) {
      // no motion sensor (e.g. desktop browser) — buttons still work
    }
  }

  void _onPhoneShake() {
    if (_rolling || _myTotalBet == 0) return;
    if (!_shaking) _startShake();
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(milliseconds: 450), _release);
  }

  @override
  void dispose() {
    _shakeTimer?.cancel();
    _releaseTimer?.cancel();
    _accelSub?.cancel();
    _flights.dispose();
    _timer?.cancel();
    _burstTimer?.cancel();
    _fxTimer?.cancel();
    super.dispose();
  }

  // ---------- game actions ----------

  int _coins(Player p) => _frozenCoins?[p.id] ?? p.coins;

  int _myBetOn(String option) => _table.currentBets
      .where((b) => b.playerId == me && b.option == option)
      .fold(0, (s, b) => s + b.amount);

  int get _myTotalBet => _table.currentBets
      .where((b) => b.playerId == me)
      .fold(0, (s, b) => s + b.amount);

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(msg), duration: const Duration(milliseconds: 1200)));
  }

  void _bet(String option) {
    if (_rolling) return;
    try {
      _table.placeBet(me, option, _chip);
    } on BetException catch (e) {
      _snack(e.message);
      return;
    }
    SoundFx.chip();
    final from = centerIn(_chipKeys[_chip]!, _layerKey);
    final to = centerIn(_tileKeys[option] ?? GlobalKey(), _layerKey);
    if (from != null && to != null) _flights.launch(from, to);
    setState(() {
      _showResult = false;
      _mood = _Mood.neutral;
      _message = 'Total bet: 🪙 $_myTotalBet';
    });
  }

  void _clear() {
    if (_rolling) return;
    setState(() {
      _table.clearBets(me);
      _mood = _Mood.neutral;
      _message = 'Bets cleared';
    });
  }

  // Tap ROLL: a short shake, then throw.
  void _tapRoll() {
    if (!_startShake()) return;
    _releaseTimer?.cancel();
    _releaseTimer = Timer(const Duration(milliseconds: 650), _release);
  }

  /// Bowl comes down over the dice and rattles. Returns false if not allowed.
  bool _startShake() {
    if (_rolling || _shaking) return false;
    if (_myTotalBet == 0) {
      _snack('Tap a number to place a bet first');
      return false;
    }
    setState(() {
      _shaking = true;
      _bowlDown = true;
      _showResult = false;
      _mood = _Mood.neutral;
      _message = '🥣 Shaking the gundu…';
    });
    SoundFx.roll();
    _shakeTimer?.cancel();
    _shakeTimer = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (t.tick % 3 == 0) HapticFeedback.selectionClick();
      setState(() => _tick++);
    });
    return true;
  }

  /// Bowl lifts, dice spill out.
  void _release() {
    if (!_shaking) return;
    _shakeTimer?.cancel();
    _releaseTimer?.cancel();
    _shaking = false;
    _roll();
  }

  void _roll() {
    if (_rolling) return;
    for (final p in _players.where((p) => p.isBot)) {
      placeBotBets(_table, p, _strategies[p.id]!, rng: _rng);
    }
    final myBets =
        _table.currentBets.where((b) => b.playerId == me).toList();
    _frozenCoins = {for (final p in _players) p.id: p.coins};
    final outcome = _table.rollAndSettle();
    _round++;

    // Near-miss: does the LAST die decide what I win?
    int myPayout(List<int> dice) => myBets.fold(
        0, (s, b) => s + widget.rules.payoutFor(b, dice));
    final firstFive = outcome.dice.sublist(0, 5);
    final decisive = {
      for (var v = 1; v <= 6; v++) myPayout([...firstFive, v]),
    }.length > 1;
    final lastLandTick = decisive ? 34 : 18;

    setState(() {
      _rolling = true;
      _bowlDown = false;
      _showResult = false;
      _slowMo = false;
      _landed = 0;
      _tick = 0;
      _celebrate = false;
      _burst = null;
      _mood = _Mood.neutral;
      _message = 'Rolling…';
    });
    HapticFeedback.lightImpact();

    // Dice spill and tumble, land one by one; maybe a slow-mo last die.
    _timer = Timer.periodic(const Duration(milliseconds: 70), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      _tick++;
      final landNow = (_landed < 5 && _tick >= 8 && _tick.isEven) ||
          (_landed == 5 && _tick >= lastLandTick);
      if (landNow) {
        HapticFeedback.selectionClick();
        SoundFx.land();
      }
      final heartbeat = decisive &&
          _landed == 5 &&
          !landNow &&
          _tick > 18 &&
          (_tick - 18) % 5 == 0;
      if (heartbeat) {
        HapticFeedback.heavyImpact();
        SoundFx.heartbeat();
      }
      setState(() {
        if (landNow) _landed++;
        _slowMo = decisive && _landed == 5;
        if (_slowMo) _message = '🤞 Last die decides it…';
        _dice = [
          for (var i = 0; i < 6; i++)
            if (i < _landed)
              outcome.dice[i]
            else if (_slowMo && i == 5 && _tick % 3 != 0)
              _dice[i]
            else
              _rng.nextInt(6) + 1,
        ];
      });
      if (_landed == 6 && _tick >= lastLandTick + 8) {
        t.cancel();
        _reveal(outcome);
      }
    });
  }

  void _reveal(RoundOutcome outcome) {
    final net = outcome.netByPlayer[me] ?? 0;
    final jackpot = _isJackpot(outcome);
    setState(() {
      _rolling = false;
      _showResult = true;
      _frozenCoins = null;
      _last = outcome;
      _jackpot = jackpot;
      _mood = net > 0 ? _Mood.win : (net < 0 ? _Mood.loss : _Mood.neutral);
      _message = _resultText(outcome);
      _celebrate = net > 0;
      _burst = net > 0 ? net : null;
    });
    if (net > 0) {
      HapticFeedback.heavyImpact();
      jackpot ? SoundFx.jackpot() : SoundFx.win();
    } else if (net < 0) {
      HapticFeedback.mediumImpact();
      SoundFx.lose();
    }
    Wallet.save(_you.coins);
    // Winnings fly from the winning tiles into your wallet.
    if (net > 0) {
      Future.delayed(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        final to = centerIn(_walletKey, _layerKey);
        for (final r in outcome.results.where(
            (r) => r.bet.playerId == me && r.won)) {
          final from = centerIn(_tileKeys[r.bet.option] ?? GlobalKey(), _layerKey);
          if (from != null && to != null) {
            _flights.launch(from, to, count: (2 + r.net ~/ 40).clamp(2, 10));
          }
        }
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) SoundFx.coin();
        });
      });
    }
    _burstTimer?.cancel();
    _burstTimer = Timer(Duration(milliseconds: jackpot ? 2600 : 1500), () {
      if (mounted) setState(() => _burst = null);
    });
    _fxTimer?.cancel();
    _fxTimer = Timer(Duration(milliseconds: jackpot ? 3500 : 2500), () {
      if (mounted) setState(() => _celebrate = false);
    });
  }

  bool _isJackpot(RoundOutcome o) =>
      _isClassic &&
      o.results.any((r) =>
          r.bet.playerId == me &&
          ClassicRules.countMatches(int.parse(r.bet.option), o.dice) == 6);

  bool get _iWonSomething =>
      _last != null &&
      _last!.results.any((r) => r.bet.playerId == me && r.won);

  int _wonOn(String option) => _last == null
      ? 0
      : _last!.results
          .where((r) => r.bet.playerId == me && r.bet.option == option && r.won)
          .fold(0, (s, r) => s + r.net);

  String _resultText(RoundOutcome o) {
    final net = o.netByPlayer[me] ?? 0;
    final jackpot = _isJackpot(o);
    final total = _isClassic ? '' : '  •  Total ${BazarRules.total(o.dice)}';
    if (jackpot) return '🎉 JACKPOT! +$net coins';
    if (net > 0) return 'You won +$net coins! 🎉$total';
    if (net < 0) return 'You lost ${-net} coins$total';
    return 'No change$total';
  }

  bool _isWinningDie(int face) =>
      _isClassic &&
      _showResult &&
      _last != null &&
      _last!.results
          .any((r) => r.bet.playerId == me && r.bet.option == '$face') &&
      ClassicRules.countMatches(face, _last!.dice) >= 2;

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          CameraShake(
            active: _jackpot && _showResult,
            shakeKey: 'cam-$_round',
            child: Container(
              decoration: const BoxDecoration(gradient: kBackground),
              child: Stack(
                children: [
                  const Positioned.fill(child: AmbientSky()),
                  SafeArea(
                    child: Column(
                      children: [
                        _header(),
                        _botsRow(),
                        _diceMat(),
                        _resultBanner(),
                        Expanded(child: _board()),
                        _historyStrip(),
                        _controls(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: CoinFlightLayer(key: _layerKey, flights: _flights),
          ),
          if (_jackpot && _burst != null)
            Positioned.fill(child: GoldFlash(flashKey: 'flash-$_round')),
          if (_celebrate)
            Positioned.fill(
              child: Confetti(
                  key: ValueKey('confetti-$_round'),
                  seed: _round,
                  jackpot: _jackpot),
            ),
          if (_burst != null)
            Positioned.fill(
              child: WinBurst(
                  key: ValueKey('burst-$_round'),
                  amount: _burst!,
                  jackpot: _jackpot),
            ),
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(
                widget.rules.name,
                style: const TextStyle(
                  color: GColors.turmeric,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            KeyedSubtree(
              key: _walletKey,
              child: AnimatedCoins(value: _coins(_you)),
            ),
          ],
        ),
      );

  Widget _botsRow() {
    final bots = _players.where((p) => p.isBot).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < bots.length; i++)
            PlayerBadge(
              name: bots[i].name,
              coins: _coins(bots[i]),
              ring: _rings[i % _rings.length],
              net: _showResult ? _last?.netByPlayer[bots[i].id] : null,
              popKey: _round,
            ),
        ],
      ),
    );
  }

  Widget _diceMat() {
    final shake = (_rolling || _shaking)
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
          border: Border.all(
            color: _mood == _Mood.win ? Colors.white : GColors.turmeric,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: _mood == _Mood.win
                  ? GColors.turmeric.withValues(alpha: 0.7)
                  : Colors.black54,
              blurRadius: _mood == _Mood.win ? 24 : 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                AnimatedOpacity(
                  opacity: _bowlDown ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (var i = 0; i < 6; i++) _die(i)],
                  ),
                ),
                Positioned(
                  bottom: -8,
                  child: GunduBowl(
                    visible: _bowlDown,
                    shaking: _shaking,
                    tick: _tick,
                  ),
                ),
              ],
            ),
            if (_showResult && _last != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: PopIn(
                  key: ValueKey('summary-$_round'),
                  child: _rollSummary(_last!),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _die(int i) {
    final d = _dice[i];
    final landed = i < _landed;
    final win = _isWinningDie(d);
    final dim = _isClassic && _showResult && _iWonSomething && !win;
    final art = _theme.art(d);
    final tumbling = _rolling && !landed;
    final slowLast = _slowMo && i == 5;
    final face = TumblingDie(
      value: d,
      size: 42,
      tumbling: tumbling,
      seed: _round * 1009 + i * 97 + (slowLast ? _tick ~/ 3 : _tick),
      landKey: 'land-$_round-$i',
      highlight: win,
      picture: art == null ? null : FaceArtView(art: art, size: 30),
    );
    return AnimatedScale(
      scale: slowLast ? 1.35 : 1.0,
      duration: const Duration(milliseconds: 250),
      child: AnimatedOpacity(
        opacity: dim ? 0.35 : 1,
        duration: const Duration(milliseconds: 300),
        child: AnimatedSlide(
          offset: win ? const Offset(0, -0.12) : Offset.zero,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutBack,
          child: AnimatedScale(
            scale: win ? 1.18 : 1.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            child: face,
          ),
        ),
      ),
    );
  }

  /// "3 ×3  •  5 ×2" for Classic, "Total 27 → PEDDA BAZAR" for Bazar.
  Widget _rollSummary(RoundOutcome o) {
    if (!_isClassic) {
      final t = BazarRules.total(o.dice);
      final side = t <= 20
          ? 'CHINNA BAZAR'
          : (t >= 22 ? 'PEDDA BAZAR' : 'HOUSE WINS');
      final colors = t <= 20
          ? kOptionColors['chinna']!
          : (t >= 22 ? kOptionColors['pedda']! : const [Colors.grey, Colors.black54]);
      return _pill('Total $t  →  $side', colors);
    }
    final pairs = <MapEntry<int, int>>[
      for (var f = 1; f <= 6; f++)
        if (ClassicRules.countMatches(f, o.dice) >= 2)
          MapEntry(f, ClassicRules.countMatches(f, o.dice)),
    ]..sort((a, b) => b.value.compareTo(a.value));
    if (pairs.isEmpty) {
      return _pill('No pairs this roll', const [Colors.white24, Colors.white10]);
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final e in pairs)
          _pill('${_theme.art(e.key)?.emoji ?? e.key}  ×${e.value}',
              kOptionColors['${e.key}']!),
      ],
    );
  }

  Widget _pill(String text, List<Color> colors) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white70),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14)),
      );

  Widget _resultBanner() {
    final colors = switch (_mood) {
      _Mood.win => const [Color(0xFF00E676), Color(0xFF00897B)],
      _Mood.loss => const [Color(0xFFE53935), Color(0xFF8E0000)],
      _Mood.neutral => const [Colors.white12, Colors.white10],
    };
    return Shake(
      key: ValueKey('shake-$_round-${_mood.name}'),
      active: _mood == _Mood.loss,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (c, a) => ScaleTransition(
          scale: Tween(begin: 0.85, end: 1.0).animate(a),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: Container(
          key: ValueKey(_message),
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(14),
            boxShadow: _mood == _Mood.win
                ? [
                    BoxShadow(
                        color: GColors.win.withValues(alpha: 0.6),
                        blurRadius: 16)
                  ]
                : null,
          ),
          child: Text(
            _message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _board() {
    if (_isClassic) {
      return GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.05,
        children: [
          for (var i = 1; i <= 6; i++)
            _theme.isNumbers
                ? _tile('$i', '$i', null, 52)
                : _tile('$i', _theme.art(i)!.label, null, 13,
                    art: FaceArtView(art: _theme.art(i)!, size: 52)),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
              child: _tile(
                  BazarRules.chinna, 'Chinna\nBazar', 'Total 6 – 20', 30)),
          const SizedBox(width: 12),
          Expanded(
              child: _tile(
                  BazarRules.pedda, 'Pedda\nBazar', 'Total 22 – 36', 30)),
        ],
      ),
    );
  }

  Widget _tile(String option, String title, String? subtitle, double size,
      {Widget? art}) {
    String? badge;
    var glow = false;
    var dim = false;
    int? winAmount;
    if (_showResult && _last != null) {
      final won = _wonOn(option);
      var hit = false;
      if (_isClassic) {
        final n = ClassicRules.countMatches(int.parse(option), _last!.dice);
        hit = n >= 2;
        if (hit) badge = '×$n';
      } else {
        hit = _table.rules.payoutFor(
                Bet(playerId: me, option: option, amount: 1), _last!.dice) >
            0;
        if (hit) badge = 'WIN';
      }
      glow = won > 0;
      winAmount = won > 0 ? won : null;
      dim = !hit;
    }
    return KeyedSubtree(
      key: _tileKeys.putIfAbsent(option, () => GlobalKey()),
      child: NumberTile(
      key: ValueKey('tile-$option'),
      option: option,
      title: title,
      subtitle: subtitle,
      art: art,
      titleSize: size,
      myBet: _myBetOn(option),
      badge: badge,
      glow: glow,
      dim: dim,
      winAmount: winAmount,
      onTap: () => _bet(option),
      ),
    );
  }

  Widget _historyStrip() {
    final h = _table.history.reversed.skip(_rolling ? 1 : 0).take(5).toList();
    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          const Center(
            child: Text('✅ Fair rolls:  ',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
          ),
          for (final o in h)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24),
              ),
              child: Center(
                child: Text(
                  _isClassic
                      ? o.dice.join(' ')
                      : '${o.dice.join(' ')} = ${BazarRules.total(o.dice)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _controls() {
    final broke = _you.coins < _table.minBet && _myTotalBet == 0 && !_rolling;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF2A0A0A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in chips)
                KeyedSubtree(
                  key: _chipKeys[c],
                  child: CoinChip(
                    key: ValueKey('chip-$c'),
                    value: c,
                    selected: _chip == c,
                    onTap: () => setState(() => _chip = c),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (broke)
            GoldButton(
              label: 'GET 500 FREE COINS',
              icon: Icons.card_giftcard,
              onPressed: () => setState(() {
                _you.coins += 500;
                Wallet.save(_you.coins);
                SoundFx.coin();
                _mood = _Mood.neutral;
                _message = 'Free 500 coins added! 🎁';
              }),
            )
          else
            Row(
              children: [
                SizedBox(
                  height: 58,
                  child: OutlinedButton(
                    onPressed: _rolling ? null : _clear,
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
                  child: GestureDetector(
                    onLongPressStart: (_) => _startShake(),
                    onLongPressEnd: (_) => _release(),
                    child: GoldButton(
                      label: _rolling
                          ? 'ROLLING…'
                          : (_shaking ? 'SHAKING… 🥣' : 'ROLL 🎲'),
                      onPressed: (_rolling || _shaking) ? null : _tapRoll,
                    ),
                  ),
                ),
              ],
            ),
          if (!broke)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Tap • hold to shake • or shake your phone 📳',
                  style: TextStyle(color: Colors.white54, fontSize: 11)),
            ),
        ],
      ),
    );
  }
}
