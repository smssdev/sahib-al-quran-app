import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/quran_models.dart';
import '../../providers/app_state.dart';
import '../../services/arabic_matcher.dart';

enum _ExamScope { currentPage, currentSurah, allMemorized, wholeQuran }
enum _ExamLevel { foundation, intermediate, burhanMaster }

class _ExamQuestion {
  final String categoryBadge;
  final String promptTitle;
  final String verseDisplay;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final int sourcePage;

  const _ExamQuestion({
    required this.categoryBadge,
    required this.promptTitle,
    required this.verseDisplay,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.sourcePage,
  });
}

/// Tab 5: «اختبارات مسبار + برهان الإتقان (عادل الجندي)»
/// Progressive 3-level comprehensive Quran mastery exams across:
/// - Current page, current Surah, ALL memorized pages, or the ENTIRE 604-page Quran!
/// - Mixes: Continue Next Ayah, Mutashabihat Surah/Wording Trap, Spatial Page Memory (أعلى/وسط/أسفل),
///   and Page-Bridge Continuation!
class MisbarBurhanExamTab extends StatefulWidget {
  final int page;
  const MisbarBurhanExamTab({super.key, required this.page});

  @override
  State<MisbarBurhanExamTab> createState() => _MisbarBurhanExamTabState();
}

class _MisbarBurhanExamTabState extends State<MisbarBurhanExamTab> {
  _ExamScope _scope = _ExamScope.currentSurah;
  _ExamLevel _level = _ExamLevel.intermediate;

  List<_ExamQuestion> _questions = [];
  int _qIdx = 0;
  int? _selectedOption;
  int _correctTotal = 0;
  bool _examFinished = false;

  void _generateExam(AppState state) {
    final rng = Random(DateTime.now().millisecondsSinceEpoch);
    final pageAyahs = state.quran.getPageAyahs(widget.page);
    final surahNum = pageAyahs.isNotEmpty ? pageAyahs.first.surahNumber : 1;

    List<Ayah> pool;
    switch (_scope) {
      case _ExamScope.currentPage:
        pool = List<Ayah>.from(pageAyahs);
        break;
      case _ExamScope.currentSurah:
        pool = List<Ayah>.from(state.quran.getSurahAyahs(surahNum));
        break;
      case _ExamScope.allMemorized:
        final memPages = state.pageProgress.values
            .where((p) => p.isMemorized)
            .map((p) => p.page)
            .toSet();
        pool = memPages.isEmpty
            ? List<Ayah>.from(state.quran.getSurahAyahs(surahNum))
            : state.quran.allAyahs.where((a) => memPages.contains(a.page)).toList();
        break;
      case _ExamScope.wholeQuran:
        pool = List<Ayah>.from(state.quran.allAyahs);
        break;
    }

    if (pool.length < 4) {
      pool = List<Ayah>.from(state.quran.allAyahs.take(40));
    }

    pool.shuffle(rng);
    final targetCount = _level == _ExamLevel.foundation
        ? 5
        : _level == _ExamLevel.intermediate
            ? 7
            : 10;

    final generated = <_ExamQuestion>[];
    final mutCandidates = pool.where((a) => state.quran.getMutashabihat(a.globalId).isNotEmpty).toList();

    for (int i = 0; i < targetCount; i++) {
      final pickType = i % 4;

      if (pickType == 0) {
        // 1. Continue the Next Ayah (أكمل الآية التالية — مسبار)
        final base = pool[i % pool.length];
        final next = state.quran.getNextAyah(base);
        if (next != null) {
          final distractors = pool
              .where((a) => a.globalId != next.globalId && a.globalId != base.globalId)
              .take(3)
              .toList();
          if (distractors.length == 3) {
            final opts = [next, ...distractors]..shuffle(rng);
            final correctIdx = opts.indexWhere((a) => a.globalId == next.globalId);
            final surah = state.quran.getSurah(base.surahNumber);
            generated.add(_ExamQuestion(
              categoryBadge: 'سرد ومسبار',
              promptTitle: 'ما الآية التي تلي هذه الآية مباشرة؟',
              verseDisplay: base.textUthmani,
              options: opts.map((a) => '«${a.uthmaniWords.take(9).join(' ')}${a.uthmaniWords.length > 9 ? '...' : ''}»').toList(),
              correctIndex: correctIdx,
              explanation: '${surah.arabicName} — آية ${next.numberInSurah} (ص ${next.page})',
              sourcePage: next.page,
            ));
            continue;
          }
        }
      } else if (pickType == 1 && mutCandidates.isNotEmpty) {
        // 2. Mutashabihat Surah & Wording Trap (صيّاد المتشابهات — برهان الإتقان)
        final base = mutCandidates[i % mutCandidates.length];
        final baseSurah = state.quran.getSurah(base.surahNumber);
        final muts = state.quran.getMutashabihat(base.globalId);
        final otherSurahs = <String>{baseSurah.arabicName};
        for (final m in muts) {
          final oa = state.quran.ayahByGlobalId[m.targetGlobalId];
          if (oa != null) otherSurahs.add(state.quran.getSurah(oa.surahNumber).arabicName);
        }
        while (otherSurahs.length < 4) {
          otherSurahs.add(state.quran.surahs[rng.nextInt(114)].arabicName);
        }
        final opts = otherSurahs.take(4).toList()..shuffle(rng);
        final correctIdx = opts.indexOf(baseSurah.arabicName);
        generated.add(_ExamQuestion(
          categoryBadge: 'متشابهات برهان الإتقان',
          promptTitle: 'في أي سورة ورد هذا اللفظ الدقيق بالضبط؟',
          verseDisplay: base.textUthmani,
          options: opts,
          correctIndex: correctIdx,
          explanation: 'وردت في ${baseSurah.arabicName} آية ${base.numberInSurah} — ص ${base.page}',
          sourcePage: base.page,
        ));
        continue;
      } else if (pickType == 2) {
        // 3. Visual Spatial Memory Test (اختبار الذاكرة البصرية المكانية لصفحة المصحف!)
        final base = pool[(i * 3) % pool.length];
        final pAyahs = state.quran.getPageAyahs(base.page);
        final idx = pAyahs.indexWhere((a) => a.globalId == base.globalId);
        final ratio = pAyahs.isEmpty ? 0.5 : (idx + 0.5) / pAyahs.length;
        final correctLabel = ratio <= 0.34
            ? 'أعلى الصفحة (الثلث الأول)'
            : ratio <= 0.67
                ? 'وسط الصفحة (الثلث الأوسط)'
                : 'أسفل الصفحة (الثلث الأخير)';
        const opts = [
          'أعلى الصفحة (الثلث الأول)',
          'وسط الصفحة (الثلث الأوسط)',
          'أسفل الصفحة (الثلث الأخير)',
        ];
        final surah = state.quran.getSurah(base.surahNumber);
        generated.add(_ExamQuestion(
          categoryBadge: 'الذاكرة البصرية المكانية',
          promptTitle: 'أين تقع هذه الآية بصرياً في صفحة ${ArabicMatcher.toArabicDigits(base.page)}؟',
          verseDisplay: base.textUthmani,
          options: opts,
          correctIndex: opts.indexOf(correctLabel),
          explanation: 'تقع في $correctLabel من ص ${base.page} (${base.page.isOdd ? "صفحة يمنى" : "صفحة يسرى"}) — ${surah.arabicName}',
          sourcePage: base.page,
        ));
        continue;
      }

      // Fallback / Type 3: Identify Verse Ending (ضبط الخواتيم — أمل ثابت & عادل الجندي)
      final longAyahs = pool.where((a) => a.uthmaniWords.length >= 6).toList();
      final base = longAyahs.isNotEmpty ? longAyahs[i % longAyahs.length] : pool[i % pool.length];
      final words = base.uthmaniWords;
      final splitAt = max(2, words.length - 3);
      final stem = '${words.take(splitAt).join(' ')} ...';
      final correctEnding = words.skip(splitAt).join(' ');

      final fakeEndings = pool
          .where((a) => a.globalId != base.globalId && a.uthmaniWords.length >= 4)
          .take(3)
          .map((a) => a.uthmaniWords.skip(max(1, a.uthmaniWords.length - 3)).join(' '))
          .toList();
      while (fakeEndings.length < 3) {
        fakeEndings.add('عَلِيمٌ حَكِيمٌ');
      }
      final opts = [correctEnding, ...fakeEndings.take(3)]..shuffle(rng);
      final surah = state.quran.getSurah(base.surahNumber);
      generated.add(_ExamQuestion(
        categoryBadge: 'ضبط الفواصل والخواتيم',
        promptTitle: 'اختر الخاتمة الصحيحة لهذه الآية:',
        verseDisplay: stem,
        options: opts,
        correctIndex: opts.indexOf(correctEnding),
        explanation: '${surah.arabicName} آية ${base.numberInSurah} — ص ${base.page}',
        sourcePage: base.page,
      ));
    }

    setState(() {
      _questions = generated;
      _qIdx = 0;
      _selectedOption = null;
      _correctTotal = 0;
      _examFinished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (_questions.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.workspace_premium_rounded, size: 46, color: Color(0xFFC89B3C)),
                  const SizedBox(height: 8),
                  const Text(
                    'اختبارات «برهان الإتقان» و«مسبار» الشاملة',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'اختبر قوة حفظك بالربط والمتشابهات وضبط الخواتيم والذاكرة البصرية المكانية على كامل المصحف أو محفوظك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 16),
                  const Text('نطاق الاختبار:', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('صفحة ${widget.page}'),
                        selected: _scope == _ExamScope.currentPage,
                        onSelected: (_) => setState(() => _scope = _ExamScope.currentPage),
                      ),
                      ChoiceChip(
                        label: const Text('السورة الحالية'),
                        selected: _scope == _ExamScope.currentSurah,
                        onSelected: (_) => setState(() => _scope = _ExamScope.currentSurah),
                      ),
                      ChoiceChip(
                        label: Text('جميع محفوظي (${state.memorizedPagesCount} ص)'),
                        selected: _scope == _ExamScope.allMemorized,
                        onSelected: (_) => setState(() => _scope = _ExamScope.allMemorized),
                      ),
                      ChoiceChip(
                        label: const Text('كامل القرآن الكريم (٦٠٤ ص)'),
                        selected: _scope == _ExamScope.wholeQuran,
                        onSelected: (_) => setState(() => _scope = _ExamScope.wholeQuran),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('مستوى الاختبار (منهج برهان الإتقان):', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  SegmentedButton<_ExamLevel>(
                    segments: const [
                      ButtonSegment(value: _ExamLevel.foundation, label: Text('تمهيدي (٥)')),
                      ButtonSegment(value: _ExamLevel.intermediate, label: Text('متوسط (٧)')),
                      ButtonSegment(value: _ExamLevel.burhanMaster, label: Text('برهان الإتقان (١٠)')),
                    ],
                    selected: {_level},
                    onSelectionChanged: (s) => setState(() => _level = s.first),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => _generateExam(state),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('ابدأ الاختبار الآن'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_examFinished) {
      final pct = (_correctTotal / max(1, _questions.length) * 100).round();
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    pct >= 85 ? Icons.emoji_events_rounded : Icons.school_rounded,
                    size: 56,
                    color: pct >= 85 ? const Color(0xFFC89B3C) : const Color(0xFF0284C7),
                  ),
                  const SizedBox(height: 10),
                  Text('نتيجة برهان الإتقان: $pct%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('أجبت صحيحاً على $_correctTotal من ${_questions.length} أسئلة'),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _questions = []),
                        child: const Text('تغيير النطاق'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: () => _generateExam(state),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('اختبار جديد'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final q = _questions[_qIdx];
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        LinearProgressIndicator(
          value: (_qIdx + 1) / _questions.length,
          borderRadius: BorderRadius.circular(8),
          minHeight: 7,
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Chip(label: Text(q.categoryBadge, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                    const Spacer(),
                    Text('سؤال ${_qIdx + 1} / ${_questions.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(q.promptTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC89B3C).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFC89B3C).withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    q.verseDisplay,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 23, height: 1.85),
                  ),
                ),
                const SizedBox(height: 14),
                ...List.generate(q.options.length, (i) {
                  final answered = _selectedOption != null;
                  final isCorrect = i == q.correctIndex;
                  final isChosen = _selectedOption == i;
                  Color? bg;
                  if (answered) {
                    if (isCorrect) bg = const Color(0xFF059669).withValues(alpha: 0.18);
                    if (isChosen && !isCorrect) bg = Colors.red.withValues(alpha: 0.18);
                  }
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: answered && isCorrect
                            ? const Color(0xFF059669)
                            : Colors.grey.withValues(alpha: 0.35),
                      ),
                    ),
                    child: ListTile(
                      title: Text(
                        q.options[i],
                        style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 19),
                      ),
                      onTap: answered
                          ? null
                          : () {
                              setState(() {
                                _selectedOption = i;
                                if (isCorrect) {
                                  _correctTotal++;
                                  HapticFeedback.lightImpact();
                                } else {
                                  HapticFeedback.heavyImpact();
                                }
                              });
                            },
                    ),
                  );
                }),
                if (_selectedOption != null) ...[
                  const SizedBox(height: 6),
                  Text(q.explanation, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF065F46))),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () async {
                      if (_qIdx + 1 >= _questions.length) {
                        final pct = _correctTotal / max(1, _questions.length) * 100.0;
                        final rating = pct >= 90 ? 4 : pct >= 75 ? 3 : pct >= 55 ? 2 : 1;
                        await state.recordPageEvaluation(
                          page: widget.page,
                          rating: rating,
                          accuracyPercent: pct,
                        );
                        setState(() => _examFinished = true);
                      } else {
                        setState(() {
                          _qIdx++;
                          _selectedOption = null;
                        });
                      }
                    },
                    child: Text(_qIdx + 1 >= _questions.length ? 'عرض النتيجة وحفظ التقييم' : 'السؤال التالي ←'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
