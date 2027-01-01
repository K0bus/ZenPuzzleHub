import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// Élément d'un plateau peint pour le lecteur d'écran (`semanticsBuilder`).
///
/// Sans [onTap], il est seulement lu. [longPressHint] dit à quoi sert l'appui
/// long (« poser un roi »).
CustomPainterSemantics boardNode(
  Rect rect,
  String label, {
  bool? selected,
  VoidCallback? onTap,
  VoidCallback? onLongPress,
  String? longPressHint,
}) => CustomPainterSemantics(
  rect: rect,
  properties: SemanticsProperties(
    label: label,
    button: onTap != null,
    selected: selected,
    textDirection: TextDirection.ltr,
    onTap: onTap,
    onLongPress: onLongPress,
    hintOverrides: longPressHint == null
        ? null
        : SemanticsHintOverrides(onLongPressHint: longPressHint),
  ),
);

/// « ligne 2, colonne 3, soleil, fixe » pour la case [cell] d'une grille de
/// [columns] colonnes ; les détails vides sont ignorés.
String cellLabel(int cell, int columns, List<String> details) => [
  'ligne ${cell ~/ columns + 1}',
  'colonne ${cell % columns + 1}',
  for (final d in details)
    if (d.isNotEmpty) d,
].join(', ');
