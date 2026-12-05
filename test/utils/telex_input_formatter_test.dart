import 'package:aicos_mobile/utils/telex_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Types [keys] one by one, as a laptop keyboard does, through the formatter.
String type(String keys, {String start = ''}) {
  const f = TelexInputFormatter();
  var value = TextEditingValue(
    text: start,
    selection: TextSelection.collapsed(offset: start.length),
  );
  for (final k in keys.split('')) {
    final at = value.selection.baseOffset;
    final next = TextEditingValue(
      text: value.text.substring(0, at) + k + value.text.substring(at),
      selection: TextSelection.collapsed(offset: at + 1),
    );
    value = f.formatEditUpdate(value, next);
  }
  return value.text;
}

void main() {
  test('telex words', () {
    final cases = {
      'tieesng vieejt': 'tiếng việt',
      'caf phee suwax ddas': 'cà phê sữa đá',
      'Ddoof uoongs ngonj': 'Đồ uống ngọn',
      'nguwowif': 'người',
      'muoonss': 'muôns',
      'hoaf': 'hoà',
      'quas giaf': 'quá già',
      'gif': 'gì',
      'thuyr': 'thuỷ',
      'khoong ddawngs': 'không đắng',
      'ass': 'as',
      'aaa': 'aa',
      'tieengs': 'tiếng',
      'cuwar': 'cửa',
      'TIEESNG': 'TIẾNG',
      'thanks': 'thanks',
      'ok': 'ok',
      'hello': 'hello',
    };
    cases.forEach((keys, want) => expect(type(keys), want, reason: keys));
  });

  test('a tone moves when typed again on a later vowel', () {
    expect(type('hoas'), 'hoá');
    expect(type('toans'), 'toán');
    expect(type('chuyeenj'), 'chuyện');
  });

  test('paste and suggestions pass untouched', () {
    const f = TelexInputFormatter();
    const old = TextEditingValue(
      text: 'tie',
      selection: TextSelection.collapsed(offset: 3),
    );
    const pasted = TextEditingValue(
      text: 'tieees',
      selection: TextSelection.collapsed(offset: 6),
    );
    expect(f.formatEditUpdate(old, pasted).text, 'tieees');
  });

  test('typing in the middle keeps the text after the cursor', () {
    const f = TelexInputFormatter();
    const old = TextEditingValue(
      text: 'tie ngon',
      selection: TextSelection.collapsed(offset: 3),
    );
    const next = TextEditingValue(
      text: 'tiee ngon',
      selection: TextSelection.collapsed(offset: 4),
    );
    final got = f.formatEditUpdate(old, next);
    expect(got.text, 'tiê ngon');
    expect(got.selection.baseOffset, 3);
  });
}
