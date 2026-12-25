import 'package:shared_preferences/shared_preferences.dart';

/// How a game is played. Classic reads cue cards; lightning races the clock.
enum PlayMode { classic, lightning }

/// The choices offered on the setup screen.
const cardCountChoices = [5, 10, 20];
const secondsChoices = [30, 60, 90];
const turnChoices = [2, 4, 6];

/// Everything the app remembers between games. It lives only on this phone,
/// in the app's own storage: no account, no server, nothing sent anywhere.
class Settings {
  const Settings({
    this.names = const ['', ''],
    this.mode = PlayMode.classic,
    this.deckIds = const {'everyday', 'animals'},
    this.cardsPerGame = 10,
    this.secondsPerCard = 60,
    this.lightningSeconds = 60,
    this.lightningTurns = 2,
    this.seenIds = const {},
    this.gamesPlayed = 0,
    this.howToSeen = false,
  });

  final List<String> names;
  final PlayMode mode;
  final Set<String> deckIds;
  final int cardsPerGame;
  final int secondsPerCard;
  final int lightningSeconds;
  final int lightningTurns;

  /// Cards already played, so fresh ones come up first next time.
  final Set<String> seenIds;
  final int gamesPlayed;

  /// Whether the first-run "How a turn works" panel was closed.
  final bool howToSeen;

  Settings copyWith({
    List<String>? names,
    PlayMode? mode,
    Set<String>? deckIds,
    int? cardsPerGame,
    int? secondsPerCard,
    int? lightningSeconds,
    int? lightningTurns,
    Set<String>? seenIds,
    int? gamesPlayed,
    bool? howToSeen,
  }) => Settings(
    names: names ?? this.names,
    mode: mode ?? this.mode,
    deckIds: deckIds ?? this.deckIds,
    cardsPerGame: cardsPerGame ?? this.cardsPerGame,
    secondsPerCard: secondsPerCard ?? this.secondsPerCard,
    lightningSeconds: lightningSeconds ?? this.lightningSeconds,
    lightningTurns: lightningTurns ?? this.lightningTurns,
    seenIds: seenIds ?? this.seenIds,
    gamesPlayed: gamesPlayed ?? this.gamesPlayed,
    howToSeen: howToSeen ?? this.howToSeen,
  );

  /// The two players' names, with stand-ins for blanks and duplicates.
  List<String> get players {
    final first = names.isNotEmpty ? names[0].trim() : '';
    final second = names.length > 1 ? names[1].trim() : '';
    final a = first.isEmpty ? 'Player 1' : first;
    var b = second.isEmpty ? 'Player 2' : second;
    if (b.toLowerCase() == a.toLowerCase()) b = '$b 2';
    return [a, b];
  }
}

/// Reads and writes [Settings] with shared_preferences.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SettingsStore> open() async =>
      SettingsStore(await SharedPreferences.getInstance());

  static const _kNames = 'names';
  static const _kMode = 'mode';
  static const _kDecks = 'decks';
  static const _kCards = 'cardsPerGame';
  static const _kSeconds = 'secondsPerCard';
  static const _kLightningSeconds = 'lightningSeconds';
  static const _kLightningTurns = 'lightningTurns';
  static const _kSeen = 'seen';
  static const _kGames = 'gamesPlayed';
  static const _kHowTo = 'howToSeen';

  Settings load() {
    const defaults = Settings();
    int pick(String key, List<int> choices, int fallback) {
      final value = _prefs.getInt(key);
      return value != null && choices.contains(value) ? value : fallback;
    }

    final names = _prefs.getStringList(_kNames);
    final decks = _prefs.getStringList(_kDecks);
    return Settings(
      names: names != null && names.length == 2 ? names : defaults.names,
      mode: _prefs.getString(_kMode) == 'lightning'
          ? PlayMode.lightning
          : PlayMode.classic,
      deckIds: decks != null && decks.isNotEmpty
          ? decks.toSet()
          : defaults.deckIds,
      cardsPerGame: pick(_kCards, cardCountChoices, defaults.cardsPerGame),
      secondsPerCard: pick(_kSeconds, secondsChoices, defaults.secondsPerCard),
      lightningSeconds: pick(
        _kLightningSeconds,
        secondsChoices,
        defaults.lightningSeconds,
      ),
      lightningTurns: pick(
        _kLightningTurns,
        turnChoices,
        defaults.lightningTurns,
      ),
      seenIds: (_prefs.getStringList(_kSeen) ?? const []).toSet(),
      gamesPlayed: _prefs.getInt(_kGames) ?? 0,
      howToSeen: _prefs.getBool(_kHowTo) ?? false,
    );
  }

  Future<void> save(Settings s) async {
    await Future.wait([
      _prefs.setStringList(_kNames, s.names),
      _prefs.setString(_kMode, s.mode.name),
      _prefs.setStringList(_kDecks, s.deckIds.toList()..sort()),
      _prefs.setInt(_kCards, s.cardsPerGame),
      _prefs.setInt(_kSeconds, s.secondsPerCard),
      _prefs.setInt(_kLightningSeconds, s.lightningSeconds),
      _prefs.setInt(_kLightningTurns, s.lightningTurns),
      _prefs.setStringList(_kSeen, s.seenIds.toList()..sort()),
      _prefs.setInt(_kGames, s.gamesPlayed),
      _prefs.setBool(_kHowTo, s.howToSeen),
    ]);
  }

  /// Wipes everything the app has stored on this phone.
  Future<void> clear() => _prefs.clear();
}

/// After a game, adds what was played to [seen]. When every card of the
/// chosen pool has been seen, the pool starts over (keeping only the cards
/// just played as seen) so nothing runs dry and the last game's cards wait.
Set<String> markSeen(
  Set<String> seen,
  Iterable<String> played,
  Iterable<String> poolIds,
) {
  final next = {...seen, ...played};
  final pool = poolIds.toSet();
  if (pool.isNotEmpty && pool.every(next.contains)) {
    next
      ..removeAll(pool)
      ..addAll(played);
  }
  return next;
}
