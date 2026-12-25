import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'app_state.dart';
import 'core/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicences);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await SettingsStore.open();
  runApp(ActItOutApp(state: AppState(store)));
}

/// The two bundled typefaces are under the SIL Open Font License.
Stream<LicenseEntry> _fontLicences() async* {
  for (final (font, file) in [
    ('Fredoka', 'OFL-Fredoka.txt'),
    ('Nunito Sans', 'OFL-NunitoSans.txt'),
  ]) {
    final text = await rootBundle.loadString('assets/fonts/$file');
    yield LicenseEntryWithLineBreaks([font], text);
  }
}
