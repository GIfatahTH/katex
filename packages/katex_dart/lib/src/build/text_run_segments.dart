/// Decides which nodes of a `\text{}` body are shaped together as one run.
///
/// Boxes are laid out left to right, so every run boundary inside a
/// right-to-left phrase shows the two sides in reverse reading order. A run
/// therefore has to span the whole phrase, including the spaces and punctuation
/// between its words. Spaces and punctuation around the phrase are left to
/// KaTeX, and so is anything next to Latin or digits.
library;

import 'package:katex_dart/src/ast/parse_node.dart' as ast;
import 'package:katex_dart/src/build/text_run.dart';

/// A run covering the body nodes from [start] up to [end] (exclusive).
typedef TextRun = ({int start, int end, String text, bool rtl});

const Set<String> _spaces = {' ', r'\ ', r'\space', r'\nobreakspace'};

const Set<String> _punctuation = {
  '.', ',', ':', ';', '!', '?', '-', '+', '/', '=', '*', '|', '"', //
  '«', '»', '…', '–', '—', '×', '÷', '(', ')', '[', ']',
};

/// The parser folds `--` and `---` into one node; inside a run the dash itself
/// has to be written.
const Map<String, String> _dashLigatures = {'--': '–', '---': '—'};

const Map<String, String> _openerOf = {')': '(', ']': '['};

typedef _Piece = ({String text, bool complex});

/// What [node] adds to a run, or null if no run can pass through it.
_Piece? _pieceOf(ast.ParseNode node) {
  if (node is ast.SpacingNode) {
    return _spaces.contains(node.text) ? (text: ' ', complex: false) : null;
  }
  if (node is! ast.SymbolParseNode || node.text.isEmpty) return null;
  final text = node.text;
  if (isComplexScript(text.runes.first)) return (text: text, complex: true);
  final dash = _dashLigatures[text];
  if (dash != null) return (text: dash, complex: false);
  return _punctuation.contains(text) ? (text: text, complex: false) : null;
}

/// The runs of [body], in source order and without overlap.
List<TextRun> findTextRuns(List<ast.ParseNode> body) {
  final runs = <TextRun>[];
  var stretch = <_Piece>[];
  for (var i = 0; i <= body.length; i++) {
    final piece = i < body.length ? _pieceOf(body[i]) : null;
    if (piece != null) {
      stretch.add(piece);
    } else if (stretch.isNotEmpty) {
      _addRuns(stretch, i - stretch.length, runs);
      stretch = <_Piece>[];
    }
  }
  return runs;
}

/// Adds the runs of one [stretch], whose first node is at [offset] in the body.
void _addRuns(List<_Piece> stretch, int offset, List<TextRun> runs) {
  final first = stretch.indexWhere((p) => p.complex);
  if (first < 0) return;
  final last = stretch.lastIndexWhere((p) => p.complex);

  void add(int from, int to) {
    final pieces = stretch.sublist(from, to + 1);
    final text = pieces.map((p) => p.text).join();
    runs.add((
      start: offset + from,
      end: offset + to + 1,
      text: text,
      rtl: text.runes.any(isRtl),
    ));
  }

  final phrase = _closeBrackets(stretch, first, last);
  if (phrase != null) {
    add(phrase.$1, phrase.$2);
    return;
  }

  // Unbalanced brackets: one run per unbroken word.
  int? wordStart;
  for (var i = first; i <= last; i++) {
    if (!stretch[i].complex) continue;
    wordStart ??= i;
    if (i == last || !stretch[i + 1].complex) {
      add(wordStart, i);
      wordStart = null;
    }
  }
}

/// Widens `first..last` until no bracket pair crosses its ends, or returns null
/// if a bracket inside it has no properly nested partner.
(int, int)? _closeBrackets(List<_Piece> stretch, int first, int last) {
  final partner = <int, int>{};
  final open = <int>[];
  for (var i = 0; i < stretch.length; i++) {
    final text = stretch[i].text;
    if (text == '(' || text == '[') {
      open.add(i);
    } else if (open.isNotEmpty && stretch[open.last].text == _openerOf[text]) {
      final j = open.removeLast();
      partner[i] = j;
      partner[j] = i;
    }
  }

  var from = first;
  var to = last;
  // `from..to` is walked once: `low` and `high` are the part already checked.
  var low = first;
  var high = first - 1;
  while (low > from || high < to) {
    final i = high < to ? ++high : --low;
    final text = stretch[i].text;
    if (text != '(' && text != '[' && !_openerOf.containsKey(text)) continue;
    final j = partner[i];
    if (j == null) return null;
    if (j < from) from = j;
    if (j > to) to = j;
  }
  return (from, to);
}
