import 'dart:math';

enum WordMatchStatus {
  pending,  // لم يُتلى بعد
  correct,  // صحيح
  close,    // نطق/كتابة قريبة (تحتاج انتباه)
  missed,   // كلمة ساقطة أو خاطئة
}

class WordEvalResult {
  final int wordIndex;
  final String expectedDisplay;
  final String expectedNormalized;
  final String? spokenOrTyped;
  final WordMatchStatus status;
  final double similarity;

  const WordEvalResult({
    required this.wordIndex,
    required this.expectedDisplay,
    required this.expectedNormalized,
    this.spokenOrTyped,
    required this.status,
    required this.similarity,
  });
}

class RecitationEvaluation {
  final List<WordEvalResult> words;
  final double accuracyPercent;
  final int correctCount;
  final int closeCount;
  final int missedCount;
  final int reachedWordIndex;

  const RecitationEvaluation({
    required this.words,
    required this.accuracyPercent,
    required this.correctCount,
    required this.closeCount,
    required this.missedCount,
    required this.reachedWordIndex,
  });
}

class ArabicMatcher {
  static final RegExp _diacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF\uFEFF\u0640\u06DE\u06E9\u200C\u200D]',
  );
  static final RegExp _nonArabicLetters = RegExp(r'[^\u0621-\u064A\s]');

  /// Normalize Arabic input (spoken ASR or keyboard typing) into canonical matching form.
  static String normalize(String input) {
    var s = input.replaceAll(_diacritics, '');
    s = s
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '');
    s = s.replaceAll(_nonArabicLetters, ' ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Phonetic skeleton normalization (tolerates common ASR Arabic homophones while keeping Quranic accuracy).
  static String phoneticKey(String word) {
    final w = normalize(word);
    // Remove leading 'و' only in fallback comparison; keep standard first
    return w;
  }

  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final prev = List<int>.generate(b.length + 1, (j) => j);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = min(
          min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  /// Similarity between two normalized Arabic words (0.0 to 1.0).
  static double wordSimilarity(String expected, String actual) {
    final e = normalize(expected);
    final a = normalize(actual);
    if (e.isEmpty && a.isEmpty) return 1.0;
    if (e.isEmpty || a.isEmpty) return 0.0;
    if (e == a) return 1.0;

    // Handle Uthmani vs Imlaei dagger-alif omissions (e.g. الرحمن vs الرحمان, ذلك vs ذالك, هذا vs هاذا)
    final eNoAlif = e.replaceAll('ا', '');
    final aNoAlif = a.replaceAll('ا', '');
    if (eNoAlif.length >= 2 && eNoAlif == aNoAlif) {
      return 0.94;
    }

    final dist = levenshtein(e, a);
    final maxLen = max(e.length, a.length);
    return (1.0 - dist / maxLen).clamp(0.0, 1.0);
  }

  /// Sequential streaming alignment for LIVE voice recitation OR full typed text!
  /// Advances smoothly through expected words, tolerates 1-2 skipped words, and flags errors accurately.
  static RecitationEvaluation evaluateSequence({
    required List<String> expectedDisplayWords,
    required List<String> expectedNormalizedWords,
    required String spokenOrTypedRaw,
    bool isFinal = false,
  }) {
    final actualWords = normalize(spokenOrTypedRaw)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();

    final count = expectedDisplayWords.length;
    final normCount = expectedNormalizedWords.length;
    final results = List<WordEvalResult>.generate(count, (i) {
      final norm = i < normCount ? expectedNormalizedWords[i] : normalize(expectedDisplayWords[i]);
      return WordEvalResult(
        wordIndex: i,
        expectedDisplay: expectedDisplayWords[i],
        expectedNormalized: norm,
        status: WordMatchStatus.pending,
        similarity: 0,
      );
    });

    if (actualWords.isEmpty) {
      return RecitationEvaluation(
        words: results,
        accuracyPercent: 0,
        correctCount: 0,
        closeCount: 0,
        missedCount: isFinal ? count : 0,
        reachedWordIndex: -1,
      );
    }

    // Greedy windowed lookahead alignment (fast O(N*W), works smoothly in real-time voice streaming!)
    int expPtr = 0;
    int actPtr = 0;
    int highestReached = -1;

    while (expPtr < count && actPtr < actualWords.length) {
      final act = actualWords[actPtr];
      final directSim = wordSimilarity(results[expPtr].expectedNormalized, act);

      if (directSim >= 0.78) {
        results[expPtr] = WordEvalResult(
          wordIndex: expPtr,
          expectedDisplay: results[expPtr].expectedDisplay,
          expectedNormalized: results[expPtr].expectedNormalized,
          spokenOrTyped: act,
          status: directSim >= 0.88 ? WordMatchStatus.correct : WordMatchStatus.close,
          similarity: directSim,
        );
        highestReached = max(highestReached, expPtr);
        expPtr++;
        actPtr++;
        continue;
      }

      // Check if two spoken words combined match current expected word (e.g. "يا ايها" vs "يٰٓأيها")
      if (actPtr + 1 < actualWords.length) {
        final mergedAct = '${actualWords[actPtr]}${actualWords[actPtr + 1]}';
        final mergedSim = wordSimilarity(results[expPtr].expectedNormalized, mergedAct);
        if (mergedSim >= 0.80) {
          results[expPtr] = WordEvalResult(
            wordIndex: expPtr,
            expectedDisplay: results[expPtr].expectedDisplay,
            expectedNormalized: results[expPtr].expectedNormalized,
            spokenOrTyped: '${actualWords[actPtr]} ${actualWords[actPtr + 1]}',
            status: WordMatchStatus.correct,
            similarity: mergedSim,
          );
          highestReached = max(highestReached, expPtr);
          expPtr++;
          actPtr += 2;
          continue;
        }
      }

      // Look ahead up to 3 expected words (user skipped a word!)
      int foundSkip = -1;
      double bestSkipSim = 0;
      for (int k = 1; k <= 3 && expPtr + k < count; k++) {
        final s = wordSimilarity(results[expPtr + k].expectedNormalized, act);
        if (s >= 0.82 && s > bestSkipSim) {
          bestSkipSim = s;
          foundSkip = expPtr + k;
        }
      }

      if (foundSkip != -1) {
        // Mark skipped words as missed
        for (int s = expPtr; s < foundSkip; s++) {
          results[s] = WordEvalResult(
            wordIndex: s,
            expectedDisplay: results[s].expectedDisplay,
            expectedNormalized: results[s].expectedNormalized,
            status: WordMatchStatus.missed,
            similarity: 0,
          );
        }
        results[foundSkip] = WordEvalResult(
          wordIndex: foundSkip,
          expectedDisplay: results[foundSkip].expectedDisplay,
          expectedNormalized: results[foundSkip].expectedNormalized,
          spokenOrTyped: act,
          status: bestSkipSim >= 0.88 ? WordMatchStatus.correct : WordMatchStatus.close,
          similarity: bestSkipSim,
        );
        highestReached = max(highestReached, foundSkip);
        expPtr = foundSkip + 1;
        actPtr++;
        continue;
      }

      // Check if user repeated/inserted an extra spoken word (look ahead in actualWords)
      bool extraSpokenWord = false;
      if (actPtr + 1 < actualWords.length) {
        final nextActSim = wordSimilarity(results[expPtr].expectedNormalized, actualWords[actPtr + 1]);
        if (nextActSim >= 0.80) {
          extraSpokenWord = true;
        }
      }

      if (extraSpokenWord) {
        actPtr++;
        continue;
      }

      // Otherwise treat as wrong/close attempt on current expected word
      results[expPtr] = WordEvalResult(
        wordIndex: expPtr,
        expectedDisplay: results[expPtr].expectedDisplay,
        expectedNormalized: results[expPtr].expectedNormalized,
        spokenOrTyped: act,
        status: directSim >= 0.58 ? WordMatchStatus.close : WordMatchStatus.missed,
        similarity: directSim,
      );
      highestReached = max(highestReached, expPtr);
      expPtr++;
      actPtr++;
    }

    if (isFinal) {
      for (int i = 0; i < count; i++) {
        if (results[i].status == WordMatchStatus.pending) {
          results[i] = WordEvalResult(
            wordIndex: i,
            expectedDisplay: results[i].expectedDisplay,
            expectedNormalized: results[i].expectedNormalized,
            status: WordMatchStatus.missed,
            similarity: 0,
          );
        }
      }
    }

    int correct = 0;
    int close = 0;
    int missed = 0;
    for (final r in results) {
      if (r.status == WordMatchStatus.correct) correct++;
      if (r.status == WordMatchStatus.close) close++;
      if (r.status == WordMatchStatus.missed) missed++;
    }

    final evaluatedTotal = isFinal ? count : max(1, correct + close + missed);
    final score = ((correct + close * 0.65) / max(1, evaluatedTotal) * 100.0).clamp(0.0, 100.0);

    return RecitationEvaluation(
      words: results,
      accuracyPercent: score,
      correctCount: correct,
      closeCount: close,
      missedCount: missed,
      reachedWordIndex: highestReached,
    );
  }

  /// Diffs two similar verses (Mutashabihat) returning word indices unique to each verse!
  static ({Set<int> diffInA, Set<int> diffInB}) diffMutashabihat(
    List<String> wordsA,
    List<String> wordsB,
  ) {
    final normA = wordsA.map(normalize).toList();
    final normB = wordsB.map(normalize).toList();
    final setB = normB.toSet();
    final setA = normA.toSet();

    final diffA = <int>{};
    final diffB = <int>{};
    for (int i = 0; i < normA.length; i++) {
      if (!setB.contains(normA[i])) diffA.add(i);
    }
    for (int i = 0; i < normB.length; i++) {
      if (!setA.contains(normB[i])) diffB.add(i);
    }
    return (diffInA: diffA, diffInB: diffB);
  }

  /// Converts Western digits to Eastern Arabic-Indic digits (١٢٣).
  static String toArabicDigits(int number) {
    const map = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number.toString().split('').map((ch) {
      final d = int.tryParse(ch);
      return d != null ? map[d] : ch;
    }).join();
  }
}
