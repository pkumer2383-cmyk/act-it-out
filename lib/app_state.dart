import 'package:flutter/foundation.dart';

import 'core/game.dart';
import 'core/settings.dart';
import 'data/decks.dart';

/// Holds the settings for the whole app and saves every change at once.
class AppState extends ChangeNotifier {
  AppState(this._store, {List<ActDeck> decks = allDecks})
    : decks = List.unmodifiable(decks),
      _settings = _store?.load() ?? const Settings() {
    _dropUnknownDecks();
  }

  /// Null in tests that don't care about saving.
  final SettingsStore? _store;
  final List<ActDeck> decks;
  Settings _settings;

  Settings get settings => _settings;

  /// The decks ticked on the setup screen, in the app's deck order.
  List<ActDeck> get chosenDecks =>
      decks.where((deck) => _settings.deckIds.contains(deck.id)).toList();

  /// Every card of the chosen decks.
  List<ActCard> get pool => cardsOf(chosenDecks);

  void update(Settings next) {
    _settings = next;
    notifyListeners();
    _store?.save(next);
  }

  void setName(int index, String name) {
    final names = [..._settings.names];
    names[index] = name;
    update(_settings.copyWith(names: names));
  }

  /// Turns a deck on or off. The last chosen deck can't be turned off.
  bool toggleDeck(String id) {
    final ids = {..._settings.deckIds};
    if (ids.contains(id)) {
      if (ids.length == 1) return false;
      ids.remove(id);
    } else {
      ids.add(id);
    }
    update(_settings.copyWith(deckIds: ids));
    return true;
  }

  /// Records a finished game: its cards count as seen.
  void finishGame(Iterable<String> playedIds) {
    update(
      _settings.copyWith(
        seenIds: markSeen(
          _settings.seenIds,
          playedIds,
          pool.map((card) => card.id),
        ),
        gamesPlayed: _settings.gamesPlayed + 1,
      ),
    );
  }

  /// Forgets everything the app has stored on this phone.
  Future<void> reset() async {
    await _store?.clear();
    _settings = const Settings();
    notifyListeners();
  }

  void _dropUnknownDecks() {
    final known = decks.map((deck) => deck.id).toSet();
    final kept = _settings.deckIds.where(known.contains).toSet();
    if (kept.length != _settings.deckIds.length) {
      _settings = _settings.copyWith(
        deckIds: kept.isEmpty ? {decks.first.id} : kept,
      );
    }
  }
}
