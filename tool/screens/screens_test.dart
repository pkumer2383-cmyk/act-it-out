// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the App Store screenshots with the real fonts.
// Run: flutter test tool/screens/screens_test.dart --update-goldens
// Output: tool/screens/raw/*.png (1290 x 2796, the 6.7-inch iPhone size),
// then python3 tool/frame_screens.py adds the captions.
import 'dart:io';

import 'package:act_it_out/app.dart';
import 'package:act_it_out/app_state.dart';
import 'package:act_it_out/core/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final fredoka = FontLoader('Fredoka');
  for (final w in ['Medium', 'SemiBold', 'Bold']) {
    fredoka.addFont(bytes('assets/fonts/Fredoka-$w.ttf'));
  }
  await fredoka.load();
  final nunito = FontLoader('NunitoSans');
  for (final w in ['Regular', 'SemiBold', 'ExtraBold']) {
    nunito.addFont(bytes('assets/fonts/NunitoSans-$w.ttf'));
  }
  await nunito.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      bytes(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ),
    );
  await icons.load();
}

Future<AppState> _state(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  return AppState(await SettingsStore.open());
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1290, 2796);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 162, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 162, bottom: 102);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ActItOutApp(state: state, seed: 11, keepAwake: (_) {}),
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

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('raw/$name.png'),
  );
}

const _names = {
  'names': ['Maya', 'Leo'],
};

void main() {
  setUpAll(_loadFonts);

  testWidgets('1 card', (tester) async {
    await _pump(tester, await _state({..._names}));
    await _tap(tester, 'act-start');
    await _tap(tester, 'act-ready');
    await tester.pump(const Duration(seconds: 17));
    await _tap(tester, 'act-next-direction');
    await _shot(tester, '1-card');
  });

  testWidgets('2 setup', (tester) async {
    await _pump(
      tester,
      await _state({
        ..._names,
        'decks': ['everyday', 'animals', 'movies'],
      }),
    );
    await _shot(tester, '2-setup');
  });

  testWidgets('3 lightning', (tester) async {
    await _pump(tester, await _state({..._names, 'mode': 'lightning'}));
    await _tap(tester, 'act-start');
    await _tap(tester, 'act-ready');
    for (final got in [true, true, false, true]) {
      await _tap(tester, got ? 'act-got' : 'act-pass');
    }
    await tester.pump(const Duration(seconds: 38));
    await _shot(tester, '3-lightning');
  });

  testWidgets('4 hand-off', (tester) async {
    await _pump(tester, await _state({..._names}));
    await _tap(tester, 'act-start');
    await _tap(tester, 'act-ready');
    await _tap(tester, 'act-guessed');
    await _tap(tester, 'act-ready');
    await _tap(tester, 'act-next-direction');
    await _tap(tester, 'act-guessed');
    await _shot(tester, '4-hand-off');
  });

  testWidgets('5 winner', (tester) async {
    await _pump(tester, await _state({..._names, 'cardsPerGame': 5}));
    await _tap(tester, 'act-start');
    for (final (shown, got) in [
      (1, true),
      (2, true),
      (1, false),
      (3, true),
      (1, true),
    ]) {
      await _tap(tester, 'act-ready');
      for (var i = 1; i < shown; i++) {
        await _tap(tester, 'act-next-direction');
      }
      await _tap(tester, got ? 'act-guessed' : 'act-missed');
    }
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
    await tester.pumpAndSettle();
    await _shot(tester, '5-winner');
  });
}
