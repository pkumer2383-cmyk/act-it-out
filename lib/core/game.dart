/// Act It Out: reverse charades for two on one phone.
///
/// Classic: the director holds the phone, sees a target and reads its three
/// stage directions to the actor one at a time. The actor performs each one
/// and guesses. Points go to the actor: guessed after direction 1 = 3, after
/// 2 = 2, after 3 = 1, missed = 0. Roles swap every card.
///
/// Lightning round: the director sees one word and nothing else, directs it
/// however they like without saying it, and taps Got it or Pass. Each timed
/// turn swaps roles, and every word guessed is a point to the actor.
///
/// Everything here is pure state with no Flutter imports, so it is easy to
/// test and to rebuild a screen from.
library;

class ActCard {
  const ActCard({
    required this.id,
    required this.target,
    required this.directions,
  });

  final String id;
  final String target;

  /// Always three, read in order.
  final List<String> directions;
}

class ActDeck {
  const ActDeck({
    required this.id,
    required this.title,
    required this.blurb,
    required this.cards,
  });

  final String id;
  final String title;

  /// One short line shown under the title on the deck picker.
  final String blurb;
  final List<ActCard> cards;
}

/// Points for a card guessed after [directionsShown] directions.
int actPointsFor(int directionsShown, {required bool guessed}) {
  if (!guessed) return 0;
  return switch (directionsShown) {
    1 => 3,
    2 => 2,
    3 => 1,
    _ => 0,
  };
}

/// A deterministic shuffle (Park-Miller), so a seed pins the order in tests.
/// Every product stays below 2^53, so it matches on the web too.
List<ActCard> actShuffle(List<ActCard> deck, int seed) {
  final cards = [...deck];
  var state = (seed.abs() % 2147483646) + 1;
  for (var i = cards.length - 1; i > 0; i--) {
    state = (state * 48271) % 2147483647;
    final j = state % (i + 1);
    final swap = cards[i];
    cards[i] = cards[j];
    cards[j] = swap;
  }
  return cards;
}

/// Shuffles [deck] and moves every card whose id is not in [seen] to the
/// front, keeping the shuffled order inside each group. Cards you have not
/// played yet come up first, so a game rarely repeats a card until the
/// chosen decks have all been played through.
List<ActCard> freshFirst(List<ActCard> deck, Set<String> seen, int seed) {
  final shuffled = actShuffle(deck, seed);
  return [
    ...shuffled.where((card) => !seen.contains(card.id)),
    ...shuffled.where((card) => seen.contains(card.id)),
  ];
}

/// Every card of [decks] once, in deck order, even if two decks share one.
List<ActCard> cardsOf(Iterable<ActDeck> decks) {
  final ids = <String>{};
  return [
    for (final deck in decks)
      for (final card in deck.cards)
        if (ids.add(card.id)) card,
  ];
}

/// One classic game: a fixed hand of cards, two players taking turns as
/// director.
class ActGame {
  ActGame({
    required List<ActCard> deck,
    required this.players,
    int seed = 0,
    Set<String> seen = const {},
    this.cardsPerGame = 10,
    this.secondsPerCard = 60,
  }) : assert(players.length == 2),
       assert(cardsPerGame > 0),
       hand = freshFirst(
         deck,
         seen,
         seed,
       ).take(cardsPerGame).toList(growable: false);

  final List<String> players;
  final int cardsPerGame;
  final int secondsPerCard;
  final List<ActCard> hand;

  int _index = 0;
  int _shown = 1;
  final _scores = <int>[0, 0];
  final results = <ActResult>[];

  /// The card being played, or null once the game is over.
  ActCard? get current => _index < hand.length ? hand[_index] : null;
  bool get isOver => current == null;

  /// 1 for the first card, and so on.
  int get cardNumber => _index + 1;

  /// How many cards this game really has (fewer than [cardsPerGame] when the
  /// chosen decks are small).
  int get cardCount => hand.length;

  /// How many directions the director has read out so far (1 to 3).
  int get directionsShown => _shown;

  /// Player 0 directs card 1, player 1 directs card 2, and so on.
  String get director => players[_index % 2];
  String get actor => players[(_index + 1) % 2];

  /// Points go to the actor who guessed, so each player scores as actor.
  int scoreFor(String player) => _scores[players.indexOf(player)];

  bool get canShowNext => !isOver && _shown < 3;

  /// What a correct guess is worth right now.
  int get pointsOnOffer => isOver ? 0 : actPointsFor(_shown, guessed: true);

  void showNextDirection() {
    if (canShowNext) _shown++;
  }

  /// The actor guessed it after [directionsShown] directions.
  void guessed() => _finish(guessed: true);

  /// Time ran out or the actor gave up.
  void missed() => _finish(guessed: false);

  void _finish({required bool guessed}) {
    final card = current;
    if (card == null) return;
    final points = actPointsFor(_shown, guessed: guessed);
    _scores[players.indexOf(actor)] += points;
    results.add(
      ActResult(
        card: card,
        actor: actor,
        points: points,
        guessed: guessed,
        directionsShown: _shown,
      ),
    );
    _index++;
    _shown = 1;
  }

  /// The winner's name, or null for a tie. Only meaningful once [isOver].
  String? get winner {
    if (_scores[0] == _scores[1]) return null;
    return _scores[0] > _scores[1] ? players[0] : players[1];
  }

  /// The ids of every card played so far.
  Iterable<String> get playedIds => results.map((result) => result.card.id);
}

class ActResult {
  const ActResult({
    required this.card,
    required this.actor,
    required this.points,
    required this.guessed,
    required this.directionsShown,
  });

  final ActCard card;
  final String actor;
  final int points;
  final bool guessed;
  final int directionsShown;
}

/// Lightning round: a race against the clock instead of card by card play.
class LightningGame {
  LightningGame({
    required List<ActCard> deck,
    required this.players,
    int seed = 0,
    Set<String> seen = const {},
    this.secondsPerTurn = 60,
    this.turns = 2,
  }) : assert(players.length == 2),
       assert(turns > 0),
       pile = freshFirst(deck, seen, seed);

  final List<String> players;
  final int secondsPerTurn;

  /// How many timed turns make a game; 2 means each player directs once.
  final int turns;

  /// Every card of the chosen decks, shuffled; words never repeat in a game.
  final List<ActCard> pile;

  int _turn = 0;
  int _next = 0;
  final _scores = <int>[0, 0];
  final plays = <LightningPlay>[];

  /// Turn 1, 2 and so on.
  int get turnNumber => _turn + 1;
  bool get isOver => _turn >= turns;
  bool get isLastTurn => _turn == turns - 1;

  /// Player 0 directs turn 1, player 1 directs turn 2, and so on.
  String get director => players[_turn % 2];
  String get actor => players[(_turn + 1) % 2];

  /// The word on screen, or null when the game is over or the pile is empty.
  ActCard? get current => isOver || _next >= pile.length ? null : pile[_next];

  /// Whether words are left for the turn in progress.
  bool get hasWord => current != null;

  int scoreFor(String player) => _scores[players.indexOf(player)];

  /// Both players' words added up: how many you got together.
  int get together => _scores[0] + _scores[1];

  /// What happened in one turn.
  List<LightningPlay> playsInTurn(int turnNumber) =>
      plays.where((play) => play.turn == turnNumber).toList(growable: false);

  /// The actor guessed the word: a point, and the next word.
  void got() => _play(got: true);

  /// Skip to the next word. No points either way.
  void pass() => _play(got: false);

  void _play({required bool got}) {
    final card = current;
    if (card == null) return;
    if (got) _scores[players.indexOf(actor)]++;
    plays.add(
      LightningPlay(card: card, turn: turnNumber, actor: actor, got: got),
    );
    _next++;
  }

  /// Time is up. A word still on screen is put aside, not counted, so the
  /// next director starts on a fresh one.
  void endTurn() {
    if (isOver) return;
    if (current != null) _next++;
    _turn++;
  }

  /// The winner's name, or null for a tie. Only meaningful once [isOver].
  String? get winner {
    if (_scores[0] == _scores[1]) return null;
    return _scores[0] > _scores[1] ? players[0] : players[1];
  }

  /// The ids of every word that was on screen at some point.
  Iterable<String> get playedIds => pile.take(_next).map((card) => card.id);
}

class LightningPlay {
  const LightningPlay({
    required this.card,
    required this.turn,
    required this.actor,
    required this.got,
  });

  final ActCard card;
  final int turn;
  final String actor;
  final bool got;
}
