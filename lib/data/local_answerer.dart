import 'dart:math' as math;

/// BookSage's own answerer: no AI, no network beyond the passage search.
/// Used when the AI is off or fails. It picks the best sentences from the retrieved
/// passages instead of generating text, so every word it shows is from the book.
///
/// Steps: 1) normalise the question into stemmed keywords, 2) detect the question type,
/// 3) match glossary key terms, 4) score every passage sentence (keyword rarity + rank of
/// its passage + cue words for the question type), 5) pick 2-3 non-overlapping sentences,
/// 6) keep them in book order and add the key-term definition.
class LocalAnswerer {
  static const _stop = {
    'a',
    'an',
    'the',
    'and',
    'or',
    'but',
    'of',
    'to',
    'in',
    'on',
    'at',
    'for',
    'by',
    'with',
    'from',
    'as',
    'is',
    'are',
    'was',
    'were',
    'be',
    'been',
    'being',
    'do',
    'does',
    'did',
    'what',
    'which',
    'who',
    'whom',
    'whose',
    'why',
    'how',
    'when',
    'where',
    'that',
    'this',
    'these',
    'those',
    'it',
    'its',
    'they',
    'them',
    'their',
    'he',
    'she',
    'his',
    'her',
    'i',
    'me',
    'my',
    'you',
    'your',
    'we',
    'our',
    'can',
    'could',
    'would',
    'should',
    'will',
    'about',
    'tell',
    'explain',
    'describe',
    'please',
    'mean',
    'means',
    'define',
    'definition',
    'again',
    'more',
    'some',
    'any',
    'into',
    'than',
    'then',
    'so',
    'if',
    'not',
    'no',
    'yes',
    'there',
    'here',
    'also',
    'just',
    'like',
    'book',
    'chapter',
    'simple',
    'simply',
    'words',
    'give',
    'example',
    'examples',
    'happen',
    'happened',
    'have',
    'has',
    'had',
  };

  /// Very light stemmer: enough to match "membranes" with "membrane", "taxed" with "tax".
  static String stem(String w) {
    w = w.toLowerCase();
    for (final s in ['ations', 'ation', 'ings', 'ing', 'ies', 'ied', 'es', 'ed', 'ly', 's']) {
      if (w.length >= s.length + 3 && w.endsWith(s)) {
        w = s == 'ies' || s == 'ied' ? '${w.substring(0, w.length - 3)}y' : w.substring(0, w.length - s.length);
        break;
      }
    }
    // Drop a final "e" so "membrane" and "membranes" (→ "membran") meet.
    return w.length > 4 && w.endsWith('e') ? w.substring(0, w.length - 1) : w;
  }

  static List<String> keywords(String text) => RegExp(r"[A-Za-z][A-Za-z'\-]+")
      .allMatches(text)
      .map((m) => m.group(0)!.toLowerCase().replaceAll("'s", ''))
      .where((w) => w.length > 2 && !_stop.contains(w))
      .map(stem)
      .toList();

  static QuestionType typeOf(String q) {
    final s = q.toLowerCase().trim();
    if (RegExp(r'^(why|what caused|what led|how come)').hasMatch(s) || s.contains('reason')) return QuestionType.why;
    if (RegExp(r'^(when|what year|what date)').hasMatch(s)) return QuestionType.when;
    if (RegExp(r'^(who|whom)').hasMatch(s)) return QuestionType.who;
    if (RegExp(r'^(how)').hasMatch(s)) return QuestionType.how;
    if (RegExp(r'^(what (is|are|was|were|does)|define|meaning of)').hasMatch(s)) return QuestionType.what;
    return QuestionType.other;
  }

  static const _cues = {
    QuestionType.what: [
      ' is a ',
      ' is the ',
      ' are ',
      ' refers to ',
      ' is called ',
      ' known as ',
      ' means ',
      ' defined ',
    ],
    QuestionType.why: [
      ' because ',
      ' due to ',
      ' led to ',
      ' result',
      ' caused ',
      ' in order to ',
      ' so that ',
      ' reason',
    ],
    QuestionType.how: [' by ', ' through ', ' process ', ' first ', ' then ', ' allows ', ' works '],
    QuestionType.when: [],
    QuestionType.who: [],
    QuestionType.other: [],
  };

  /// [passages]: ranked search results, best first (each: content + label fields).
  /// [glossary]: key terms for the whole book.
  /// [previousQuestion]: for vague follow-ups ("explain that again").
  static LocalAnswer answer({
    required String question,
    required List<Map<String, dynamic>> passages,
    required List<({String term, String definition, String topic})> glossary,
    String previousQuestion = '',
  }) {
    var qWords = keywords(question);
    final vague =
        qWords.length < 2 ||
        RegExp(r'\b(it|that|this|they|them|those|these|again|more)\b', caseSensitive: false).hasMatch(question);
    if (vague && previousQuestion.isNotEmpty) qWords = [...qWords, ...keywords(previousQuestion)];
    final qSet = qWords.toSet();
    final qPairs = {for (var i = 0; i + 1 < qWords.length; i++) '${qWords[i]} ${qWords[i + 1]}'};
    final type = typeOf(vague && previousQuestion.isNotEmpty && qWords.length < 3 ? previousQuestion : question);

    // Glossary match: the longest key term whose words all appear in the question.
    ({String term, String definition, String topic})? termHit;
    final qLower = ' ${(vague ? '$question $previousQuestion' : question).toLowerCase()} ';
    for (final g in glossary) {
      final t = g.term.toLowerCase();
      final words = keywords(t);
      final hit = qLower.contains(t) || (words.isNotEmpty && words.every(qSet.contains));
      if (hit && (termHit == null || g.term.length > termHit.term.length)) termHit = g;
    }

    if (passages.isEmpty && termHit == null) {
      return const LocalAnswer(text: null, usedPassages: []);
    }

    // Off-topic guard: if a quarter or more of the question's words appear in none of the
    // passages (e.g. "World Cup" in a civics book), the book doesn't cover it.
    final allText = keywords(passages.map((p) => p['content']).join(' ')).toSet();
    // For vague follow-ups the earlier question carries the topic, so check its words instead.
    final anchor = vague && previousQuestion.isNotEmpty ? keywords(previousQuestion).toSet() : qSet;
    final found = anchor.where(allText.contains).length;
    if (termHit == null && (anchor.isEmpty || found / anchor.length < 0.75)) {
      return const LocalAnswer(text: null, usedPassages: []);
    }

    // Split passages into sentences, remembering which passage each came from.
    final sentences = <_Sentence>[];
    for (final (pi, p) in passages.indexed) {
      final parts = (p['content'] as String)
          .replaceAll(RegExp(r'\[Figure:?[^\]]*\]?'), ' ')
          .split(RegExp(r'(?<=[.!?])\s+(?=[A-Z"“(])'))
          .map((s) => s.trim().replaceFirst(RegExp(r"^(?:[A-Z][A-Z'’,:\-]*\s+){2,}(?=[A-Z][a-z])"), ''))
          .where((s) => s.length > 30);
      for (final (si, s) in parts.indexed) {
        final kw = keywords(s);
        sentences.add(
          _Sentence(s, pi, si, kw.toSet(), {for (var i = 0; i + 1 < kw.length; i++) '${kw[i]} ${kw[i + 1]}'}),
        );
      }
    }

    // Rarer question words count more (inverse document frequency over the candidate sentences).
    final n = sentences.length.toDouble();
    final idf = {for (final w in qSet) w: math.log(1 + n / (1 + sentences.where((s) => s.words.contains(w)).length))};

    for (final s in sentences) {
      final matched = qSet.where(s.words.contains);
      var score = matched.fold<double>(0, (a, w) => a + idf[w]!);
      if (matched.isEmpty) {
        s.score = -1;
        continue;
      }
      score *= 1 + 0.35 * (matched.length / math.max(1, qSet.length)); // coverage of the question
      score += 1.2 / (1 + s.passage); // passage rank from the search
      score += 2.0 * qPairs.where(s.pairs.contains).length; // exact phrase, e.g. "first amendment protect"
      final lower = ' ${s.text.toLowerCase()} ';
      if (_cues[type]!.any((c) => lower.contains(c))) score += 1.5;
      if (type == QuestionType.when && RegExp(r'\b1[5-9]\d\d\b|\b20\d\d\b').hasMatch(s.text)) score += 2;
      if (type == QuestionType.who && RegExp(r'\b[A-Z][a-z]+ [A-Z][a-z]+').hasMatch(s.text)) score += 1;
      if (termHit != null && lower.contains(termHit.term.toLowerCase())) score += 1.5;
      if (s.text.length > 400) score *= 0.8; // prefer readable sentences
      s.score = score;
    }

    final ranked = sentences.where((s) => s.score > 0).toList()..sort((a, b) => b.score.compareTo(a.score));
    final picked = <_Sentence>[];
    for (final s in ranked) {
      if (picked.length == 3) break;
      final dup = picked.any((p) {
        final common = p.words.intersection(s.words).length;
        return common / math.max(1, math.min(p.words.length, s.words.length)) > 0.6;
      });
      if (!dup) picked.add(s);
    }
    // Read in book order: by passage, then by position in it.
    picked.sort((a, b) => a.passage != b.passage ? a.passage.compareTo(b.passage) : a.index.compareTo(b.index));

    final used = picked.map((s) => s.passage).toSet().toList()..sort();
    final buf = StringBuffer();
    if (termHit != null) {
      buf.writeln('**${termHit.term}**: ${termHit.definition}\n');
    }
    // Keep it short enough to read on a phone: drop the weakest sentence if it runs long.
    while (picked.length > 1 && picked.fold<int>(0, (a, s) => a + s.text.length) > 700) {
      picked.remove(picked.reduce((a, b) => a.text.length > b.text.length ? a : b));
    }
    if (picked.isNotEmpty) {
      buf.writeln(picked.map((s) => s.text).join(' '));
    }
    if (buf.isEmpty) return const LocalAnswer(text: null, usedPassages: []);
    return LocalAnswer(text: buf.toString().trim(), usedPassages: used.isEmpty ? [0] : used);
  }
}

enum QuestionType { what, why, how, when, who, other }

class _Sentence {
  _Sentence(this.text, this.passage, this.index, this.words, this.pairs);
  final String text;
  final Set<String> pairs; // consecutive keyword pairs, for phrase matches
  final int passage;
  final int index;
  final Set<String> words;
  double score = 0;
}

class LocalAnswer {
  const LocalAnswer({required this.text, required this.usedPassages});
  final String? text; // null → the book doesn't seem to cover it
  final List<int> usedPassages; // indexes into the passages list
}
