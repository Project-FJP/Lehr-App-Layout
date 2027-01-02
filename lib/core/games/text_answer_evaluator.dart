import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:lernapp/core/games/game_models.dart';

/// Which rule of SPEC_V4.md Teil 2.5 decided the rating.
enum AnswerMatch { exact, minimalPair, diacritics, typo, wrong }

/// Result of [TextAnswerEvaluator.evaluate].
class TextAnswerEvaluation {
  const TextAnswerEvaluation({
    required this.match,
    required this.rating,
    this.feedbackMd,
  });

  final AnswerMatch match;

  /// `1..4`, see [FsrsRating].
  final int rating;

  /// Explanation for the learner, `null` only for an exact match.
  final String? feedbackMd;

  bool get isMissed => rating == FsrsRating.again;
}

/// Language-aware check of typed answers according to SPEC_V4.md Teil 2.5.
class TextAnswerEvaluator {
  const TextAnswerEvaluator();

  static const int easyMaxResponseTimeMs = 4000;
  static const int easyConfidence = 3;
  static const int typoMinWordLength = 5;

  /// Rates [userAnswer] against [expectedAnswer].
  ///
  /// [wrongAnswers] holds the strict minimal pairs of the chunk followed by the
  /// distractors of the task. The first match provides the explanation.
  TextAnswerEvaluation evaluate({
    required String userAnswer,
    required String expectedAnswer,
    Iterable<StrictMinimalPair> wrongAnswers = const <StrictMinimalPair>[],
    int? confidence,
    int? responseTimeMs,
    int hintsUsed = 0,
  }) {
    final String answer = normalize(userAnswer);
    final String expected = normalize(expectedAnswer);

    if (answer == expected) {
      final bool easy = confidence == easyConfidence &&
          responseTimeMs != null &&
          responseTimeMs <= easyMaxResponseTimeMs &&
          hintsUsed == 0;
      return TextAnswerEvaluation(
        match: AnswerMatch.exact,
        rating: easy ? FsrsRating.easy : FsrsRating.good,
      );
    }

    // An entry typed literally wins over one that only matches without accents.
    for (final bool Function(String, String, String) hits
        in <bool Function(String, String, String)>[
      (String a, String wrong, _) => a == wrong,
      _matchesWithoutAccents,
    ]) {
      for (final StrictMinimalPair entry in wrongAnswers) {
        if (hits(answer, normalize(entry.distractor), expected)) {
          return TextAnswerEvaluation(
            match: AnswerMatch.minimalPair,
            rating: FsrsRating.again,
            feedbackMd: entry.whyWrongMd,
          );
        }
      }
    }

    final String solution = expectedAnswer.trim();
    if (_stripDiacritics(answer) == _stripDiacritics(expected)) {
      return TextAnswerEvaluation(
        match: AnswerMatch.diacritics,
        rating: FsrsRating.hard,
        feedbackMd: 'Fast richtig. Achte auf Akzente und Sonderzeichen: '
            '**$solution**',
      );
    }
    if (_isSingleTypo(answer, expected)) {
      return TextAnswerEvaluation(
        match: AnswerMatch.typo,
        rating: FsrsRating.hard,
        feedbackMd: 'Fast richtig, nur ein Tippfehler. Richtig geschrieben: '
            '**$solution**',
      );
    }
    return TextAnswerEvaluation(
      match: AnswerMatch.wrong,
      rating: FsrsRating.again,
      feedbackMd: answer.isEmpty
          ? 'Keine Antwort eingegeben. Gesucht war: **$solution**'
          : 'Das ist nicht die gesuchte Antwort. Gesucht war: **$solution**',
    );
  }

  /// Collapses whitespace, folds case and composes combining accents, so that
  /// `e` + U+0301 equals `é`.
  ///
  /// Covers the accented Latin letters in [_composed], not all of Unicode NFC.
  static String normalize(String text) {
    final String folded =
        text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    final StringBuffer out = StringBuffer();
    String? pending;
    for (final int rune in folded.runes) {
      final String char = String.fromCharCode(rune);
      final String? composed = pending == null ? null : _composed[pending + char];
      if (composed != null) {
        pending = composed;
      } else {
        if (pending != null) out.write(pending);
        pending = char;
      }
    }
    if (pending != null) out.write(pending);
    return out.toString();
  }

  /// Whether [answer] is the wrong answer [wrong] with other accents.
  ///
  /// A word that the learner got right must not count against them: for
  /// `el año` with the minimal pair `el ano`, `él año` is only an accent slip.
  static bool _matchesWithoutAccents(
    String answer,
    String wrong,
    String expected,
  ) {
    if (_stripDiacritics(answer) != _stripDiacritics(wrong)) return false;
    final List<String> answerWords = answer.split(' ');
    final List<String> wrongWords = wrong.split(' ');
    final List<String> expectedWords = expected.split(' ');
    if (answerWords.length != expectedWords.length) return true;
    for (int i = 0; i < expectedWords.length; i++) {
      if (wrongWords[i] != expectedWords[i] &&
          answerWords[i] == expectedWords[i]) {
        return false;
      }
    }
    return true;
  }

  /// Compares word by word: exactly one word may differ, by one edit, and the
  /// expected word needs at least [typoMinWordLength] letters.
  static bool _isSingleTypo(String answer, String expected) {
    final List<String> answerWords = answer.split(' ');
    final List<String> expectedWords = expected.split(' ');
    if (answerWords.length != expectedWords.length) return false;
    final List<int> different = <int>[
      for (int i = 0; i < expectedWords.length; i++)
        if (answerWords[i] != expectedWords[i]) i,
    ];
    if (different.length != 1) return false;
    final String target = expectedWords[different.single];
    return target.length >= typoMinWordLength &&
        _isOneEditApart(answerWords[different.single], target);
  }

  /// Levenshtein distance of exactly 1 for two different words.
  static bool _isOneEditApart(String a, String b) {
    final String short = a.length <= b.length ? a : b;
    final String long = a.length <= b.length ? b : a;
    int i = 0;
    while (i < short.length && short[i] == long[i]) {
      i++;
    }
    final int skip = short.length == long.length ? 1 : 0;
    return short.substring(i + skip) == long.substring(i + 1);
  }

  static String _stripDiacritics(String normalized) {
    final StringBuffer out = StringBuffer();
    for (final int rune in normalized.runes) {
      if (rune >= 0x0300 && rune <= 0x036F) continue;
      final String char = String.fromCharCode(rune);
      out.write(_base[char] ?? char);
    }
    return out.toString();
  }

  /// Combining mark to pairs of composed letter and base letter.
  static const Map<String, String> _accents = <String, String>{
    '\u0300': 'àaèeìiòoùuǹn',
    '\u0301': 'áaéeíióoúuýyćcńnśsźzĺlŕr',
    '\u0302': 'âaêeîiôoûuĉcĝgĥhĵjŝsŵwŷy',
    '\u0303': 'ãañnõoĩiũu',
    '\u0304': 'āaēeīiōoūu',
    '\u0306': 'ăaĕeğgĭiŏoŭu',
    '\u0307': 'ċcėeġgżz',
    '\u0308': 'äaëeïiöoüuÿy',
    '\u030A': 'åaůu',
    '\u030B': 'őoűu',
    '\u030C': 'čcďděeňnřršsťtžz',
    '\u0327': 'çcģgķkļlņnşsţt',
    '\u0328': 'ąaęeįiųu',
  };

  static final Map<String, String> _composed = <String, String>{
    for (final MapEntry<String, String> entry in _accents.entries)
      for (int i = 0; i < entry.value.length; i += 2)
        entry.value[i + 1] + entry.key: entry.value[i],
  };

  static final Map<String, String> _base = <String, String>{
    for (final String letters in _accents.values)
      for (int i = 0; i < letters.length; i += 2) letters[i]: letters[i + 1],
  };
}
