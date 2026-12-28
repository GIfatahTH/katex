/// Decides which nodes of a `\text{}` body are shaped together as one run.
///
/// Boxes are laid out left to right, so every run boundary inside a
/// right-to-left phrase shows the two sides in reverse reading order. A text
/// that holds a complex script is therefore one run from end to end, with its
/// digits, signs and Latin: ordering them is the text engine's job. Only the
/// spaces around it, and what is not text (a formula, a kern), stay outside.
library;

import 'package:katex_dart/src/ast/parse_node.dart' as ast;
import 'package:katex_dart/src/build/text_run.dart';
import 'package:katex_dart/src/symbols/symbols.dart';
import 'package:katex_dart/src/symbols/unicode_symbols.dart';
import 'package:katex_dart/src/symbols/unicode_symbols.g.dart';

/// A run covering the body nodes from [start] up to [end] (exclusive).
typedef TextRun = ({int start, int end, String text, bool rtl});

const Set<String> _spaces = {' ', r'\ ', r'\space', r'\nobreakspace'};

/// The combining mark of each text accent command: `\'` to U+0301.
final Map<String, String> _markOf = {
  for (final e in unicodeAccents.entries) e.value.text: e.key,
};

/// The accented letter of each base and mark: `e` + U+0301 to `é`.
final Map<String, String> _precomposed = {
  for (final e in unicodeSymbols.entries) e.value: e.key,
};

/// The characters [node] shows, or null if it is not plain text.
String? _textOf(ast.ParseNode node) => switch (node) {
  ast.SpacingNode() => _spaces.contains(node.text) ? ' ' : null,
  ast.AccentTokenNode() || ast.OpTokenNode() => null,
  ast.SymbolParseNode() => _symbolText(node),
  ast.OrdGroupNode() => _joined(node.body),
  ast.AccentNode() => _accentedText(node),
  _ => null,
};

/// A character is written as itself: KaTeX's table swaps some (`·`) for ones
/// only its own fonts have. A command or ligature (`\%`, `--`) is written as
/// what it stands for.
String? _symbolText(ast.SymbolParseNode node) => switch (node.text) {
  '' => null,
  final text when text.runes.length == 1 => text,
  final text => Symbols.lookup(node.mode, text)?.replace,
};

String? _joined(List<ast.ParseNode> nodes) {
  final out = StringBuffer();
  for (final node in nodes) {
    final text = _textOf(node);
    if (text == null) return null;
    out.write(text);
  }
  return out.toString();
}

/// The parser splits `é` into an accent over `e`; in a run it is one letter.
String? _accentedText(ast.AccentNode node) {
  final mark = _markOf[node.label];
  final base = switch (_textOf(node.base)) {
    'ı' => 'i',
    'ȷ' => 'j',
    final text => text,
  };
  if (mark == null || base == null) return null;
  return _precomposed['$base$mark'] ?? '$base$mark';
}

/// The runs of [body], in source order and without overlap.
List<TextRun> findTextRuns(List<ast.ParseNode> body) {
  final runs = <TextRun>[];
  var stretch = <String>[];
  for (var i = 0; i <= body.length; i++) {
    final text = i < body.length ? _textOf(body[i]) : null;
    if (text != null) {
      stretch.add(text);
    } else if (stretch.isNotEmpty) {
      final run = _runOf(stretch, i - stretch.length);
      if (run != null) runs.add(run);
      stretch = <String>[];
    }
  }
  return runs;
}

/// The run of one [stretch] of texts, whose first node is at [offset] in the
/// body, or null if KaTeX can build all of it.
TextRun? _runOf(List<String> stretch, int offset) {
  if (!stretch.any((t) => t.runes.any(isComplexScript))) return null;
  final first = stretch.indexWhere((t) => t != ' ');
  final last = stretch.lastIndexWhere((t) => t != ' ');
  final text = stretch.sublist(first, last + 1).join();
  return (
    start: offset + first,
    end: offset + last + 1,
    text: text,
    rtl: text.runes.any(isRtl),
  );
}
