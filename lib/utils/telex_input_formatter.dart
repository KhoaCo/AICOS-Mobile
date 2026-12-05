import 'package:flutter/services.dart';

/// Vietnamese Telex typing for text fields that take Vietnamese (chat, notes, names).
///
/// A phone keyboard with Vietnamese already sends finished letters ("tiếng"); this is for keys that reach the field one
/// letter at a time, such as a laptop keyboard on the emulator or a hardware keyboard, where "tieesng" must become "tiếng".
/// It only acts when exactly one letter was typed at the cursor, so pasted text and keyboard suggestions pass untouched.
class TelexInputFormatter extends TextInputFormatter {
  const TelexInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final sel = newValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return newValue;
    final text = newValue.text;
    final cursor = sel.baseOffset;
    if (text.length != oldValue.text.length + 1 || cursor < 1) return newValue;
    // The edit must be one character put in at the cursor, nothing else changed.
    if (text.substring(0, cursor - 1) + text.substring(cursor) !=
        oldValue.text) {
      return newValue;
    }
    final key = text[cursor - 1];
    var start = cursor - 1;
    while (start > 0 && telexIsLetter(text[start - 1])) {
      start--;
    }
    final word = text.substring(start, cursor - 1);
    final typed = telexApply(word, key);
    if (typed == null) return newValue;
    final next = text.substring(0, start) + typed + text.substring(cursor);
    return TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + typed.length),
    );
  }
}

const _rows = [
  'aáàảãạ',
  'ăắằẳẵặ',
  'âấầẩẫậ',
  'eéèẻẽẹ',
  'êếềểễệ',
  'iíìỉĩị',
  'oóòỏõọ',
  'ôốồổỗộ',
  'ơớờởỡợ',
  'uúùủũụ',
  'ưứừửữự',
  'yýỳỷỹỵ',
];

const _tones = {'s': 1, 'f': 2, 'r': 3, 'x': 4, 'j': 5, 'z': 0};

/// A vowel split into its plain letter (a, ă, â, …), its tone (0 = none, 1–5 = sắc huyền hỏi ngã nặng) and its case.
class _Vowel {
  const _Vowel(this.base, this.tone, this.upper);
  final String base;
  final int tone;
  final bool upper;

  String get char {
    final c = _rows.firstWhere((r) => r[0] == base)[tone];
    return upper ? c.toUpperCase() : c;
  }

  _Vowel withBase(String b) => _Vowel(b, tone, upper);
  _Vowel withTone(int t) => _Vowel(base, t, upper);
}

_Vowel? _vowel(String ch) {
  final lower = ch.toLowerCase();
  for (final row in _rows) {
    final i = row.indexOf(lower);
    if (i >= 0) return _Vowel(row[0], i, lower != ch);
  }
  return null;
}

bool telexIsLetter(String ch) {
  if (_vowel(ch) != null) return true;
  final c = ch.toLowerCase();
  return c == 'đ' || (c.codeUnitAt(0) >= 0x61 && c.codeUnitAt(0) <= 0x7a);
}

/// What [word] becomes when the Telex [key] is typed after it, or null when the key is just a letter there.
String? telexApply(String word, String key) {
  if (word.isEmpty) return null;
  final k = key.toLowerCase();
  final chars = word.split('');

  // The vowels of the word; "qu" and "gi" before another vowel count as the first consonant.
  final vowelAt = <int>[];
  for (var i = 0; i < chars.length; i++) {
    if (_vowel(chars[i]) != null) vowelAt.add(i);
  }
  if (vowelAt.length > 1) {
    final first = chars[0].toLowerCase();
    final v0 = _vowel(chars[vowelAt[0]])!;
    if (vowelAt[0] == 1 &&
        ((first == 'q' && v0.base == 'u') ||
            (first == 'g' && v0.base == 'i' && v0.tone == 0))) {
      vowelAt.removeAt(0);
    }
  }
  // Only one group of vowels, and nothing after it but a Vietnamese end consonant.
  for (var i = 1; i < vowelAt.length; i++) {
    if (vowelAt[i] != vowelAt[i - 1] + 1) return null;
  }
  if (vowelAt.isNotEmpty) {
    final tail = word.substring(vowelAt.last + 1).toLowerCase();
    const ends = {'', 'c', 'ch', 'm', 'n', 'ng', 'nh', 'p', 't'};
    if (!ends.contains(tail)) return null;
  }

  if (k == 'd') {
    final first = chars[0];
    if (first.toLowerCase() == 'd') {
      chars[0] = first == 'D' ? 'Đ' : 'đ';
      return chars.join();
    }
    if (first.toLowerCase() == 'đ' && chars.length == 1) {
      return '${first == 'Đ' ? 'D' : 'd'}$key';
    }
    return null;
  }
  if (vowelAt.isEmpty) return null;
  final vs = [for (final i in vowelAt) _vowel(chars[i])!];

  void put(int n, _Vowel v) => chars[vowelAt[n]] = v.char;

  if (k == 'a' || k == 'e' || k == 'o') {
    final hat = {'a': 'â', 'e': 'ê', 'o': 'ô'}[k]!;
    final sameRoot = {
      'a': ['a', 'ă', 'â'],
      'e': ['e', 'ê'],
      'o': ['o', 'ơ', 'ô'],
    }[k]!;
    for (var n = vs.length - 1; n >= 0; n--) {
      if (!sameRoot.contains(vs[n].base)) continue;
      if (vs[n].base == hat) {
        put(n, vs[n].withBase(k));
        return chars.join() + key;
      }
      put(n, vs[n].withBase(hat));
      return chars.join();
    }
    return null;
  }

  if (k == 'w') {
    // "uo" takes the horn on both letters: ươ.
    for (var n = 0; n + 1 < vs.length; n++) {
      if (vs[n].base == 'u' && vs[n + 1].base == 'o') {
        put(n, vs[n].withBase('ư'));
        put(n + 1, vs[n + 1].withBase('ơ'));
        return chars.join();
      }
      if (vs[n].base == 'ư' && vs[n + 1].base == 'ơ') {
        put(n, vs[n].withBase('u'));
        put(n + 1, vs[n + 1].withBase('o'));
        return chars.join() + key;
      }
    }
    for (var n = vs.length - 1; n >= 0; n--) {
      const horn = {'a': 'ă', 'o': 'ơ', 'u': 'ư', 'â': 'ă', 'ô': 'ơ'};
      const plain = {'ă': 'a', 'ơ': 'o', 'ư': 'u'};
      final b = vs[n].base;
      if (plain.containsKey(b)) {
        put(n, vs[n].withBase(plain[b]!));
        return chars.join() + key;
      }
      if (horn.containsKey(b)) {
        put(n, vs[n].withBase(horn[b]!));
        return chars.join();
      }
    }
    return null;
  }

  final tone = _tones[k];
  if (tone == null) return null;
  final current = vs.indexWhere((v) => v.tone != 0);
  if (tone == 0) {
    if (current < 0) return null;
    put(current, vs[current].withTone(0));
    return chars.join();
  }
  if (current >= 0 && vs[current].tone == tone) {
    // The same tone twice takes it off and keeps the letter: "ass" gives "as".
    put(current, vs[current].withTone(0));
    return chars.join() + key;
  }
  if (current >= 0) put(current, vs[current].withTone(0));
  final hasEnd = vowelAt.last < chars.length - 1;
  int at;
  final marked = [
    for (var n = 0; n < vs.length; n++)
      if ('ăâêôơư'.contains(vs[n].base)) n,
  ];
  if (marked.isNotEmpty) {
    at = marked.last;
  } else if (hasEnd || vs.length == 1) {
    at = vs.length - 1;
  } else if (vs.length == 3) {
    at = 1;
  } else {
    final pair = vs[0].base + vs[1].base;
    at = const {'oa', 'oe', 'uy'}.contains(pair) ? 1 : 0;
  }
  // Re-read the vowel: taking the old tone off may have changed it.
  put(at, _vowel(chars[vowelAt[at]])!.withTone(tone));
  return chars.join();
}
