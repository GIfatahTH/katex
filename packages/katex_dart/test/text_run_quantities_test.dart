import 'package:katex_dart/src/build/text_run_quantities.dart';
import 'package:test/test.dart';

/// [keepQuantitiesLtr] with its invisible marks shown as `|`.
String _marked(String text) => keepQuantitiesLtr(text).replaceAll('\u200e', '|');

void main() {
  group('keepQuantitiesLtr', () {
    void check(String name, Map<String, String> cases) => test(name, () {
      cases.forEach((text, want) => expect(_marked(text), want, reason: text));
    });

    check('a number keeps its unit', {
      'الحرارة 15 °C مرتفعة': 'الحرارة |15 °C| مرتفعة',
      'السرعة 5 m/s ثابتة': 'السرعة |5 m/s| ثابتة',
      'نسبة 80% من': 'نسبة |80%| من',
      'زاوية 30° حادة': 'زاوية |30°| حادة',
      'التسارع 9.8 m/s² هنا': 'التسارع |9.8 m/s²| هنا',
      'السعة 452 J/(kg·°C) للنحاس': 'السعة |452 J/(kg·°C)| للنحاس',
      '(درجته 20 °C) ثم': '(درجته |20 °C|) ثم',
    });

    check('a number keeps its sign', {
      'الشحنة -5 سالبة': 'الشحنة |-5| سالبة',
      'بين (-5 °C) و+3': 'بين (|-5 °C|) و+3',
    });

    check('ranges and calculations stay in one piece', {
      'من 3-5 كرات': 'من |3-5| كرات',
      'حيث 2 + 3 = 5 دائما': 'حيث |2 + 3 = 5| دائما',
      'بين 10%-20% منها': 'بين |10%-20%| منها',
    });

    check('sentence punctuation is not part of a quantity', {
      'كتلته 5 kg.': 'كتلته |5 kg|.',
      'كتلته 5 kg، ثم': 'كتلته |5 kg|، ثم',
      'خطأ 1: C صغير': 'خطأ 1: C صغير',
      'المرحلة 1 - 3 كرات': 'المرحلة 1 - 3 كرات',
      'كتلة (2): 80 g': 'كتلة (2): |80 g|',
    });

    check('a number on its own is left alone', {
      'خطأ 1: إهمال': 'خطأ 1: إهمال',
      'من 3 إلى 7.5': 'من 3 إلى 7.5',
      'جزيء H2O هنا': 'جزيء H2O هنا',
      'قوة الرياح': 'قوة الرياح',
    });
  });
}
