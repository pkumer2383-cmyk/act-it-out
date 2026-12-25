import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/game.dart';
import '../core/settings.dart';
import 'theme.dart';

enum _Phase { handOff, play, over }

/// One game, classic or lightning, from the first hand-off to the final
/// score. The clock pauses whenever the app goes to the background.
class GameScreen extends StatefulWidget {
  const GameScreen({
    required this.settings,
    required this.pool,
    required this.seed,
    this.onFinished,
    this.keepAwake,
    super.key,
  });

  final Settings settings;
  final List<ActCard> pool;
  final int seed;

  /// Called once with the ids of every card that came up.
  final void Function(Iterable<String> playedIds)? onFinished;

  /// Keeps the screen on while the game is open. Defaults to wakelock_plus.
  final void Function(bool on)? keepAwake;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late int _seed = widget.seed;
  ActGame? _classic;
  LightningGame? _lightning;
  _Phase _phase = _Phase.handOff;
  Timer? _timer;
  int _secondsLeft = 0;
  int _secondsTotal = 1;
  bool _paused = false;
  bool _reported = false;
  Set<String> _seen = {};

  bool get _isLightning => widget.settings.mode == PlayMode.lightning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _seen = {...widget.settings.seenIds};
    _newGame();
    _awake(true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _awake(false);
    super.dispose();
  }

  void _awake(bool on) {
    final keepAwake = widget.keepAwake;
    if (keepAwake != null) {
      keepAwake(on);
      return;
    }
    // Best effort: a phone that refuses just lets the screen dim as usual.
    WakelockPlus.toggle(enable: on).catchError((Object _) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _phase == _Phase.play) {
      _pause();
    }
  }

  void _newGame() {
    final s = widget.settings;
    final players = s.players;
    if (_isLightning) {
      _lightning = LightningGame(
        deck: widget.pool,
        players: players,
        seed: _seed,
        seen: _seen,
        secondsPerTurn: s.lightningSeconds,
        turns: s.lightningTurns,
      );
    } else {
      _classic = ActGame(
        deck: widget.pool,
        players: players,
        seed: _seed,
        seen: _seen,
        cardsPerGame: s.cardsPerGame,
        secondsPerCard: s.secondsPerCard,
      );
    }
    _phase = _Phase.handOff;
    _reported = false;
  }

  void _playAgain() {
    _report();
    setState(() {
      _seed = _seed * 31 + 7;
      _newGame();
    });
  }

  /// Tells the app which cards came up, once per game.
  void _report() {
    if (_reported) return;
    _reported = true;
    final played = _isLightning
        ? _lightning!.playedIds.toList()
        : _classic!.playedIds.toList();
    _seen.addAll(played);
    widget.onFinished?.call(played);
  }

  // The clock.

  void _startClock(int seconds) {
    _secondsTotal = seconds;
    _secondsLeft = seconds;
    _paused = false;
    _phase = _Phase.play;
    _tickEverySecond();
  }

  void _tickEverySecond() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft > 0 && _secondsLeft <= 5) {
        HapticFeedback.selectionClick();
      }
      if (_secondsLeft <= 0) _timeUp();
    });
  }

  void _pause() {
    if (_phase != _Phase.play || _paused) return;
    _timer?.cancel();
    setState(() => _paused = true);
  }

  void _resume() {
    if (!_paused) return;
    setState(() => _paused = false);
    _tickEverySecond();
  }

  void _timeUp() {
    _timer?.cancel();
    HapticFeedback.heavyImpact();
    if (_isLightning) {
      _endTurn();
    } else {
      _score(guessed: false);
    }
  }

  // Classic.

  void _beginCard() => setState(() => _startClock(_classic!.secondsPerCard));

  void _score({required bool guessed}) {
    final game = _classic!;
    if (_phase != _Phase.play) return;
    _timer?.cancel();
    if (guessed) HapticFeedback.mediumImpact();
    setState(() {
      guessed ? game.guessed() : game.missed();
      _paused = false;
      _phase = game.isOver ? _Phase.over : _Phase.handOff;
    });
    if (game.isOver) _report();
  }

  // Lightning.

  void _beginTurn() => setState(() => _startClock(_lightning!.secondsPerTurn));

  void _lightningPlay({required bool got}) {
    if (_phase != _Phase.play || _paused) return;
    got ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
    setState(() => got ? _lightning!.got() : _lightning!.pass());
  }

  void _endTurn() {
    final game = _lightning!;
    if (_phase != _Phase.play) return;
    _timer?.cancel();
    setState(() {
      game.endTurn();
      _paused = false;
      _phase = game.isOver ? _Phase.over : _Phase.handOff;
    });
    if (game.isOver) _report();
  }

  // Leaving.

  Future<void> _confirmQuit() async {
    final wasPlaying = _phase == _Phase.play && !_paused;
    if (wasPlaying) _pause();
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this game?'),
        content: const Text('The score for this game will be lost.'),
        actions: [
          TextButton(
            key: const Key('act-quit-stay'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          TextButton(
            key: const Key('act-quit-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (leave ?? false) {
      Navigator.of(context).pop();
    } else if (wasPlaying) {
      _resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isLightning ? 'Lightning round' : 'Act It Out';
    return PopScope(
      canPop: _phase == _Phase.over,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmQuit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(
            key: const Key('act-close'),
            tooltip: 'Leave the game',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => _phase == _Phase.over
                ? Navigator.of(context).pop()
                : _confirmQuit(),
          ),
          actions: [
            if (_phase == _Phase.play && !_paused)
              IconButton(
                key: const Key('act-pause'),
                tooltip: 'Pause',
                icon: const Icon(Icons.pause_rounded),
                onPressed: _pause,
              ),
          ],
        ),
        extendBodyBehindAppBar: true,
        body: CurtainBackground(
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(child: _body()),
                if (_paused) Positioned.fill(child: _pausedView()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final lightning = _lightning;
    if (lightning != null) {
      return switch (_phase) {
        _Phase.handOff => _lightningHandOff(lightning),
        _Phase.play => _lightningPlayView(lightning),
        _Phase.over => _lightningOver(lightning),
      };
    }
    final classic = _classic!;
    return switch (_phase) {
      _Phase.handOff => _classicHandOff(classic),
      _Phase.play => _classicPlay(classic),
      _Phase.over => _classicOver(classic),
    };
  }

  Widget _scroll(List<Widget> children) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _scoreBar(List<String> players, int Function(String) scoreFor) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          '${players[0]} ${scoreFor(players[0])}  ·  '
          '${players[1]} ${scoreFor(players[1])}',
          key: const Key('act-score'),
          textAlign: TextAlign.center,
          style: displayStyle(20, color: Colors.white, weight: FontWeight.w600),
        ),
      );

  Widget _timerBar() {
    final stage = Stage.of(context);
    final fraction = (_secondsLeft / _secondsTotal).clamp(0.0, 1.0);
    final low = _secondsLeft <= 10;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        label: '$_secondsLeft seconds left',
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 12,
                  backgroundColor: Colors.black.withValues(alpha: .25),
                  color: low ? Colors.white : Stage.spot,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              key: const Key('act-timer'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: low ? Colors.white : Stage.spot,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$_secondsLeft',
                style: displayStyle(
                  20,
                  color: low ? stage.curtain : Stage.spotInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pausedView() => ColoredBox(
    color: Colors.black.withValues(alpha: .72),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: CueCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Paused', style: displayStyle(30)),
              const SizedBox(height: 8),
              Text(
                'The clock is stopped with $_secondsLeft seconds left.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              StageButton(
                key: const Key('act-resume'),
                label: 'Resume',
                icon: Icons.play_arrow_rounded,
                onPressed: _resume,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _handOffCard({
    required String eyebrow,
    required String title,
    required String body,
    required String button,
    required VoidCallback onReady,
    Widget? note,
    Widget? banner,
  }) {
    final stage = Stage.of(context);
    return CueCard(
      key: const Key('act-hand-off'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?banner,
          Text(
            eyebrow.toUpperCase(),
            style: TextStyle(
              color: stage.soft,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(title, style: displayStyle(30, color: stage.ink)),
          const SizedBox(height: 10),
          Text(body),
          if (note != null) ...[const SizedBox(height: 14), note],
          const SizedBox(height: 8),
          StageButton(
            key: const Key('act-ready'),
            label: button,
            onPressed: onReady,
          ),
        ],
      ),
    );
  }

  // Classic screens.

  Widget _classicHandOff(ActGame game) {
    final last = game.results.isEmpty ? null : game.results.last;
    final stage = Stage.of(context);
    return _scroll([
      _scoreBar(game.players, game.scoreFor),
      _handOffCard(
        eyebrow: 'Card ${game.cardNumber} of ${game.cardCount}',
        title: 'Pass the phone to ${game.director}',
        body:
            '${game.director} directs and ${game.actor} acts. '
            '${game.actor}, no peeking: only the director sees the card.',
        button: "I'm ${game.director}. Show me the card",
        onReady: _beginCard,
        note: last == null
            ? null
            : Container(
                key: const Key('act-last-result'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: stage.spotTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  last.guessed
                      ? '${last.actor} got "${last.card.target}" '
                            'for ${_points(last.points)}.'
                      : 'Missed. The word was "${last.card.target}".',
                ),
              ),
      ),
    ]);
  }

  Widget _classicPlay(ActGame game) {
    final card = game.current!;
    final stage = Stage.of(context);
    return _scroll([
      _scoreBar(game.players, game.scoreFor),
      _timerBar(),
      CueCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'THE WORD · ${game.director.toUpperCase()} ONLY',
              style: TextStyle(
                color: stage.soft,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              card.target,
              key: const Key('act-target'),
              style: displayStyle(38, color: stage.ink),
            ),
            const SizedBox(height: 6),
            Text(
              'Read these out one at a time. Never say the word.',
              style: TextStyle(color: stage.soft, fontSize: 14),
            ),
            const SizedBox(height: 14),
            for (final (i, direction) in card.directions.indexed)
              _DirectionRow(
                key: Key('act-direction-$i'),
                number: i + 1,
                text: direction,
                shown: i < game.directionsShown,
              ),
            const SizedBox(height: 4),
            if (game.canShowNext)
              StageButton(
                key: const Key('act-next-direction'),
                tone: ButtonTone.outline,
                label:
                    'Read the next one (then worth '
                    '${_points(actPointsFor(game.directionsShown + 1, guessed: true))})',
                onPressed: () => setState(game.showNextDirection),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: StageButton(
                    key: const Key('act-missed'),
                    tone: ButtonTone.miss,
                    label: 'Missed',
                    onPressed: () => _score(guessed: false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: StageButton(
                    key: const Key('act-guessed'),
                    tone: ButtonTone.good,
                    label: 'Got it! +${game.pointsOnOffer}',
                    onPressed: () => _score(guessed: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _classicOver(ActGame game) {
    final stage = Stage.of(context);
    final winner = game.winner;
    return _scroll([
      CueCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              winner == null ? "It's a tie!" : '$winner wins!',
              key: const Key('act-winner'),
              style: displayStyle(36, color: stage.ink),
            ),
            const SizedBox(height: 14),
            _Tally(
              rows: [
                for (final p in game.players) (p, '${game.scoreFor(p)} pts'),
              ],
            ),
            const SizedBox(height: 16),
            Text('Every card', style: displayStyle(20, color: stage.ink)),
            const SizedBox(height: 8),
            for (final r in game.results)
              _LogRow(
                title: r.card.target,
                detail: r.guessed
                    ? '${r.actor} · after ${r.directionsShown} '
                          '${r.directionsShown == 1 ? 'direction' : 'directions'}'
                    : '${r.actor} · missed',
                trailing: r.guessed ? '+${r.points}' : '0',
                good: r.guessed,
              ),
            _overButtons(),
          ],
        ),
      ),
    ]);
  }

  // Lightning screens.

  Widget _lightningHandOff(LightningGame game) {
    final stage = Stage.of(context);
    final lastTurn = game.turnNumber > 1
        ? game.playsInTurn(game.turnNumber - 1)
        : null;
    return _scroll([
      _scoreBar(game.players, game.scoreFor),
      _handOffCard(
        banner: game.isLastTurn && game.turns > 1
            ? Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  key: const Key('act-last-turn'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Stage.spot,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Last turn',
                    style: TextStyle(
                      color: Stage.spotInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            : null,
        eyebrow: 'Turn ${game.turnNumber} of ${game.turns}',
        title: 'Pass the phone to ${game.director}',
        body:
            '${game.director} directs and ${game.actor} guesses, '
            'as many words as you can in ${game.secondsPerTurn} seconds. '
            'Tap Got it for each one, or Pass to skip.',
        button: 'Start the clock',
        onReady: _beginTurn,
        note: lastTurn == null
            ? null
            : Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: stage.spotTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Last turn: ${lastTurn.where((p) => p.got).length} got, '
                  '${lastTurn.where((p) => !p.got).length} passed.',
                ),
              ),
      ),
    ]);
  }

  Widget _lightningPlayView(LightningGame game) {
    final stage = Stage.of(context);
    final plays = game.playsInTurn(game.turnNumber);
    final got = plays.where((p) => p.got).length;
    final passed = plays.length - got;
    final word = game.current;
    return _scroll([
      _scoreBar(game.players, game.scoreFor),
      _timerBar(),
      CueCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${game.director.toUpperCase()} DIRECTS · ${game.actor.toUpperCase()} GUESSES',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: stage.soft,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 18),
            if (word != null)
              Text(
                word.target,
                key: const Key('act-lightning-word'),
                textAlign: TextAlign.center,
                style: displayStyle(42, color: stage.ink),
              )
            else
              Text(
                "That's every word in these decks. End the turn to go on.",
                key: const Key('act-lightning-empty'),
                textAlign: TextAlign.center,
                style: displayStyle(22, color: stage.ink),
              ),
            const SizedBox(height: 18),
            Text(
              'Got $got  ·  Passed $passed',
              key: const Key('act-lightning-count'),
              textAlign: TextAlign.center,
              style: TextStyle(color: stage.soft, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: StageButton(
                    key: const Key('act-pass'),
                    tone: ButtonTone.miss,
                    label: 'Pass',
                    onPressed: word == null
                        ? null
                        : () => _lightningPlay(got: false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: StageButton(
                    key: const Key('act-got'),
                    tone: ButtonTone.good,
                    label: 'Got it!',
                    onPressed: word == null
                        ? null
                        : () => _lightningPlay(got: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            StageButton(
              key: const Key('act-end-turn'),
              tone: ButtonTone.outline,
              label: 'End the turn now',
              onPressed: _endTurn,
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _lightningOver(LightningGame game) {
    final stage = Stage.of(context);
    final winner = game.winner;
    return _scroll([
      CueCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              winner == null ? "It's a tie!" : '$winner wins!',
              key: const Key('act-winner'),
              style: displayStyle(36, color: stage.ink),
            ),
            const SizedBox(height: 6),
            Text(
              '${game.together} ${game.together == 1 ? 'word' : 'words'} together',
              key: const Key('act-together'),
              style: TextStyle(color: stage.soft, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            _Tally(
              rows: [
                for (final p in game.players)
                  (
                    p,
                    '${game.scoreFor(p)} ${game.scoreFor(p) == 1 ? 'word' : 'words'}',
                  ),
              ],
            ),
            const SizedBox(height: 16),
            for (var turn = 1; turn <= game.turns; turn++) ...[
              Text('Turn $turn', style: displayStyle(20, color: stage.ink)),
              const SizedBox(height: 6),
              if (game.playsInTurn(turn).isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'No words this turn.',
                    style: TextStyle(color: stage.soft),
                  ),
                ),
              for (final p in game.playsInTurn(turn))
                _LogRow(
                  title: p.card.target,
                  detail: p.actor,
                  trailing: p.got ? 'Got it' : 'Passed',
                  good: p.got,
                ),
              const SizedBox(height: 8),
            ],
            _overButtons(),
          ],
        ),
      ),
    ]);
  }

  Widget _overButtons() => Column(
    children: [
      const SizedBox(height: 8),
      StageButton(
        key: const Key('act-play-again'),
        label: 'Play again',
        icon: Icons.replay_rounded,
        onPressed: _playAgain,
      ),
      const SizedBox(height: 10),
      StageButton(
        key: const Key('act-menu'),
        tone: ButtonTone.outline,
        label: 'Back to the menu',
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

String _points(int points) => points == 1 ? '1 point' : '$points points';

class _DirectionRow extends StatelessWidget {
  const _DirectionRow({
    required this.number,
    required this.text,
    required this.shown,
    super.key,
  });

  final int number;
  final String text;
  final bool shown;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StepNumber(number, on: shown),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                shown ? text : 'Hidden until needed',
                style: TextStyle(
                  fontSize: shown ? 19 : 15,
                  height: 1.3,
                  fontWeight: shown ? FontWeight.w700 : FontWeight.w600,
                  fontStyle: shown ? FontStyle.normal : FontStyle.italic,
                  color: shown ? stage.ink : stage.soft,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tally extends StatelessWidget {
  const _Tally({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Row(
      children: [
        for (final (i, (name, value)) in rows.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: stage.spotTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: stage.soft,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(value, style: displayStyle(26, color: stage.ink)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.title,
    required this.detail,
    required this.trailing,
    required this.good,
  });

  final String title;
  final String detail;
  final String trailing;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: stage.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(detail, style: TextStyle(color: stage.soft, fontSize: 13)),
              ],
            ),
          ),
          Text(
            trailing,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: good ? Stage.good : stage.soft,
            ),
          ),
        ],
      ),
    );
  }
}
