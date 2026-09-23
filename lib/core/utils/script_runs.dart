/// A stretch of text in one script: Arabic (drawn right-to-left) or
/// everything else - Latin letters, digits, codes like "(LBP)" - drawn
/// left-to-right.
class ScriptRun {
  const ScriptRun(this.text, {required this.arabic});
  final String text;
  final bool arabic;

  @override
  bool operator ==(Object other) =>
      other is ScriptRun && other.text == text && other.arabic == arabic;

  @override
  int get hashCode => Object.hash(text, arabic);

  @override
  String toString() => '${arabic ? 'AR' : 'LTR'}("$text")';
}

bool isArabicRune(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0x0750 && rune <= 0x077F) ||
    (rune >= 0x08A0 && rune <= 0x08FF) ||
    (rune >= 0xFB50 && rune <= 0xFDFF) ||
    (rune >= 0xFE70 && rune <= 0xFEFF);

bool containsArabic(String value) => value.runes.any(isArabicRune);

/// Splits [text] at spaces into runs of consecutive Arabic words and
/// consecutive non-Arabic words, in logical (typed) order. A word counts as
/// Arabic if it contains any Arabic letter, so "ل.ل" stays one Arabic run
/// while "270,000" and "(USD)" stay left-to-right.
List<ScriptRun> splitScriptRuns(String text) {
  final words = text.split(' ').where((w) => w.isNotEmpty);
  final runs = <ScriptRun>[];
  for (final word in words) {
    final arabic = containsArabic(word);
    if (runs.isNotEmpty && runs.last.arabic == arabic) {
      runs[runs.length - 1] = ScriptRun(
        '${runs.last.text} $word',
        arabic: arabic,
      );
    } else {
      runs.add(ScriptRun(word, arabic: arabic));
    }
  }
  return runs;
}
