import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/theme.dart';
import '../ui/widgets/game_widgets.dart';
import 'room_screen.dart';
import 'room_service.dart';

/// Create a room (host) or join one with a code.
class RoomEntryScreen extends StatefulWidget {
  final bool create;
  final String mode; // classic | bazar (create only)
  final String themeId; // create only

  const RoomEntryScreen({
    super.key,
    required this.create,
    this.mode = 'classic',
    this.themeId = 'numbers',
  });

  @override
  State<RoomEntryScreen> createState() => _RoomEntryScreenState();
}

class _RoomEntryScreenState extends State<RoomEntryScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  bool _rotating = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = p.getString('player_name');
      if (saved != null && mounted && _name.text.isEmpty) {
        setState(() => _name.text = saved);
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final name = _name.text.trim();
    final code = _code.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter your name');
      return;
    }
    if (!widget.create && code.length != 6) {
      setState(() => _error = 'Room code has 6 letters/numbers');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      (await SharedPreferences.getInstance()).setString('player_name', name);
      final roomCode = widget.create
          ? await RoomService.createRoom(
              name: name,
              mode: widget.mode,
              themeId: widget.themeId,
              rotatingBanker: _rotating,
            )
          : code;
      if (!widget.create) {
        await RoomService.joinRoom(code: roomCode, name: name);
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => RoomScreen(code: roomCode)),
      );
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  InputDecoration _field(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIcon: Icon(icon, color: GColors.turmeric),
        filled: true,
        fillColor: Colors.white10,
        counterText: '',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final create = widget.create;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: kBackground),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(create ? '➕  Create Room' : '🔑  Join Room',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: GColors.turmeric,
                            fontSize: 22,
                            fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                create
                    ? 'You will get a 6-letter code. Share it on WhatsApp — '
                        'family and friends join from their own phones.'
                    : 'Enter the code your friend or family member shared.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 22),
              TextField(
                key: const ValueKey('room-name'),
                controller: _name,
                maxLength: 12,
                style: const TextStyle(color: Colors.white, fontSize: 18),
                decoration: _field('Your name', Icons.person),
              ),
              if (!create) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('room-code-input'),
                  controller: _code,
                  maxLength: 6,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w900),
                  decoration: _field('CODE', Icons.vpn_key),
                ),
              ],
              if (create) ...[
                const SizedBox(height: 18),
                const Text('WHO IS THE BANKER',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('👑 Rotating')),
                    ButtonSegment(value: false, label: Text('🏦 Game')),
                  ],
                  selected: {_rotating},
                  onSelectionChanged: (s) =>
                      setState(() => _rotating = s.first),
                ),
                const SizedBox(height: 8),
                Text(
                  'Mode: ${widget.mode == 'bazar' ? 'Pedda / Chinna' : 'Classic'}'
                  '  •  Theme: ${widget.themeId}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Color(0xFFFF8A80),
                        fontWeight: FontWeight.bold)),
              ],
              const SizedBox(height: 26),
              GoldButton(
                label: _busy
                    ? 'PLEASE WAIT…'
                    : (create ? 'CREATE ROOM' : 'JOIN ROOM'),
                icon: create ? Icons.add_circle : Icons.login,
                onPressed: _busy ? null : _go,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
