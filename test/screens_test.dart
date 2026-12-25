import 'package:act_it_out/app.dart';
import 'package:act_it_out/app_state.dart';
import 'package:act_it_out/core/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  return AppState(await SettingsStore.open());
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ActItOutApp(state: state, seed: 7, keepAwake: (_) {}),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) => tester
    .widget<Text>(
      find
          .descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Text),
            matchRoot: true,
          )
          .first,
    )
    .data!;

void main() {
  testWidgets('setup remembers names, mode and decks', (tester) async {
    final state = await _state();
    await _pump(tester, state);
    expect(find.text('Act It Out'), findsOneWidget);
    expect(find.text('How a turn works'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('act-name-0')), 'Ana');
    await tester.enterText(find.byKey(const Key('act-name-1')), 'Ben');
    await _tap(tester, 'act-deck-movies');
    await _tap(tester, 'act-mode-lightning');
    expect(find.byKey(const Key('act-turns-4')), findsOneWidget);
    await _tap(tester, 'act-turns-4');
    final s = (await SettingsStore.open()).load();
    expect(s.names, ['Ana', 'Ben']);
    expect(s.mode, PlayMode.lightning);
    expect(s.deckIds, {'everyday', 'animals', 'movies'});
    expect(s.lightningTurns, 4);
  });

  testWidgets('the last deck cannot be turned off', (tester) async {
    final state = await _state({
      'decks': ['jobs'],
    });
    await _pump(tester, state);
    await _tap(tester, 'act-deck-jobs');
    expect(find.text('Keep at least one deck.'), findsOneWidget);
    expect(state.settings.deckIds, {'jobs'});
  });

  testWidgets('a classic game from hand-off to the winner', (tester) async {
    final state = await _state({
      'names': ['Ana', 'Ben'],
      'cardsPerGame': 5,
    });
    await _pump(tester, state);
    await _tap(tester, 'act-start');
    expect(find.byKey(const Key('act-hand-off')), findsOneWidget);
    expect(find.text('Pass the phone to Ana'), findsOneWidget);
    expect(find.byKey(const Key('act-target')), findsNothing);

    await _tap(tester, 'act-ready');
    expect(find.byKey(const Key('act-target')), findsOneWidget);
    expect(find.text('Hidden until needed'), findsNWidgets(2));
    expect(_text(tester, 'act-timer'), '60');
    await tester.pump(const Duration(seconds: 3));
    expect(_text(tester, 'act-timer'), '57');

    await _tap(tester, 'act-next-direction');
    expect(find.text('Hidden until needed'), findsOneWidget);
    expect(find.text('Got it! +2'), findsOneWidget);
    await _tap(tester, 'act-guessed');
    expect(_text(tester, 'act-score'), 'Ana 0  ·  Ben 2');
    expect(find.byKey(const Key('act-last-result')), findsOneWidget);
    expect(find.text('Pass the phone to Ben'), findsOneWidget);

    // Card 2: let the clock run out.
    await _tap(tester, 'act-ready');
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.textContaining('Missed. The word was'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'act-ready');
      await _tap(tester, 'act-guessed');
    }
    // Ana directs card 3 and 5, so Ben scores 3 + 3; Ana scores 3 on card 4.
    expect(_text(tester, 'act-winner'), 'Ben wins!');
    expect(state.settings.gamesPlayed, 1);
    expect(state.settings.seenIds, hasLength(5));

    await _tap(tester, 'act-play-again');
    expect(find.text('Pass the phone to Ana'), findsOneWidget);
    await _tap(tester, 'act-close');
    await _tap(tester, 'act-quit-confirm');
    expect(find.text('How a turn works'), findsOneWidget);
  });

  testWidgets('a lightning round with the last-turn banner', (tester) async {
    final state = await _state({
      'names': ['Ana', 'Ben'],
      'mode': 'lightning',
      'lightningSeconds': 30,
    });
    await _pump(tester, state);
    await _tap(tester, 'act-start');
    expect(find.text('Turn 1 of 2'.toUpperCase()), findsOneWidget);
    expect(find.byKey(const Key('act-last-turn')), findsNothing);
    await _tap(tester, 'act-ready');
    expect(find.byKey(const Key('act-lightning-word')), findsOneWidget);
    await _tap(tester, 'act-got');
    await _tap(tester, 'act-got');
    await _tap(tester, 'act-pass');
    expect(_text(tester, 'act-lightning-count'), 'Got 2  ·  Passed 1');
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('act-last-turn')), findsOneWidget);
    await _tap(tester, 'act-ready');
    await _tap(tester, 'act-got');
    await _tap(tester, 'act-end-turn');
    expect(_text(tester, 'act-winner'), 'Ben wins!');
    expect(_text(tester, 'act-together'), '3 words together');
    expect(state.settings.gamesPlayed, 1);
  });

  testWidgets('the clock pauses in the background and with the button', (
    tester,
  ) async {
    final state = await _state();
    await _pump(tester, state);
    await _tap(tester, 'act-start');
    await _tap(tester, 'act-ready');
    await tester.pump(const Duration(seconds: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 10));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    expect(_text(tester, 'act-timer'), '58');
    await _tap(tester, 'act-resume');
    await tester.pump(const Duration(seconds: 1));
    expect(_text(tester, 'act-timer'), '57');
    await _tap(tester, 'act-pause');
    await tester.pump(const Duration(seconds: 5));
    expect(_text(tester, 'act-timer'), '57');
  });

  testWidgets('leaving asks first, and keep playing carries on', (
    tester,
  ) async {
    final state = await _state();
    await _pump(tester, state);
    await _tap(tester, 'act-start');
    await _tap(tester, 'act-ready');
    await _tap(tester, 'act-close');
    expect(find.text('Leave this game?'), findsOneWidget);
    await _tap(tester, 'act-quit-stay');
    expect(find.byKey(const Key('act-target')), findsOneWidget);
    expect(find.text('Paused'), findsNothing);
    expect(state.settings.gamesPlayed, 0);
  });

  testWidgets('All cards lists every deck; About clears saved data', (
    tester,
  ) async {
    final state = await _state({
      'names': ['Ana', 'Ben'],
      'gamesPlayed': 3,
    });
    await _pump(tester, state);
    await _tap(tester, 'tab-cards');
    expect(find.byKey(const Key('all-cards-everyday')), findsOneWidget);
    await _tap(tester, 'all-cards-everyday');
    expect(find.text('Brushing teeth'), findsOneWidget);
    await _tap(tester, 'tab-play');
    await _tap(tester, 'open-about');
    expect(find.text('Your privacy'), findsOneWidget);
    expect(find.text('Games played on this phone: 3'), findsOneWidget);
    await _tap(tester, 'reset');
    await _tap(tester, 'reset-confirm');
    expect(state.settings.gamesPlayed, 0);
    expect(state.settings.names, ['', '']);
  });

  testWidgets('dark mode renders', (tester) async {
    final state = await _state();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ActItOutApp(state: state, themeMode: ThemeMode.dark, keepAwake: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
