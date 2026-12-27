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
      expect(_runs('(أب) x ج.'), [
        (start: 1, end: 3, text: 'أب', rtl: true),
        (start: 7, end: 8, text: 'ج', rtl: true),
      ]);
    });

    test('has no run without a complex script', () {
      expect(_runs('a (b) 1'), isEmpty);
      expect(_runs('( : )'), isEmpty);
    });

    test('widens through brackets in both directions until balanced', () {
      expect(_runs('[(أ) ب (ج)]').single.text, '(أ) ب (ج)');
      expect(_runs('([أ] ب)').single.text, '[أ] ب');
    });

    test('leaves a stray bracket outside the phrase alone', () {
      expect(_runs(') أ ب (').single.text, 'أ ب');
    });
  });
}
