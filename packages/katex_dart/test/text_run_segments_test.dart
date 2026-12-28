import 'package:katex_dart/src/ast/parse_node.dart' as ast;
import 'package:katex_dart/src/build/text_run_segments.dart';
import 'package:katex_dart/src/parse/parse_tree.dart';
import 'package:katex_dart/src/parse/settings.dart';
import 'package:test/test.dart';

List<TextRun> _runs(String text) {
  final node = parseTree('\\text{$text}', Settings()).single as ast.TextNode;
  return findTextRuns(node.body);
}

void main() {
  group('findTextRuns', () {
    test('returns node ranges with an exclusive end', () {
      expect(_runs(' أب 1 '), [(start: 1, end: 5, text: 'أب 1', rtl: true)]);
    });

    test('a node it cannot write splits the text', () {
      expect(_runs(r'أ\,ب'), [
        (start: 0, end: 1, text: 'أ', rtl: true),
        (start: 2, end: 3, text: 'ب', rtl: true),
      ]);
    });

    test('has no run without a complex script', () {
      expect(_runs('a (b) 1'), isEmpty);
      expect(_runs('( : )'), isEmpty);
    });
  });
}
