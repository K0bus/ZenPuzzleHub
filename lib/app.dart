import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/hub/hub_screen.dart';

class ZenPuzzleApp extends StatelessWidget {
  const ZenPuzzleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zen Puzzle Hub',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: const HubScreen(),
  );
}
