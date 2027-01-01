import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/game_session.dart';
import '../../core/engine/saved_games.dart';
import '../../core/progress/game_kind.dart';
import '../../core/tutorial/tutorial_auto_open.dart';
import '../arrows/ui/arrows_screen.dart';
import '../binary/ui/binary_screen.dart';
import '../flood/ui/flood_screen.dart';
import '../hashi/ui/hashi_screen.dart';
import '../colorsort/ui/colorsort_screen.dart';
import '../kings/ui/kings_screen.dart';
import '../lights/ui/lights_screen.dart';
import '../mahjong/ui/mahjong_screen.dart';
import '../nonogram/ui/nonogram_screen.dart';
import '../numbersum/ui/numbersum_screen.dart';
import '../pipes/ui/pipes_screen.dart';
import '../slide/ui/slide_screen.dart';
import '../snap/ui/snap_screen.dart';
import '../sudoku/ui/sudoku_screen.dart';
import '../tents/ui/tents_screen.dart';

Widget gameScreen(GameSession session) => switch (session.kind) {
  GameKind.sudoku => SudokuScreen(session: session),
  GameKind.kings => KingsScreen(session: session),
  GameKind.snap => SnapScreen(session: session),
  GameKind.pipes => PipesScreen(session: session),
  GameKind.arrows => ArrowsScreen(session: session),
  GameKind.mahjong => MahjongScreen(session: session),
  GameKind.numberSum => NumberSumScreen(session: session),
  GameKind.lights => LightsScreen(session: session),
  GameKind.slide => SlideScreen(session: session),
  GameKind.flood => FloodScreen(session: session),
  GameKind.binary => BinaryScreen(session: session),
  GameKind.tents => TentsScreen(session: session),
  GameKind.hashi => HashiScreen(session: session),
  GameKind.colorSort => ColorSortScreen(session: session),
  GameKind.nonogram => NonogramScreen(session: session),
};

/// Ouvre une partie ; à la toute première partie d'un jeu, le tutoriel
/// s'affiche une fois. Un défi du jour déjà commencé reprend où il en était.
Future<void> openGame(BuildContext context, GameSession session) {
  var opened = session;
  final date = session.date;
  if (session.type == SessionType.daily && date != null) {
    final games = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(savedGamesProvider);
    opened = savedDailyGame(games, session.kind, date)?.session ?? session;
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          TutorialAutoOpen(kind: session.kind, child: gameScreen(opened)),
    ),
  );
}

void replaceGame(BuildContext context, GameSession session) => Navigator.of(
  context,
).pushReplacement(MaterialPageRoute<void>(builder: (_) => gameScreen(session)));
