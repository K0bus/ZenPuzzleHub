import '../../features/arrows/tutorial/arrows_tutorial.dart';
import '../../features/binary/tutorial/binary_tutorial.dart';
import '../../features/colorsort/tutorial/colorsort_tutorial.dart';
import '../../features/flood/tutorial/flood_tutorial.dart';
import '../../features/hashi/tutorial/hashi_tutorial.dart';
import '../../features/kings/tutorial/kings_tutorial.dart';
import '../../features/lights/tutorial/lights_tutorial.dart';
import '../../features/mahjong/tutorial/mahjong_tutorial.dart';
import '../../features/nonogram/tutorial/nonogram_tutorial.dart';
import '../../features/numbersum/tutorial/numbersum_tutorial.dart';
import '../../features/parcels/tutorial/parcels_tutorial.dart';
import '../../features/pipes/tutorial/pipes_tutorial.dart';
import '../../features/slide/tutorial/slide_tutorial.dart';
import '../../features/snap/tutorial/snap_tutorial.dart';
import '../../features/sudoku/tutorial/sudoku_tutorial.dart';
import '../../features/tents/tutorial/tents_tutorial.dart';
import '../progress/game_kind.dart';
import 'game_tutorial.dart';

/// Registre central : un `switch` exhaustif sur [GameKind]. Il importe chaque
/// fichier `lib/features/<jeu>/tutorial/<jeu>_tutorial.dart` ; on n'a jamais
/// à le modifier pour écrire un tutoriel.
GameTutorial tutorialFor(GameKind kind) => switch (kind) {
  GameKind.sudoku => sudokuTutorial(),
  GameKind.kings => kingsTutorial(),
  GameKind.snap => snapTutorial(),
  GameKind.pipes => pipesTutorial(),
  GameKind.arrows => arrowsTutorial(),
  GameKind.mahjong => mahjongTutorial(),
  GameKind.numberSum => numberSumTutorial(),
  GameKind.lights => lightsTutorial(),
  GameKind.slide => slideTutorial(),
  GameKind.flood => floodTutorial(),
  GameKind.binary => binaryTutorial(),
  GameKind.tents => tentsTutorial(),
  GameKind.hashi => hashiTutorial(),
  GameKind.colorSort => colorSortTutorial(),
  GameKind.nonogram => nonogramTutorial(),
  GameKind.parcels => parcelsTutorial(),
};
