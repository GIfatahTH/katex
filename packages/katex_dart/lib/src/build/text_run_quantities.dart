/// Keeps quantities readable inside a right-to-left run.
library;

/// U+200E: an invisible character that counts as left-to-right.
const String _ltrMark = '\u200e';

const String _number = r'\d+(?:[.,]\d+)*';
const String _unitName = '°?[A-Za-zµμΩÅ]+[⁺⁻⁰¹²³⁴⁵⁶⁷⁸⁹]*';
const String _unit =
    '(?:$_unitName(?:[/·.×]$_unitName)*(?:/\\($_unitName(?:[·.×]$_unitName)*\\))?'
    '|[%‰°])';
const String _quantity = '$_number(?: ?$_unit)?';

/// A sign belongs to the number it touches, unless it follows a word.
const String _sign = r'(?:(?<![\p{L}\p{N})\]])[-+−±])?';

/// A spaced hyphen is a dash between two phrases, not a calculation.
const String _operator = '(?: ?[+−×÷=<>≤≥≈/] ?|[-–])';

final RegExp _quantities = RegExp(
  '$_sign(?<![A-Za-z\\d.,])$_quantity(?:$_operator$_quantity)*',
  unicode: true,
);
final RegExp _plainNumber = RegExp('^$_number\$');

/// Marks the quantities of [text] so that each reads left to right.
///
/// After an Arabic letter, Unicode's bidi rules order a number and the sign or
/// unit next to it right to left: `15 °C` shows as `C° 15`, `-5` as `5-`. The
/// marks around a quantity (`15 °C`, `-5`, `80%`, `2 + 3 = 5`) stop that. They
/// have no width, so a run is measured without them.
String keepQuantitiesLtr(String text) => text.replaceAllMapped(_quantities, (m) {
  final quantity = m[0]!;
  return _plainNumber.hasMatch(quantity) ? quantity : '$_ltrMark$quantity$_ltrMark';
});
