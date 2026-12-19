import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../engine/engine.dart';

/// One player seated in an online room.
class RoomPlayer {
  final String id;
  final String name;
  final int coins;
  final int seat;

  const RoomPlayer({
    required this.id,
    required this.name,
    required this.coins,
    required this.seat,
  });

  factory RoomPlayer.fromMap(String id, Map<String, dynamic> m) => RoomPlayer(
        id: id,
        name: (m['name'] as String?) ?? 'Player',
        coins: (m['coins'] as num?)?.toInt() ?? 0,
        seat: (m['seat'] as num?)?.toInt() ?? 0,
      );
}

/// Snapshot of rooms/{code}.
class Room {
  final String code;
  final String hostId;
  final String mode; // classic | bazar
  final String themeId;
  final String status; // lobby | betting | result | closed
  final String bankerMode; // house | rotating
  final String? bankerId;
  final int round;
  final Map<String, RoomPlayer> players;
  final Map<String, Map<String, int>> bets; // uid -> option -> amount
  final Map<String, bool> ready;
  final List<int> dice;
  final Map<String, int> results; // uid -> net this round
  final Map<String, ({String emoji, int at})> reactions; // uid -> latest

  const Room({
    required this.code,
    required this.hostId,
    required this.mode,
    required this.themeId,
    required this.status,
    required this.bankerMode,
    required this.bankerId,
    required this.round,
    required this.players,
    required this.bets,
    required this.ready,
    required this.dice,
    required this.results,
    this.reactions = const {},
  });

  factory Room.fromMap(Map<String, dynamic> d) {
    Map<String, dynamic> map(Object? o) =>
        o is Map ? Map<String, dynamic>.from(o) : <String, dynamic>{};
    final players = map(d['players']).map(
      (k, v) => MapEntry(k, RoomPlayer.fromMap(k, map(v))),
    );
    final bets = map(d['bets']).map(
      (k, v) => MapEntry(
        k,
        map(v).map((o, a) => MapEntry(o, (a as num?)?.toInt() ?? 0)),
      ),
    );
    return Room(
      code: d['code'] as String? ?? '',
      hostId: d['hostId'] as String? ?? '',
      mode: d['mode'] as String? ?? 'classic',
      themeId: d['themeId'] as String? ?? 'numbers',
      status: d['status'] as String? ?? 'lobby',
      bankerMode: d['bankerMode'] as String? ?? 'house',
      bankerId: d['bankerId'] as String?,
      round: (d['round'] as num?)?.toInt() ?? 0,
      players: players,
      bets: bets,
      ready: map(d['ready']).map((k, v) => MapEntry(k, v == true)),
      dice: ((d['dice'] as List?) ?? const [1, 2, 3, 4, 5, 6])
          .map((e) => (e as num).toInt())
          .toList(),
      results: map(d['results'])
          .map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      reactions: map(d['reactions']).map((k, v) {
        final r = map(v);
        return MapEntry(k, (
          emoji: (r['e'] as String?) ?? '',
          at: (r['t'] as num?)?.toInt() ?? 0,
        ));
      }),
    );
  }

  RulePack get rules => mode == 'bazar' ? BazarRules() : ClassicRules();
  bool get rotating => bankerMode == 'rotating';

  List<RoomPlayer> get seated =>
      players.values.toList()..sort((a, b) => a.seat.compareTo(b.seat));

  /// Players who bet this round (everyone except the banker).
  List<RoomPlayer> get bettors =>
      seated.where((p) => p.id != bankerId).toList();

  int betOf(String uid, String option) => bets[uid]?[option] ?? 0;
  int totalBetOf(String uid) =>
      (bets[uid] ?? const {}).values.fold(0, (s, a) => s + a);
  int totalOn(String option) =>
      bets.values.fold(0, (s, m) => s + (m[option] ?? 0));
  bool get anyBets => bets.values.any((m) => m.values.any((a) => a > 0));
  int get readyCount => bettors.where((p) => ready[p.id] == true).length;
}

/// All Firestore reads/writes for online rooms.
class RoomService {
  static CollectionReference<Map<String, dynamic>> get _rooms =>
      FirebaseFirestore.instance.collection('rooms');

  static const int maxPlayers = 8;
  static const int startCoins = 1000;

  static Future<String> ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) await auth.signInAnonymously();
    return auth.currentUser!.uid;
  }

  static String? get uid => FirebaseAuth.instance.currentUser?.uid;

  static String _newCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // no 0/O, 1/I/L
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  static Stream<Room?> watch(String code) => _rooms.doc(code).snapshots().map(
        (s) => s.exists && s.data() != null ? Room.fromMap(s.data()!) : null,
      );

  static Future<String> createRoom({
    required String name,
    required String mode,
    required String themeId,
    required bool rotatingBanker,
  }) async {
    final me = await ensureSignedIn();
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _newCode();
      final ref = _rooms.doc(code);
      if ((await ref.get()).exists) continue;
      await ref.set({
        'code': code,
        'hostId': me,
        'mode': mode,
        'themeId': themeId,
        'bankerMode': rotatingBanker ? 'rotating' : 'house',
        'bankerId': null,
        'status': 'lobby',
        'round': 0,
        'players': {
          me: {'name': name, 'coins': startCoins, 'seat': 0},
        },
        'bets': <String, dynamic>{},
        'ready': <String, dynamic>{},
        'dice': [1, 2, 3, 4, 5, 6],
        'results': <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
      });
      return code;
    }
    throw Exception('Could not create a room. Please try again.');
  }

  static Future<void> joinRoom({
    required String code,
    required String name,
  }) async {
    final me = await ensureSignedIn();
    final ref = _rooms.doc(code);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Room $code not found');
      final room = Room.fromMap(snap.data()!);
      if (room.status == 'closed') throw Exception('This room has closed');
      if (room.players.containsKey(me)) return; // re-joining
      if (room.players.length >= maxPlayers) {
        throw Exception('Room is full (8 players)');
      }
      final seat = room.players.values.fold(0, (m, p) => max(m, p.seat)) + 1;
      tx.update(ref, {
        FieldPath(['players', me]): {
          'name': name,
          'coins': startCoins,
          'seat': seat,
        },
      });
    });
  }

  // ---------- player actions ----------

  static Future<void> placeBet(String code, String option, int amount) =>
      _rooms.doc(code).update({
        FieldPath(['bets', uid!, option]): FieldValue.increment(amount),
      });

  static Future<void> clearMyBets(String code) => _rooms.doc(code).update({
        FieldPath(['bets', uid!]): FieldValue.delete(),
      });

  static Future<void> react(String code, String emoji) =>
      _rooms.doc(code).update({
        FieldPath(['reactions', uid!]): {
          'e': emoji,
          't': DateTime.now().millisecondsSinceEpoch,
        },
      });

  static Future<void> setReady(String code, bool ready) =>
      _rooms.doc(code).update({
        FieldPath(['ready', uid!]): ready,
      });

  static Future<void> leave(Room room) async {
    final me = uid;
    if (me == null) return;
    final ref = _rooms.doc(room.code);
    if (room.hostId == me) {
      await ref.update({'status': 'closed'});
    } else {
      await ref.update({
        FieldPath(['players', me]): FieldValue.delete(),
        FieldPath(['bets', me]): FieldValue.delete(),
        FieldPath(['ready', me]): FieldValue.delete(),
      });
    }
  }

  // ---------- host actions ----------

  /// Starts the next round: picks the banker, clears bets,
  /// and tops up anyone who is out of coins.
  static Future<void> startRound(Room room) async {
    String? banker;
    if (room.rotating && room.seated.length >= 2) {
      final seats = room.seated;
      final i = seats.indexWhere((p) => p.id == room.bankerId);
      banker = seats[(i + 1) % seats.length].id; // i == -1 -> seat 0
    }
    final updates = <Object, Object?>{
      'status': 'betting',
      'round': room.round + 1,
      'bankerId': banker,
      'bets': <String, dynamic>{},
      'ready': <String, dynamic>{},
      'results': <String, dynamic>{},
    };
    for (final p in room.seated) {
      if (p.coins < 10) {
        updates[FieldPath(['players', p.id, 'coins'])] = p.coins + 500;
      }
    }
    await _rooms.doc(room.code).update(updates);
  }

  /// Host rolls the dice with the shared engine and writes everyone's result.
  static Future<void> rollAndSettle(Room room) async {
    final seats = room.seated;
    final hasBanker = room.bankerId != null &&
        room.players.containsKey(room.bankerId) &&
        seats.length >= 2;
    // Engine rotates from index 0, so put this round's banker first.
    final order = [
      ...seats.where((p) => p.id == room.bankerId),
      ...seats.where((p) => p.id != room.bankerId),
    ];
    final players = [
      for (final p in order) Player(id: p.id, name: p.name, coins: p.coins),
    ];
    final table = GameTable(
      rules: room.rules,
      players: players,
      bankerMode: hasBanker ? BankerMode.rotating : BankerMode.house,
      minBet: 1,
      maxBet: 1000000,
    );
    for (final entry in room.bets.entries) {
      if (entry.key == room.bankerId) continue;
      if (!room.players.containsKey(entry.key)) continue;
      for (final bet in entry.value.entries) {
        if (bet.value <= 0) continue;
        try {
          table.placeBet(entry.key, bet.key, bet.value);
        } on BetException {
          // Ignore bets a player can't cover.
        }
      }
    }
    if (table.currentBets.isEmpty) {
      throw Exception('Nobody has placed a bet yet');
    }
    final outcome = table.rollAndSettle();
    final updates = <Object, Object?>{
      'status': 'result',
      'dice': outcome.dice,
      'results': outcome.netByPlayer,
    };
    for (final p in players) {
      updates[FieldPath(['players', p.id, 'coins'])] = p.coins;
    }
    await _rooms.doc(room.code).update(updates);
  }
}
