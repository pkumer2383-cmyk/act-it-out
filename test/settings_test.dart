import 'package:act_it_out/app_state.dart';
import 'package:act_it_out/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a fresh phone gets the defaults', () async {
    final store = await SettingsStore.open();
    final s = store.load();
    expect(s.mode, PlayMode.classic);
    expect(s.deckIds, {'everyday', 'animals'});
    expect(s.cardsPerGame, 10);
    expect(s.players, ['Player 1', 'Player 2']);
  });

  test('settings survive a restart', () async {
    final store = await SettingsStore.open();
    await store.save(
      const Settings(
        names: ['Ana', 'Ben'],
        mode: PlayMode.lightning,
        deckIds: {'movies'},
        cardsPerGame: 20,
        secondsPerCard: 90,
        lightningSeconds: 30,
        lightningTurns: 6,
        seenIds: {'movies-1'},
        gamesPlayed: 4,
        howToSeen: true,
      ),
    );
    final s = (await SettingsStore.open()).load();
    expect(s.names, ['Ana', 'Ben']);
    expect(s.mode, PlayMode.lightning);
    expect(s.deckIds, {'movies'});
    expect(s.cardsPerGame, 20);
    expect(s.secondsPerCard, 90);
    expect(s.lightningSeconds, 30);
    expect(s.lightningTurns, 6);
    expect(s.seenIds, {'movies-1'});
    expect(s.gamesPlayed, 4);
    expect(s.howToSeen, isTrue);
  });

  test('odd stored values fall back to defaults', () async {
    SharedPreferences.setMockInitialValues({
      'cardsPerGame': 7,
      'mode': 'nonsense',
      'names': ['only one'],
    });
    final s = (await SettingsStore.open()).load();
    expect(s.cardsPerGame, 10);
    expect(s.mode, PlayMode.classic);
    expect(s.names, ['', '']);
  });

  test('blank and matching names get stand-ins', () {
    expect(const Settings(names: ['  ', 'Ben']).players, ['Player 1', 'Ben']);
    expect(const Settings(names: ['Sam', 'sam']).players, ['Sam', 'sam 2']);
  });

  test('markSeen starts the pool over once every card is seen', () {
    expect(markSeen({'a'}, ['b'], ['a', 'b', 'c']), {'a', 'b'});
    expect(markSeen({'a', 'b'}, ['c'], ['a', 'b', 'c']), {'c'});
    expect(markSeen({'x'}, ['c'], ['a', 'b', 'c']), {'x', 'c'});
  });

  test('AppState saves, keeps one deck, drops unknown decks, resets', () async {
    SharedPreferences.setMockInitialValues({
      'decks': ['retired-deck', 'jobs'],
    });
    final store = await SettingsStore.open();
    final state = AppState(store);
    expect(state.settings.deckIds, {'jobs'});
    expect(state.toggleDeck('jobs'), isFalse, reason: 'last deck stays');
    expect(state.toggleDeck('animals'), isTrue);
    state.setName(0, 'Ana');
    final again = (await SettingsStore.open()).load();
    expect(again.deckIds, {'jobs', 'animals'});
    expect(again.names[0], 'Ana');

    state.finishGame(['jobs-1', 'jobs-2']);
    expect(state.settings.gamesPlayed, 1);
    expect(state.settings.seenIds, {'jobs-1', 'jobs-2'});

    await state.reset();
    expect(state.settings.names, ['', '']);
    expect((await SettingsStore.open()).load().gamesPlayed, 0);
  });
}
