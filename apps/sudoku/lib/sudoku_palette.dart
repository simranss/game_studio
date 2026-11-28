import 'package:flutter/material.dart';

/// The board's colours. Sudoku players read colour constantly (selected
/// cell, its row/column/box, the same digit elsewhere, mistakes), so these
/// are tuned by hand for light and dark rather than taken from the seed.
class SudokuPalette {
  final Color background;
  final Color thickLine, thinLine;
  final Color selected, peer, sameDigit, wrongCell;
  final Color given, entered, wrong, note;
  final Color label, value, tool, pad, accent;

  const SudokuPalette({
    required this.background,
    required this.thickLine,
    required this.thinLine,
    required this.selected,
    required this.peer,
    required this.sameDigit,
    required this.wrongCell,
    required this.given,
    required this.entered,
    required this.wrong,
    required this.note,
    required this.label,
    required this.value,
    required this.tool,
    required this.pad,
    required this.accent,
  });

  static const light = SudokuPalette(
    background: Color(0xFFFFFFFF),
    thickLine: Color(0xFF344861),
    thinLine: Color(0xFFBEC6D4),
    selected: Color(0xFFBBDEFB),
    peer: Color(0xFFE2EBF3),
    sameDigit: Color(0xFFC3D7EA),
    wrongCell: Color(0xFFF7CFD6),
    given: Color(0xFF1B1B1F),
    entered: Color(0xFF325AAF),
    wrong: Color(0xFFE55C6C),
    note: Color(0xFF6E7C8C),
    label: Color(0xFF94A3B7),
    value: Color(0xFF344861),
    tool: Color(0xFF6E7C8C),
    pad: Color(0xFF5A6B87),
    accent: Color(0xFF325AAF),
  );

  static const dark = SudokuPalette(
    background: Color(0xFFFFFFFF),
    thickLine: Color(0xFF344861),
    thinLine: Color(0xFFBEC6D4),
    selected: Color(0xFFBBDEFB),
    peer: Color(0xFFE2EBF3),
    sameDigit: Color(0xFFC3D7EA),
    wrongCell: Color(0xFFF7CFD6),
    given: Color(0xFF1B1B1F),
    entered: Color(0xFF325AAF),
    wrong: Color(0xFFE55C6C),
    note: Color(0xFF6E7C8C),
    label: Color(0xFF94A3B7),
    value: Color(0xFF344861),
    tool: Color(0xFF6E7C8C),
    pad: Color(0xFF5A6B87),
    accent: Color(0xFF325AAF),
  );

  static SudokuPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
