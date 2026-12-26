import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'features/hub/hub_screen.dart';

class ZenPuzzleApp extends ConsumerWidget {
  const ZenPuzzleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Zen Puzzle Hub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      // Source unique pour les animations réduites et la taille du texte :
      // les écrans lisent déjà `MediaQuery`, rien à réécrire côté jeux.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final factor = settings.textSize.factor;
        return MediaQuery(
          data: mq.copyWith(
            disableAnimations: mq.disableAnimations || settings.reduceMotion,
            textScaler: factor == 1
                ? mq.textScaler
                : TextScaler.linear(mq.textScaler.scale(1) * factor),
          ),
          child: child!,
        );
      },
      home: const HubScreen(),
    );
  }
}
