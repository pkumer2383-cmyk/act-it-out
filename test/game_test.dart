import 'package:act_it_out/core/game.dart';
import 'package:act_it_out/data/decks.dart';
import 'package:flutter_test/flutter_test.dart';

const _commonWords = {'your', 'with', 'from', 'that', 'this', 'into', 'them'};

ActDeck _deck(String id) => allDecks.firstWhere((deck) => deck.id == id);

void main() {
  group('Decks', () {
    test('160 cards in five decks, three directions each, unique ids', () {
      expect(
        {for (final d in allDecks) d.id: d.cards.length},
        {'everyday': 40, 'animals': 30, 'jobs': 30, 'movies': 30, 'sports': 30},
      );
      final ids = <String>{};
      final targets = <String>{};
      for (final deck in allDecks) {
        expect(deck.blurb, isNotEmpty);
        for (final card in deck.cards) {
          expect(ids.add(card.id), isTrue, reason: 'duplicate ${card.id}');
          expect(
            targets.add(card.target.toLowerCase()),
            isTrue,
            reason: 'duplicate target ${card.target}',
          );
          expect(card.directions, hasLength(3), reason: card.id);
        }
      }
    });

    test('no stage direction gives away a word of its target', () {
      for (final card in cardsOf(allDecks)) {
        final words = card.target.toLowerCase().split(RegExp(r'[^a-z]+'));
        for (final direction in card.directions) {
          for (final word in words.where(
            (w) => w.length > 3 && !_commonWords.contains(w),
          )) {
            expect(
              direction.toLowerCase().contains(word),
              isFalse,
              reason: '${card.id} gives away "$word"',
            );
          }
        }
      }
    });

    test('cardsOf keeps deck order and drops repeats', () {
      final everyday = _deck('everyday');
      final cards = cardsOf([everyday, _deck('animals'), everyday]);
      expect(cards, hasLength(70));
      expect(cards.first.id, everyday.cards.first.id);
    });
  });

  group('Classic', () {
    test('points fall as directions are read, roles swap each card', () {
      expect(actPointsFor(1, guessed: true), 3);
      expect(actPointsFor(2, guessed: true), 2);
      expect(actPointsFor(3, guessed: true), 1);
      expect(actPointsFor(3, guessed: false), 0);

      final game = ActGame(
        deck: _deck('everyday').cards,
        players: const ['Ana', 'Ben'],
        seed: 7,
      );
      expect(game.hand, hasLength(10));
      expect(game.cardCount, 10);
      expect(game.director, 'Ana');
      expect(game.actor, 'Ben');
      expect(game.pointsOnOffer, 3);

      game.guessed();
      expect(game.scoreFor('Ben'), 3);
      expect(game.director, 'Ben');

      game
        ..showNextDirection()
        ..showNextDirection()
        ..showNextDirection();
      expect(game.directionsShown, 3);
      expect(game.pointsOnOffer, 1);
      game.guessed();
      expect(game.scoreFor('Ana'), 1);
      expect(game.results.last.directionsShown, 3);
      expect(game.directionsShown, 1);

      while (!game.isOver) {
        game.missed();
      }
      expect(game.results, hasLength(10));
      expect(game.winner, 'Ben');
      expect(game.playedIds.toSet(), game.hand.map((c) => c.id).toSet());
      game.guessed();
      expect(game.results, hasLength(10), reason: 'no play after the end');
    });

    test('the same seed deals the same hand, others differ', () {
      List<String> hand(int seed) => ActGame(
        deck: _deck('animals').cards,
        players: const ['A', 'B'],
        seed: seed,
      ).hand.map((card) => card.id).toList();
      expect(hand(42), hand(42));
      expect(hand(42).toSet(), hasLength(10));
      expect(hand(42), isNot(hand(43)));
    });

    test('a small pool gives a shorter game', () {
      final game = ActGame(
        deck: _deck('animals').cards.take(3).toList(),
        players: const ['A', 'B'],
        cardsPerGame: 10,
      );
      expect(game.cardCount, 3);
    });

    test('a tie has no winner', () {
      final game =
          ActGame(
              deck: _deck('animals').cards,
              players: const ['A', 'B'],
              cardsPerGame: 2,
            )
            ..guessed()
            ..guessed();
      expect(game.isOver, isTrue);
      expect(game.winner, isNull);
    });
  });

  group('Fresh cards first', () {
    test('unseen cards are dealt before seen ones', () {
      final cards = _deck('jobs').cards;
      final seen = cards.take(25).map((c) => c.id).toSet();
      final game = ActGame(
        deck: cards,
        players: const ['A', 'B'],
        seed: 3,
        seen: seen,
      );
      expect(game.hand.take(5).every((c) => !seen.contains(c.id)), isTrue);
      expect(game.hand.skip(5).every((c) => seen.contains(c.id)), isTrue);
    });

    test('order is kept inside each group', () {
      final cards = _deck('animals').cards;
      final shuffled = actShuffle(cards, 9);
      final ordered = freshFirst(cards, const {}, 9);
      expect(ordered.map((c) => c.id), shuffled.map((c) => c.id));
    });
  });

  group('Lightning round', () {
    LightningGame game({int turns = 2}) => LightningGame(
      deck: _deck('animals').cards,
      players: const ['Ana', 'Ben'],
      seed: 7,
      turns: turns,
    );

    test('got scores the actor, pass skips, the word on screen at time up '
        'is put aside', () {
      final round = game();
      expect(round.pile, hasLength(30));
      expect(round.director, 'Ana');
      final first = round.current!;
      round.got();
      expect(round.scoreFor('Ben'), 1);
      expect(round.current, isNot(first));
      round.pass();
      expect(round.scoreFor('Ben'), 1);
      final onScreen = round.current!;
      round.endTurn();
      expect(round.turnNumber, 2);
      expect(round.isLastTurn, isTrue);
      expect(round.director, 'Ben');
      expect(round.current, isNot(onScreen));
      expect(round.playedIds, hasLength(3));
      round
        ..got()
        ..got()
        ..endTurn();
      expect(round.isOver, isTrue);
      expect(round.together, 3);
      expect(round.winner, 'Ana');
      expect(round.playsInTurn(1), hasLength(2));
      expect(round.playsInTurn(2), hasLength(2));
    });

    test('an empty pile stops words but the turn can still end', () {
      final round =
          LightningGame(
              deck: _deck('animals').cards.take(2).toList(),
              players: const ['A', 'B'],
            )
            ..got()
            ..got();
      expect(round.hasWord, isFalse);
      round
        ..got()
        ..endTurn()
        ..endTurn();
      expect(round.isOver, isTrue);
      expect(round.scoreFor('B'), 2);
    });
  });
}
