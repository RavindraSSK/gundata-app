import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/engine.dart';
import '../ui/board_themes.dart';
import '../ui/sound_fx.dart';
import '../ui/theme.dart';
import '../ui/widgets/dice_view.dart';
import '../ui/widgets/effects.dart';
import '../ui/widgets/game_widgets.dart';
import '../ui/widgets/juice.dart';
import 'room_service.dart';

/// Live online room: lobby -> betting -> result, synced through Firestore.
class RoomScreen extends StatefulWidget {
  final String code;
  const RoomScreen({super.key, required this.code});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  static const List<int> chips = [10, 25, 50, 100];

  final Random _rng = Random();
  late final Stream<Room?> _stream = RoomService.watch(widget.code);
  String? get _me => RoomService.uid;

  int _chip = 10;
  bool _busy = false;

  // Dice reveal animation (runs on every phone when a result arrives).
  int _animRound = -1;
  bool _animating = false;
  bool _revealed = false;
  int _landed = 6;
  int _tick = 0;
  List<int> _dice = [1, 2, 3, 4, 5, 6];
  bool _celebrate = false;
  Timer? _timer;
  Timer? _fxTimer;

  // Floating reactions
  static const List<String> _reactionChoices = ['😂', '🔥', '😭', '🙏', '🎉', 'Rendu! ✌️'];
  final List<FloatingReaction> _floating = [];
  final Map<String, int> _seenReaction = {};
  bool _reactionsPrimed = false;
  int _nextReactionId = 0;
  final Random _reactRng = Random();

  @override
  void dispose() {
    _timer?.cancel();
    _fxTimer?.cancel();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(msg), duration: const Duration(milliseconds: 1600)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- reveal animation ----------

  void _watchForResult(Room room) {
    if (room.status == 'betting' && _revealed) {
      _revealed = false;
    }
    if (room.status != 'result' || room.round == _animRound) return;
    _animRound = room.round;
    final target = List<int>.of(room.dice);
    final myNet = room.results[_me] ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timer?.cancel();
      setState(() {
        _animating = true;
        _revealed = false;
        _landed = 0;
        _tick = 0;
        _celebrate = false;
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
              i < _landed ? target[i] : _rng.nextInt(6) + 1,
          ];
        });
        if (_landed == 6 && _tick >= 28) {
          t.cancel();
          setState(() {
            _animating = false;
            _revealed = true;
            _celebrate = myNet > 0;
          });
          if (myNet > 0) {
            HapticFeedback.heavyImpact();
            SoundFx.win();
          } else if (myNet < 0) {
            SoundFx.lose();
          }
          _fxTimer?.cancel();
          _fxTimer = Timer(const Duration(milliseconds: 2600), () {
            if (mounted) setState(() => _celebrate = false);
          });
        }
      });
    });
  }

  // ---------- reactions ----------

  void _watchReactions(Room room) {
    final fresh = <FloatingReaction>[];
    room.reactions.forEach((uid, r) {
      if ((_seenReaction[uid] ?? 0) >= r.at) return;
      _seenReaction[uid] = r.at;
      if (!_reactionsPrimed) return; // don't replay old ones on open
      final name = uid == _me ? 'You' : (room.players[uid]?.name ?? '');
      fresh.add(FloatingReaction(
          _nextReactionId++, '$name ${r.emoji}', _reactRng.nextDouble()));
    });
    _reactionsPrimed = true;
    if (fresh.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _floating.addAll(fresh));
    });
  }

  Widget _reactionBar(Room room) => SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final e in _reactionChoices)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(e, style: const TextStyle(fontSize: 16)),
                  backgroundColor: Colors.white10,
                  side: const BorderSide(color: Colors.white24),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    RoomService.react(room.code, e).catchError((Object _) {});
                  },
                ),
              ),
          ],
        ),
      );

  // ---------- actions ----------

  void _bet(Room room, String option) {
    final me = _me;
    if (me == null || room.status != 'betting') return;
    if (me == room.bankerId) {
      _snack('You are the banker this round 👑');
      return;
    }
    if (room.ready[me] == true) {
      _snack('You already tapped READY');
      return;
    }
    final coins = room.players[me]?.coins ?? 0;
    if (coins - room.totalBetOf(me) < _chip) {
      _snack('Not enough coins');
      return;
    }
    HapticFeedback.selectionClick();
    SoundFx.chip();
    RoomService.placeBet(room.code, option, _chip)
        .catchError((Object e) => _snack('Bet failed: $e'));
  }

  Future<void> _confirmLeave(Room? room) async {
    if (room == null) {
      Navigator.of(context).pop();
      return;
    }
    final isHost = room.hostId == _me;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave room?'),
        content: Text(isHost
            ? 'You are the host — leaving will close the room for everyone.'
            : 'You can rejoin later with the same code.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Leave')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await RoomService.leave(room);
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  void _copyInvite(Room room) {
    final msg = 'Join my Gundata room 🎲🪁\n'
        'Open the Gundata app → Join Room → enter code: ${room.code}';
    Clipboard.setData(ClipboardData(text: msg));
    _snack('Invite copied — paste it in WhatsApp 📲');
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Room?>(
      stream: _stream,
      builder: (context, snap) {
        final room = snap.data;
        Widget body;
        if (snap.hasError) {
          body = _message('Connection problem 😕\n${snap.error}');
        } else if (room == null) {
          body = snap.connectionState == ConnectionState.waiting
              ? const Center(
                  child: CircularProgressIndicator(color: GColors.turmeric))
              : _message('Room ${widget.code} not found');
        } else if (room.status == 'closed') {
          body = _message('The host closed this room.');
        } else if (_me == null || !room.players.containsKey(_me)) {
          body = _message('You are not in this room any more.');
        } else {
          _watchForResult(room);
          _watchReactions(room);
          body = room.status == 'lobby' ? _lobby(room) : _game(room);
        }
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
                          _header(room),
                          Expanded(child: body),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: ReactionLayer(
                  items: _floating,
                  onDone: (id) {
                    if (mounted) {
                      setState(() => _floating.removeWhere((r) => r.id == id));
                    }
                  },
                ),
              ),
              if (_celebrate)
                Positioned.fill(
                  child: Confetti(
                      key: ValueKey('confetti-$_animRound'), seed: _animRound),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16)),
        ),
      );

  Widget _header(Room? room) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
              onPressed: () => _confirmLeave(room),
            ),
            Expanded(
              child: Text(
                room == null
                    ? 'Room'
                    : 'Room ${room.code}  •  ${room.mode == 'bazar' ? 'Pedda/Chinna' : 'Classic'}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: GColors.turmeric,
                    fontSize: 16,
                    fontWeight: FontWeight.w900),
              ),
            ),
            if (room != null && room.round > 0)
              Text('Round ${room.round}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ],
        ),
      );

  // ---------- lobby ----------

  Widget _lobby(Room room) {
    final isHost = room.hostId == _me;
    final seats = room.seated;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: [
        const Text('ROOM CODE',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white54,
                letterSpacing: 3,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        PopIn(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              gradient: kGoldButton,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                    color: GColors.marigold.withValues(alpha: 0.6),
                    blurRadius: 20),
              ],
            ),
            child: Text(
              room.code,
              key: const ValueKey('room-code'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 44,
                  letterSpacing: 10,
                  fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _copyInvite(room),
          icon: const Icon(Icons.share, color: Colors.white),
          label: const Text('Copy invite for WhatsApp',
              style: TextStyle(color: Colors.white)),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.white38, width: 2),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: const StadiumBorder(),
          ),
        ),
        const SizedBox(height: 24),
        Text('PLAYERS  ${seats.length}/${RoomService.maxPlayers}',
            style: const TextStyle(
                color: Colors.white54,
                letterSpacing: 2,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        for (var i = 0; i < seats.length; i++)
          PopIn(
            key: ValueKey('lobby-${seats[i].id}'),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: kPlayerColors[i % kPlayerColors.length],
                    child: Text(seats[i].name[0],
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      seats[i].id == _me
                          ? '${seats[i].name} (you)'
                          : seats[i].name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (seats[i].id == room.hostId)
                    const Text('⭐ Host',
                        style: TextStyle(color: GColors.turmeric)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        if (isHost)
          GoldButton(
            label: seats.length < 2 ? 'WAITING FOR PLAYERS…' : 'START GAME',
            icon: Icons.play_arrow,
            onPressed: seats.length < 2 || _busy
                ? null
                : () => _run(() => RoomService.startRound(room)),
          )
        else
          const Text('Waiting for the host to start… ⏳',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 15)),
      ],
    );
  }

  // ---------- game ----------

  bool _showResult(Room room) =>
      room.status == 'result' && _revealed && !_animating;

  BoardTheme _theme(Room room) {
    if (room.mode == 'bazar') return kNumbersTheme;
    return kBoardThemes.firstWhere((t) => t.id == room.themeId,
        orElse: () => kNumbersTheme);
  }

  Widget _game(Room room) {
    return Column(
      children: [
        _playersStrip(room),
        _diceMat(room),
        _banner(room),
        Expanded(child: _board(room)),
        _reactionBar(room),
        _controls(room),
      ],
    );
  }

  Widget _playersStrip(Room room) {
    final seats = room.seated;
    final show = _showResult(room);
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        children: [
          for (var i = 0; i < seats.length; i++)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: seats[i].id == _me
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  PlayerBadge(
                    name: seats[i].id == _me ? 'You' : seats[i].name,
                    coins: seats[i].coins,
                    ring: kPlayerColors[i % kPlayerColors.length],
                    net: show ? room.results[seats[i].id] : null,
                    popKey: room.round,
                  ),
                  if (seats[i].id == room.bankerId)
                    const Positioned(
                        left: 4,
                        top: -4,
                        child: Text('👑', style: TextStyle(fontSize: 18))),
                  if (room.status == 'betting' &&
                      room.ready[seats[i].id] == true)
                    const Positioned(
                        right: 6,
                        bottom: 30,
                        child: Text('✅', style: TextStyle(fontSize: 16))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _diceMat(Room room) {
    final theme = _theme(room);
    final dice = _animating
        ? _dice
        : (room.status == 'result' ? room.dice : _dice);
    final show = _showResult(room);
    final shake = _animating
        ? Offset(sin(_tick * 1.9) * 3, cos(_tick * 2.7) * 2)
        : Offset.zero;
    return Transform.translate(
      offset: shake,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          gradient: const RadialGradient(
              colors: [Color(0xFF388E3C), GColors.felt], radius: 1.2),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: GColors.turmeric, width: 3),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 6; i++)
              _die(room, theme, dice[i], i, show),
          ],
        ),
      ),
    );
  }

  Widget _die(Room room, BoardTheme theme, int d, int i, bool show) {
    final landed = i < _landed;
    final hit = show &&
        room.mode != 'bazar' &&
        ClassicRules.countMatches(d, room.dice) >= 2;
    final art = theme.art(d);
    final face = TumblingDie(
      value: d,
      size: 42,
      tumbling: _animating && !landed,
      seed: _animRound * 1009 + i * 97 + _tick,
      landKey: 'land-$_animRound-$i',
      highlight: hit,
      picture: art == null ? null : FaceArtView(art: art, size: 30),
    );
    return AnimatedScale(
      scale: hit ? 1.15 : 1.0,
      duration: const Duration(milliseconds: 300),
      child: face,
    );
  }

  Widget _banner(Room room) {
    final me = _me!;
    String text;
    var colors = const [Colors.white12, Colors.white10];
    if (room.status == 'betting') {
      if (me == room.bankerId) {
        text = '👑 You are the banker — others are betting';
      } else if (room.ready[me] == true) {
        text = '✅ Ready! Waiting for others (${room.readyCount}/${room.bettors.length})';
        colors = const [Color(0xFF00E676), Color(0xFF00897B)];
      } else {
        text = '🎯 Place your bets, then tap READY';
        colors = const [Color(0xFFFFB300), Color(0xFFE65100)];
      }
    } else if (_animating || !_revealed) {
      text = 'Rolling…';
    } else {
      final net = room.results[me] ?? 0;
      if (net > 0) {
        text = 'You won +$net coins! 🎉';
        colors = const [Color(0xFF00E676), Color(0xFF00897B)];
      } else if (net < 0) {
        text = 'You lost ${-net} coins';
        colors = const [Color(0xFFE53935), Color(0xFF8E0000)];
      } else {
        text = room.mode == 'bazar'
            ? 'Total ${BazarRules.total(room.dice)}'
            : 'No change this round';
      }
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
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

  Widget _board(Room room) {
    final theme = _theme(room);
    if (room.mode != 'bazar') {
      return GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.0,
        children: [
          for (var i = 1; i <= 6; i++)
            theme.isNumbers
                ? _tile(room, '$i', '$i', 46)
                : _tile(room, '$i', theme.art(i)!.label, 12,
                    art: FaceArtView(art: theme.art(i)!, size: 44)),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
              child: _tile(room, BazarRules.chinna, 'Chinna\nBazar', 28)),
          const SizedBox(width: 12),
          Expanded(child: _tile(room, BazarRules.pedda, 'Pedda\nBazar', 28)),
        ],
      ),
    );
  }

  Widget _tile(Room room, String option, String title, double size,
      {Widget? art}) {
    final me = _me!;
    final bettors = room.seated
        .where((p) => room.betOf(p.id, option) > 0)
        .map((p) => p.id == me ? 'You' : p.name[0])
        .toList();
    final total = room.totalOn(option);
    String? subtitle =
        bettors.isEmpty ? null : '${bettors.join('·')}  🪙$total';

    String? badge;
    var glow = false;
    var dim = false;
    int? winAmount;
    if (_showResult(room)) {
      final hit = room.rules.payoutFor(
              Bet(playerId: '_', option: option, amount: 1), room.dice) >
          0;
      if (hit) {
        badge = room.mode == 'bazar'
            ? 'WIN'
            : '×${ClassicRules.countMatches(int.parse(option), room.dice)}';
      }
      dim = !hit;
      final myBet = room.betOf(me, option);
      glow = hit && total > 0;
      if (hit && myBet > 0) {
        winAmount = room.rules.payoutFor(
                Bet(playerId: me, option: option, amount: myBet), room.dice) -
            myBet;
      }
    }
    return NumberTile(
      key: ValueKey('tile-$option'),
      option: option,
      title: title,
      subtitle: subtitle,
      art: art,
      titleSize: size,
      myBet: room.betOf(me, option),
      badge: badge,
      glow: glow,
      dim: dim,
      winAmount: winAmount,
      onTap: () => _bet(room, option),
    );
  }

  Widget _controls(Room room) {
    final me = _me!;
    final isHost = room.hostId == me;
    final children = <Widget>[];

    if (room.status == 'betting') {
      final amBanker = me == room.bankerId;
      final amReady = room.ready[me] == true;
      if (!amBanker && !amReady) {
        children.addAll([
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
                  onPressed: () => RoomService.clearMyBets(room.code),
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
                child: GoldButton(
                  label: 'READY ✓',
                  onPressed: () => RoomService.setReady(room.code, true),
                ),
              ),
            ],
          ),
        ]);
      }
      if (isHost) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 10));
        children.add(GoldButton(
          label:
              'ROLL 🎲  (${room.readyCount}/${room.bettors.length} ready)',
          onPressed: !room.anyBets || _busy
              ? null
              : () => _run(() => RoomService.rollAndSettle(room)),
        ));
      } else if (children.isEmpty) {
        children.add(const Text('Waiting for the host to roll… 🎲',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 15)));
      }
    } else {
      // result
      if (isHost) {
        children.add(GoldButton(
          label: 'NEXT ROUND ▶',
          onPressed: _animating || _busy
              ? null
              : () => _run(() => RoomService.startRound(room)),
        ));
      } else {
        children.add(const Text('Waiting for the host to start next round…',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 15)));
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF2A0A0A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}
