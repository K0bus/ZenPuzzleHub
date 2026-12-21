import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/storage/prefs_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['ZenTiles (Noto Sans CJK)'], ofl);
  });
  final store = await PrefsStore.open();
  runApp(
    ProviderScope(
      overrides: [prefsStoreProvider.overrideWithValue(store)],
      child: const ZenPuzzleApp(),
    ),
  );
}
