import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zen_puzzle_hub/core/engine/difficulty.dart';
import 'package:zen_puzzle_hub/core/engine/game_controller.dart';
import 'package:zen_puzzle_hub/core/engine/game_session.dart';
import 'package:zen_puzzle_hub/core/progress/game_kind.dart';
import 'package:zen_puzzle_hub/features/arrows/engine/arrows_engine.dart';
import 'package:zen_puzzle_hub/features/arrows/state/arrows_controller.dart';
import 'package:zen_puzzle_hub/features/binary/engine/binary_engine.dart';
import 'package:zen_puzzle_hub/features/binary/state/binary_controller.dart';
import 'package:zen_puzzle_hub/features/colorsort/engine/colorsort_engine.dart';
import 'package:zen_puzzle_hub/features/colorsort/state/colorsort_controller.dart';
import 'package:zen_puzzle_hub/features/flood/engine/flood_engine.dart';
import 'package:zen_puzzle_hub/features/flood/state/flood_controller.dart';
import 'package:zen_puzzle_hub/features/hashi/engine/hashi_engine.dart';
import 'package:zen_puzzle_hub/features/hashi/state/hashi_controller.dart';
import 'package:zen_puzzle_hub/features/kings/engine/kings_engine.dart';
import 'package:zen_puzzle_hub/features/kings/state/kings_controller.dart';
import 'package:zen_puzzle_hub/features/lights/engine/lights_engine.dart';
import 'package:zen_puzzle_hub/features/lights/state/lights_controller.dart';
import 'package:zen_puzzle_hub/features/mahjong/engine/mahjong_engine.dart';
import 'package:zen_puzzle_hub/features/mahjong/state/mahjong_controller.dart';
import 'package:zen_puzzle_hub/features/nonogram/engine/nonogram_engine.dart';
import 'package:zen_puzzle_hub/features/nonogram/state/nonogram_controller.dart';
import 'package:zen_puzzle_hub/features/numbersum/engine/numbersum_engine.dart';
import 'package:zen_puzzle_hub/features/numbersum/state/numbersum_controller.dart';
import 'package:zen_puzzle_hub/features/parcels/engine/parcels_engine.dart';
import 'package:zen_puzzle_hub/features/parcels/state/parcels_controller.dart';
import 'package:zen_puzzle_hub/features/pipes/engine/pipes_engine.dart';
import 'package:zen_puzzle_hub/features/pipes/state/pipes_controller.dart';
import 'package:zen_puzzle_hub/features/slide/engine/slide_engine.dart';
import 'package:zen_puzzle_hub/features/slide/state/slide_controller.dart';
import 'package:zen_puzzle_hub/features/snap/engine/snap_engine.dart';
import 'package:zen_puzzle_hub/features/snap/state/snap_controller.dart';
import 'package:zen_puzzle_hub/features/sudoku/engine/sudoku_engine.dart';
import 'package:zen_puzzle_hub/features/sudoku/state/sudoku_controller.dart';
import 'package:zen_puzzle_hub/features/tents/engine/tents_engine.dart';
import 'package:zen_puzzle_hub/features/tents/state/tents_controller.dart';

/// Une fabrique de contrôleurs neufs sur une même grille, et un geste au
/// hasard (coup, trait ou annulation) sur l'un d'eux.
typedef _Game = (
  GameController Function(),
  void Function(GameController, Random),
);

_Game _game(GameKind kind, GameSession s) {
  switch (kind) {
    case GameKind.arrows:
      final p = ArrowsEngine.generate(s);
      return (
        () => ArrowsController(p),
        (c, r) => (c as ArrowsController).tapCell(r.nextInt(c.occupied.length)),
      );
    case GameKind.binary:
      final p = BinaryEngine.generate(s);
      return (
        () => BinaryController(p),
        (c, r) => r.nextInt(5) == 0
            ? (c as BinaryController).undo()
            : (c as BinaryController).tap(r.nextInt(c.cells.length)),
      );
    case GameKind.flood:
      final p = FloodEngine.generate(s);
      return (
        () => FloodController(p),
        (c, r) => r.nextInt(3) == 0
            ? (c as FloodController).undo()
            : (c as FloodController).play(r.nextInt(p.colors)),
      );
    case GameKind.hashi:
      final p = HashiEngine.generate(s);
      return (
        () => HashiController(p),
        (c, r) => r.nextInt(5) == 0
            ? (c as HashiController).undo()
            : (c as HashiController).cycle(r.nextInt(c.counts.length)),
      );
    case GameKind.kings:
      final p = KingsEngine.generate(s);
      return (
        () => KingsController(p),
        (k, r) {
          final c = k as KingsController;
          int cell() => r.nextInt(c.marks.length);
          switch (r.nextInt(8)) {
            case 0:
              c.undo();
            case 1:
              c.beginStroke();
              // Un second doigt peut poser un roi ou annuler en plein trait.
              for (var i = 0; i < 6; i++) {
                c.paintDot(cell(), add: r.nextBool());
                if (r.nextInt(6) == 0) c.undo();
                if (r.nextInt(6) == 0) c.longPress(p.solution[0]);
              }
              if (r.nextBool()) c.endStroke();
            case 2 when r.nextInt(3) == 0:
              final row = r.nextInt(c.size);
              for (var i = row * c.size; i < (row + 1) * c.size; i++) {
                if (p.isKing(i)) c.longPress(i);
              }
            default:
              c.tap(cell());
          }
        },
      );
    case GameKind.lights:
      final p = LightsEngine.generate(s);
      return (
        () => LightsController(p),
        (c, r) => r.nextInt(4) == 0
            ? (c as LightsController).undo()
            : (c as LightsController).tap(r.nextInt(c.lit.length)),
      );
    case GameKind.nonogram:
      final p = NonogramEngine.generate(s);
      return (
        () => NonogramController(p),
        (k, r) {
          final c = k as NonogramController;
          int cell() => r.nextInt(c.marks.length);
          switch (r.nextInt(6)) {
            case 0:
              c.undo();
            case 1:
              c.toggleMode();
            case 2:
              // L'écran finit toujours un trait avant d'en ouvrir un autre.
              c.endStroke();
              c.beginStroke(
                r.nextBool() ? NonoMark.filled : NonoMark.crossed,
                cell(),
              );
              for (var i = 0; i < 5; i++) {
                c.paint(cell());
              }
              if (r.nextBool()) c.endStroke();
            default:
              c.endStroke();
              c.tap(cell(), cross: r.nextBool());
          }
        },
      );
    case GameKind.pipes:
      final p = PipesEngine.generate(s);
      return (
        () => PipesController(p),
        (c, r) => r.nextInt(4) == 0
            ? (c as PipesController).undo()
            : (c as PipesController).rotate(r.nextInt(c.masks.length)),
      );
    case GameKind.slide:
      final p = SlideEngine.generate(s);
      return (
        () => SlideController(p),
        (c, r) => r.nextInt(5) == 0
            ? (c as SlideController).undo()
            : (c as SlideController).move(r.nextInt(c.tiles.length)),
      );
    case GameKind.snap:
      final p = SnapEngine.generate(s);
      return (
        () => SnapController(p),
        (k, r) {
          final c = k as SnapController;
          switch (r.nextInt(6)) {
            case 0:
              c.undo();
            case 1:
              c.start(r.nextInt(c.size * c.size));
              if (r.nextBool()) c.end();
            default:
              if (c.trail.isEmpty) c.start(p.path.first);
              for (var i = 0; i < 3; i++) {
                final near = SnapEngine.neighbors(c.size, c.trail.last);
                c.moveTo(near.elementAt(r.nextInt(near.length)));
              }
              if (r.nextInt(4) == 0) c.end();
          }
        },
      );
    case GameKind.sudoku:
      final p = SudokuEngine.generate(s);
      return (
        () => SudokuController(p),
        (k, r) {
          final c = k as SudokuController;
          switch (r.nextInt(7)) {
            case 0:
              c.undo();
            case 1:
              c.toggleNotes();
            case 2:
              c.erase();
            default:
              final i = r.nextInt(c.values.length);
              c.select(i);
              c.input(
                c.notesMode || r.nextInt(60) == 0
                    ? 1 + r.nextInt(c.size)
                    : p.solution[i],
              );
          }
        },
      );
    case GameKind.tents:
      final p = TentsEngine.generate(s);
      return (
        () => TentsController(p),
        (k, r) {
          final c = k as TentsController;
          int cell() => r.nextInt(c.marks.length);
          switch (r.nextInt(5)) {
            case 0:
              c.undo();
            case 1:
              c.dragEnd();
              c.dragStart(cell());
              for (var i = 0; i < 5; i++) {
                c.dragOver(cell());
              }
              if (r.nextBool()) c.dragEnd();
            default:
              c.tap(cell());
          }
        },
      );
    case GameKind.mahjong:
      final p = MahjongEngine.generate(s);
      return (
        () => MahjongController(p, s.seed),
        (k, r) {
          final c = k as MahjongController;
          final free = [
            for (var i = 0; i < c.present.length; i++)
              if (c.present[i] && c.isFree(i)) i,
          ];
          final i = free[r.nextInt(free.length)];
          // Un geste sur deux vise une vraie paire, pour avancer.
          final pair = free.where((j) => j != i && c.faces[j] == c.faces[i]);
          if (r.nextInt(30) == 0) {
            c.shuffle();
          } else {
            c.tap(i);
            if (pair.isNotEmpty && r.nextBool()) c.tap(pair.first);
          }
        },
      );
    case GameKind.colorSort:
      final p = ColorSortEngine.generate(s);
      return (
        () => ColorSortController(p),
        (k, r) {
          final c = k as ColorSortController;
          switch (r.nextInt(12)) {
            case 0 || 1:
              c.undo();
            case 2 when r.nextInt(4) == 0:
              c.addTube();
            default:
              c.tap(r.nextInt(c.tubes.length));
          }
        },
      );
    case GameKind.numberSum:
      final p = NumberSumEngine.generate(s);
      return (
        () => NumberSumController(p),
        (k, r) {
          final c = k as NumberSumController;
          switch (r.nextInt(8)) {
            case 0:
              c.toggleMode();
            case 1:
              c.toggleLock(r.nextInt(c.size * 2));
            default:
              c.tap(r.nextInt(c.marks.length), longPress: r.nextInt(6) == 0);
          }
        },
      );
    case GameKind.parcels:
      final p = ParcelsEngine.generate(s);
      return (
        () => ParcelsController(p),
        (k, r) {
          final c = k as ParcelsController;
          int cell() => r.nextInt(c.size * c.size);
          switch (r.nextInt(6)) {
            case 0:
              c.undo();
            case 1 || 2:
              c.tap(cell());
            default:
              c.dragStart(cell());
              for (var i = 0; i < 3; i++) {
                c.dragOver(cell());
              }
              // Trait fini, annulé, ou encore en cours à la sauvegarde.
              switch (r.nextInt(6)) {
                case 0:
                  c.dragCancel();
                case 1:
                  break;
                default:
                  c.dragEnd();
              }
          }
        },
      );
  }
}

/// Après n'importe quelle suite de gestes, la sauvegarde d'une partie en cours
/// doit toujours se reprendre à l'identique, et continuer pareil.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in GameKind.values) {
    test('${kind.title} : toute partie en cours se reprend', () {
      for (final variant in kind.variants) {
        final (create, act) = _game(
          kind,
          GameSession(
            kind: kind,
            type: SessionType.free,
            difficulty: Difficulty.easy,
            seed: 11,
            variant: variant.id,
          ),
        );
        for (var seed = 0; seed < 12; seed++) {
          final r = Random(seed);
          var c = create();
          for (var step = 0; step < 120 && !c.isOver; step++) {
            act(c, r);
            if (r.nextInt(10) == 0) c.showHint();
            if (c.isOver || r.nextInt(4) != 0) continue;
            final saved =
                jsonDecode(jsonEncode(c.snapshot())) as Map<String, dynamic>;
            final back = create();
            final where = '${variant.id}, graine $seed, geste $step';
            expect(back.resume(saved), isTrue, reason: where);
            expect(
              jsonEncode({...back.snapshot(), 'ms': 0}),
              jsonEncode({...saved, 'ms': 0}),
              reason: where,
            );
            if (r.nextInt(5) == 0) c = back;
          }
        }
      }
    });
  }
}
