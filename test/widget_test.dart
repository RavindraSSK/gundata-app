import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gundata/main.dart';
import 'package:gundata/ui/sound_fx.dart';
import 'package:gundata/ui/widgets/juice.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Home scrolls on small phones: scroll the target into view, then tap.
Future<void> tapOnHome(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundFx.enabled = false;
    Juice.ambient = false;
    Juice.sensors = false;
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('home shows title and opens the bot table', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    expect(find.text('Gundata'), findsOneWidget);

    await tapOnHome(tester, find.text('Play with Bots'));
    await tester.pumpAndSettle();
    expect(find.text('Classic Gundata'), findsOneWidget);
  });

  testWidgets('rolling without a bet shows a hint', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tapOnHome(tester, find.text('Play with Bots'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ROLL 🎲'));
    await tester.pump();
    expect(find.text('Tap a number to place a bet first'), findsOneWidget);
  });

  testWidgets('bet, roll, and see a result', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tapOnHome(tester, find.text('Play with Bots'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tile-3')));
    await tester.pump();
    expect(find.byKey(const ValueKey('mybet-3')), findsOneWidget);

    await tester.tap(find.text('ROLL 🎲'));
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining(RegExp(r'won|lost|No change|JACKPOT')),
        findsOneWidget);
    // let confetti and burst timers finish
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('Pedda/Chinna mode opens', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tapOnHome(tester, find.text('Pedda / Chinna'));
    await tester.pump();
    await tapOnHome(tester, find.text('Play with Bots'));
    await tester.pumpAndSettle();
    expect(find.text('Pedda Bazar / Chinna Bazar'), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-pedda')), findsOneWidget);
  });

  testWidgets('Cinema Stars theme shows original characters', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tapOnHome(tester, find.byKey(const ValueKey('theme-cinema')));
    await tester.pump();
    await tapOnHome(tester, find.text('Play with Bots'));
    await tester.pumpAndSettle();
    expect(find.text('Mass Hero'), findsOneWidget);
    expect(find.text('Villain'), findsOneWidget);
  });

  testWidgets('My Photos card is offered on the home screen', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tester.pumpAndSettle();
    expect(find.text('My Photos  (tap to add)'), findsOneWidget);
  });

  testWidgets('Family Mode: set up, take turns, roll', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const GundataApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Family Mode'));
    await tester.tap(find.text('Family Mode'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('START GAME'));
    await tester.pumpAndSettle();

    // Rotating banker: Player 1 is banker, Player 2 bets first.
    expect(find.textContaining("Player 2's turn"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tile-3')));
    await tester.pump();
    await tester.tap(find.text('DONE ✓'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Player 3's turn"), findsOneWidget);
    await tester.tap(find.text('DONE ✓'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DONE ✓'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ROLL 🎲'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('NEXT ROUND ▶'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
