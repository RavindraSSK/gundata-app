import 'package:flutter/material.dart';

import '../engine/engine.dart';
import '../online/room_entry_screen.dart';
import 'board_themes.dart';
import 'family_setup_screen.dart';
import 'my_photos_screen.dart';
import 'photo_store.dart';
import 'sound_fx.dart';
import 'wallet.dart';
import 'widgets/effects.dart';
import 'widgets/juice.dart';
import 'table_screen.dart';
import 'theme.dart';
import 'widgets/game_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _mode = 'classic';
  String _themeId = kNumbersTheme.id;
  MyPhotos _photos = MyPhotos.empty;

  List<BoardTheme> get _themes => [...kBoardThemes, _photos.toTheme()];
  BoardTheme get _theme =>
      _themes.firstWhere((t) => t.id == _themeId, orElse: () => kNumbersTheme);

  int? _coins;
  ({int bonus, int streak})? _bonus;

  @override
  void initState() {
    super.initState();
    PhotoStore.load().then((p) {
      if (mounted) setState(() => _photos = p);
    });
    SoundFx.loadSetting().then((_) {
      if (mounted) setState(() {});
    });
    _initCoins();
  }

  Future<void> _initCoins() async {
    final bonus = await Wallet.claimDailyBonus();
    final coins = await Wallet.load();
    if (!mounted) return;
    setState(() {
      _bonus = bonus;
      _coins = coins;
    });
    if (bonus != null) SoundFx.coin();
  }

  Future<void> _refreshCoins() async {
    final coins = await Wallet.load();
    if (mounted) setState(() => _coins = coins);
  }

  Future<void> _editPhotos() async {
    final result = await Navigator.of(context).push<MyPhotos>(
      MaterialPageRoute(builder: (_) => MyPhotosScreen(initial: _photos)),
    );
    if (result != null && mounted) {
      setState(() {
        _photos = result;
        if (result.hasAny) _themeId = 'photos';
      });
    }
  }

  RulePack get _rules => _mode == 'classic' ? ClassicRules() : BazarRules();

  void _playBots() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
              builder: (_) => TableScreen(rules: _rules, boardTheme: _theme)),
        )
        .then((_) => _refreshCoins());
  }

  void _openRoom({required bool create}) {
    // My Photos live only on this phone, so online rooms use Numbers instead.
    final themeId = _themeId == 'photos' ? 'numbers' : _themeId;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoomEntryScreen(
          create: create,
          mode: _mode,
          themeId: themeId,
        ),
      ),
    );
  }

  // ignore: unused_element
  void _comingSoon(String what) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$what is coming in the next update!'),
        duration: const Duration(seconds: 2),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: kBackground),
        child: Stack(
          children: [
            const Positioned.fill(child: AmbientSky(opacity: 0.4)),
            SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              children: [
                Row(
                  children: [
                    if (_coins != null) AnimatedCoins(value: _coins!),
                    const Spacer(),
                    IconButton(
                      key: const ValueKey('sound-toggle'),
                      tooltip: SoundFx.muted ? 'Sound off' : 'Sound on',
                      icon: Icon(
                        SoundFx.muted ? Icons.volume_off : Icons.volume_up,
                        color: GColors.turmeric,
                      ),
                      onPressed: () async {
                        await SoundFx.setMuted(!SoundFx.muted);
                        if (mounted) setState(() {});
                        SoundFx.chip();
                      },
                    ),
                  ],
                ),
                if (_bonus != null)
                  PopIn(
                    child: Container(
                      margin: const EdgeInsets.only(top: 6, bottom: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: kGoldButton,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '🎁 Daily bonus +${_bonus!.bonus} coins  •  Day ${_bonus!.streak} streak',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.black87,
                            fontWeight: FontWeight.w900,
                            fontSize: 13),
                      ),
                    ),
                  ),
                const Text('🪁  🎲  🪁', style: TextStyle(fontSize: 36)),
                const SizedBox(height: 6),
                Text(
                  'Gundata',
                  style: TextStyle(
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    color: GColors.turmeric,
                    shadows: [
                      Shadow(
                        color: GColors.marigold.withValues(alpha: 0.8),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Sankranti Dice Game',
                  style: TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                      letterSpacing: 1.5),
                ),
                const SizedBox(height: 28),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('CHOOSE GAME',
                      style: TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          letterSpacing: 2,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _modeCard('classic', 'Classic', '2× 3× wins',
                          kOptionColors['3']!),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _modeCard('bazar', 'Pedda / Chinna',
                          'Big or small total', kOptionColors['chinna']!),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _mode == 'classic'
                        ? 'BOARD THEME'
                        : 'BOARD THEME  (Classic only)',
                    style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: _mode == 'classic' ? 1 : 0.4,
                  child: GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.55,
                    children: [for (final t in _themes) _themeCard(t)],
                  ),
                ),
                if (_mode == 'classic' && _themeId == 'photos')
                  TextButton.icon(
                    onPressed: _editPhotos,
                    icon: const Icon(Icons.edit, color: GColors.turmeric),
                    label: const Text('Edit my photos',
                        style: TextStyle(color: GColors.turmeric)),
                  ),
                const SizedBox(height: 28),
                GoldButton(
                  label: 'Play with Bots',
                  icon: Icons.smart_toy,
                  onPressed: _playBots,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _actionCard(
                        icon: Icons.add_circle,
                        title: 'Create Room',
                        subtitle: 'Get a code',
                        color: const Color(0xFF43A047),
                        onTap: () => _openRoom(create: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _actionCard(
                        icon: Icons.login,
                        title: 'Join Room',
                        subtitle: 'Enter a code',
                        color: const Color(0xFF1E88E5),
                        onTap: () => _openRoom(create: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _actionCard(
                  icon: Icons.family_restroom,
                  title: 'Family Mode',
                  subtitle: 'Everyone on one phone • rotating banker',
                  color: const Color(0xFF8E24AA),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FamilySetupScreen(
                          rules: _rules, boardTheme: _theme),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Free coins only • No real money',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Made by SSK AI Hub',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: GColors.turmeric,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1),
                ),
              ],
            ),
          ),
        ),
          ],
        ),
      ),
    );
  }

  Widget _modeCard(
      String value, String title, String subtitle, List<Color> colors) {
    final selected = _mode == value;
    return GestureDetector(
      onTap: () => setState(() => _mode = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: selected
                ? colors
                : [Colors.white10, Colors.white.withValues(alpha: 0.05)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Colors.white : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _themeCard(BoardTheme t) {
    final selected = _themeId == t.id;
    final isPhotos = t.id == 'photos';
    return GestureDetector(
      key: ValueKey('theme-${t.id}'),
      onTap: _mode != 'classic'
          ? null
          : () {
              if (isPhotos && !_photos.hasAny) {
                _editPhotos();
              } else {
                setState(() => _themeId = t.id);
              }
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected
              ? GColors.turmeric.withValues(alpha: 0.25)
              : Colors.white10,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? GColors.turmeric : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(t.preview,
                style: const TextStyle(
                    fontSize: 20,
                    color: Colors.white,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
                isPhotos && !_photos.hasAny ? 'My Photos  (tap to add)' : t.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.7), width: 2),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color,
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
