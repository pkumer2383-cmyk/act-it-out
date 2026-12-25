import 'package:flutter/material.dart';

import '../app_state.dart';
import 'theme.dart';

/// How to play, what the app keeps on this phone, and the licences.
class AboutScreen extends StatelessWidget {
  const AboutScreen({required this.state, super.key});

  final AppState state;

  static const version = '1.0.0';

  Future<void> _confirmReset(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear what this phone remembers?'),
        content: const Text(
          'Names, settings and the list of cards you have played go back to '
          'the start. Nothing else is stored anywhere.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('reset-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (yes ?? false) {
      await state.reset();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Cleared. Fresh start.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: displayStyle(24, color: stage.ink)),
    );
    Widget para(String text) =>
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(text));
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('About')),
      body: CurtainBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            child: Column(
              children: [
                CueCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading('Classic'),
                      para(
                        'One player directs and one acts. The director sees a '
                        'word and three stage directions, and reads them out '
                        'one at a time without ever saying the word.',
                      ),
                      para(
                        'The actor acts out each direction and guesses. A guess '
                        'after the first direction is worth 3 points, after the '
                        'second 2, after the third 1. Miss, or run out of time, '
                        'and it is 0. Points go to the actor, and you swap roles '
                        'every card.',
                      ),
                      heading('Lightning round'),
                      para(
                        'The director sees only a word and coaches the actor any '
                        'way they like without saying it. Tap Got it for each '
                        'word guessed, or Pass to skip. When the clock runs '
                        'out, swap. Every word is a point to the actor.',
                      ),
                      para(
                        'Cards you have not played yet come up first, so a game '
                        'rarely repeats a card until you have played them all.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                CueCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading('Your privacy'),
                      para(
                        'Act It Out collects nothing. There is no account, no '
                        'ads, no tracking and no internet connection.',
                      ),
                      para(
                        'Your players\' names, your settings and the list of '
                        'cards you have played are kept on this phone only, so '
                        'the next game starts where you left off. Delete the '
                        'app and they are gone.',
                      ),
                      Text(
                        'Games played on this phone: ${state.settings.gamesPlayed}',
                        style: TextStyle(color: stage.soft),
                      ),
                      const SizedBox(height: 4),
                      StageButton(
                        key: const Key('reset'),
                        tone: ButtonTone.outline,
                        label: 'Clear what this phone remembers',
                        onPressed: () => _confirmReset(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                CueCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading('Credits'),
                      para(
                        'Act It Out $version. Made by Forge. Typefaces: Fredoka '
                        'and Nunito Sans, both under the SIL Open Font License.',
                      ),
                      StageButton(
                        key: const Key('licences'),
                        tone: ButtonTone.outline,
                        label: 'Licences',
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'Act It Out',
                          applicationVersion: version,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
