import 'package:flutter/material.dart';

import 'app_state.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

class ActItOutApp extends StatelessWidget {
  const ActItOutApp({
    required this.state,
    this.seed,
    this.keepAwake,
    this.themeMode = ThemeMode.system,
    super.key,
  });

  final AppState state;

  /// Pins every shuffle in tests and screenshots; real games use the clock.
  final int? seed;

  /// Keeps the screen on during a game. Tests pass a stand-in.
  final void Function(bool on)? keepAwake;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Act It Out',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: themeMode,
    home: HomeScreen(state: state, seed: seed, keepAwake: keepAwake),
  );
}
