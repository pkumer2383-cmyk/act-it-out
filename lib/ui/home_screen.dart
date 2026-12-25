import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/game.dart';
import '../core/settings.dart';
import 'about_screen.dart';
import 'game_screen.dart';
import 'theme.dart';

/// The first screen: a Play tab to set up a game, and an All cards tab to
/// browse every deck.
class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.state, this.seed, this.keepAwake, super.key});

  final AppState state;
  final int? seed;
  final void Function(bool on)? keepAwake;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _browsing = false;
  late final _names = [
    TextEditingController(text: widget.state.settings.names[0]),
    TextEditingController(text: widget.state.settings.names[1]),
  ];

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    state.addListener(_changed);
  }

  @override
  void dispose() {
    state.removeListener(_changed);
    for (final controller in _names) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    // A reset from the About screen clears the names too.
    for (final (i, controller) in _names.indexed) {
      final name = state.settings.names[i];
      if (controller.text != name) controller.text = name;
    }
    if (mounted) setState(() {});
  }

  void _start() {
    FocusScope.of(context).unfocus();
    final settings = state.settings;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          settings: settings,
          pool: state.pool,
          seed: widget.seed ?? DateTime.now().millisecondsSinceEpoch,
          keepAwake: widget.keepAwake,
          onFinished: state.finishGame,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CurtainBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _topBar(),
              Expanded(
                child: _browsing
                    ? _AllCards(decks: state.decks)
                    : _setup(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              'Act It Out',
              style: displayStyle(34, color: Colors.white),
            ),
          ),
        ),
        _Tab(
          label: 'Play',
          on: !_browsing,
          onTap: () => setState(() => _browsing = false),
          key: const Key('tab-play'),
        ),
        const SizedBox(width: 6),
        _Tab(
          label: 'All cards',
          on: _browsing,
          onTap: () => setState(() => _browsing = true),
          key: const Key('tab-cards'),
        ),
        IconButton(
          key: const Key('open-about'),
          tooltip: 'About and how to play',
          color: Colors.white,
          icon: const Icon(Icons.info_outline_rounded),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => AboutScreen(state: state)),
          ),
        ),
      ],
    ),
  );

  Widget _setup(BuildContext context) {
    final s = state.settings;
    final stage = Stage.of(context);
    final lightning = s.mode == PlayMode.lightning;
    final poolSize = state.pool.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Reverse charades for two on one phone. '
            '${cardsOf(state.decks).length} cards in ${state.decks.length} decks.',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          const SizedBox(height: 16),
          CueCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How a turn works', style: displayStyle(24)),
                const SizedBox(height: 12),
                _HowTo(lightning: lightning),
              ],
            ),
          ),
          const SizedBox(height: 22),
          CueCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Set up the show', style: displayStyle(24)),
                const FieldLabel('How to play'),
                Segmented<PlayMode>(
                  values: PlayMode.values,
                  selected: s.mode,
                  labelOf: (mode) =>
                      mode == PlayMode.classic ? 'Classic' : 'Lightning round',
                  keyOf: (mode) => Key('act-mode-${mode.name}'),
                  onChanged: (mode) => state.update(s.copyWith(mode: mode)),
                ),
                const FieldLabel('Who is playing'),
                Row(
                  children: [
                    for (final i in [0, 1]) ...[
                      if (i == 1) const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: Key('act-name-$i'),
                          controller: _names[i],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: i == 0
                              ? TextInputAction.next
                              : TextInputAction.done,
                          maxLength: 16,
                          onChanged: (value) => state.setName(i, value),
                          style: TextStyle(color: stage.ink, fontSize: 16),
                          decoration: _fieldDecoration(
                            stage,
                            'Player ${i + 1}',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const FieldLabel('Decks'),
                _DeckGrid(state: state),
                if (lightning) ...[
                  const FieldLabel('Seconds per turn'),
                  _numbers(
                    secondsChoices,
                    s.lightningSeconds,
                    'act-seconds',
                    (v) => state.update(s.copyWith(lightningSeconds: v)),
                  ),
                  const FieldLabel('Turns'),
                  _numbers(
                    turnChoices,
                    s.lightningTurns,
                    'act-turns',
                    (v) => state.update(s.copyWith(lightningTurns: v)),
                  ),
                ] else ...[
                  const FieldLabel('Cards in a game'),
                  _numbers(
                    cardCountChoices,
                    s.cardsPerGame,
                    'act-cards',
                    (v) => state.update(s.copyWith(cardsPerGame: v)),
                  ),
                  const FieldLabel('Seconds per card'),
                  _numbers(
                    secondsChoices,
                    s.secondsPerCard,
                    'act-card-seconds',
                    (v) => state.update(s.copyWith(secondsPerCard: v)),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  '$poolSize cards chosen.',
                  style: TextStyle(color: stage.soft, fontSize: 14),
                ),
                const SizedBox(height: 6),
                StageButton(
                  key: const Key('act-start'),
                  label: lightning
                      ? 'Start the lightning round'
                      : 'Start the show',
                  onPressed: poolSize == 0 ? null : _start,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _numbers(
    List<int> values,
    int selected,
    String keyPrefix,
    ValueChanged<int> onChanged,
  ) => Segmented<int>(
    values: values,
    selected: selected,
    labelOf: (v) => '$v',
    keyOf: (v) => Key('$keyPrefix-$v'),
    onChanged: onChanged,
  );
}

InputDecoration _fieldDecoration(Stage stage, String hint) => InputDecoration(
  hintText: hint,
  counterText: '',
  hintStyle: TextStyle(color: stage.soft),
  filled: true,
  fillColor: stage.card,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: stage.line, width: 2),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: Stage.spot, width: 3),
  ),
);

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.on,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: Material(
      color: on ? Stage.spot : Colors.black.withValues(alpha: .22),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: on ? Stage.spotInk : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HowTo extends StatelessWidget {
  const _HowTo({required this.lightning});

  final bool lightning;

  static const _classic = [
    ('Director', 'Holds the phone and sees the word. Keep it secret.'),
    ('Read one', 'Read the first stage direction out loud.'),
    ('Act and guess', 'The actor acts it out and guesses. 3 points.'),
    ('Stuck?', 'Read the next one: 2 points, then 1. Then swap.'),
  ];

  static const _lightning = [
    ('One word', 'The director sees only a word. No directions.'),
    ('Direct it', 'Coach the actor any way you like, without saying it.'),
    ('Got it or Pass', 'A point for every word the actor gets.'),
    ('Swap', 'When the clock runs out, pass the phone.'),
  ];

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    final steps = lightning ? _lightning : _classic;
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (title, body) in steps)
              Container(
                width: width,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: stage.spotTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: displayStyle(18, color: stage.ink)),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: stage.ink,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DeckGrid extends StatelessWidget {
  const _DeckGrid({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    final chosen = state.settings.deckIds;
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final deck in state.decks)
              SizedBox(
                width: width,
                child: Semantics(
                  selected: chosen.contains(deck.id),
                  button: true,
                  label: '${deck.title} deck, ${deck.cards.length} cards',
                  excludeSemantics: true,
                  child: Material(
                    key: Key('act-deck-${deck.id}'),
                    color: chosen.contains(deck.id)
                        ? stage.chosenTint
                        : stage.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: chosen.contains(deck.id)
                            ? stage.curtain
                            : stage.line,
                        width: 2,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (!state.toggleDeck(deck.id)) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Keep at least one deck.'),
                              ),
                            );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    deck.title,
                                    style: displayStyle(18, color: stage.ink),
                                  ),
                                ),
                                Icon(
                                  chosen.contains(deck.id)
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  size: 20,
                                  color: chosen.contains(deck.id)
                                      ? stage.curtain
                                      : stage.line,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${deck.cards.length} cards · ${deck.blurb}',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: stage.soft,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Every deck, every card, with its three stage directions.
class _AllCards extends StatelessWidget {
  const _AllCards({required this.decks});

  final List<ActDeck> decks;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return ListView(
      key: const Key('all-cards'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        const Text(
          'Spoilers below: these are the cards in the game.',
          style: TextStyle(color: Colors.white, fontSize: 15),
        ),
        const SizedBox(height: 16),
        for (final deck in decks) ...[
          CueCard(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: Key('all-cards-${deck.id}'),
                tilePadding: EdgeInsets.zero,
                iconColor: stage.ink,
                collapsedIconColor: stage.soft,
                title: Text(
                  deck.title,
                  style: displayStyle(22, color: stage.ink),
                ),
                subtitle: Text(
                  '${deck.cards.length} cards · ${deck.blurb}',
                  style: TextStyle(color: stage.soft, fontSize: 13),
                ),
                children: [
                  for (final card in deck.cards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.target,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: stage.ink,
                            ),
                          ),
                          Text(
                            card.directions.join('  ·  '),
                            style: TextStyle(
                              color: stage.soft,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}
