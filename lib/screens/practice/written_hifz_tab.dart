import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/hifz_models.dart';
import '../../models/quran_models.dart';
import '../../providers/app_state.dart';
import '../../services/arabic_matcher.dart';

enum _WrittenMode { handwritingBoard, wordByWordTyping, smartTyping, firstLetters }

class _DrawStroke {
  final List<Offset> points;
  final Color color;
  final double width;

  _DrawStroke(this.points, this.color, this.width);
}

/// Tab 3: «الحفظ الكتابي ولوح الحفظ»
/// Combines:
/// 1. Moroccan Tablet Handwriting / Tracing Board (لوح الحفظ اليدوي — تتبع شفاف أو لوح مفرّغ)
/// 2. Word-by-Word Written Tasmee (التسميع الكتابي كلمةً بكلمة — تكتب كل كلمة فتكشفها وتنتقل للتالية!)
/// 3. Full Ayah Smart Keyboard Typing Tasmee with instant word-by-word grading & hints
/// 4. First-Letter Visual Recall Challenge (تحدي أوائل الأحرف)
class WrittenHifzTab extends StatefulWidget {
  final int page;
  const WrittenHifzTab({super.key, required this.page});

  @override
  State<WrittenHifzTab> createState() => _WrittenHifzTabState();
}

class _WrittenHifzTabState extends State<WrittenHifzTab> {
  _WrittenMode _mode = _WrittenMode.wordByWordTyping;
  int _ayahIdx = 0;

  // Handwriting canvas state
  final List<_DrawStroke> _strokes = [];
  Color _inkColor = const Color(0xFF065F46);
  final double _strokeWidth = 3.2;
  bool _showTraceGuide = true; // true = تتبع شفاف، false = لوح مفرّغ من الذاكرة

  // Word-by-Word Typing state
  final TextEditingController _wordCtrl = TextEditingController();
  int _currentWordStep = 0;
  String? _wordFeedback;
  int _wordMistakes = 0;

  // Smart Typing state
  final TextEditingController _typingCtrl = TextEditingController();
  RecitationEvaluation? _typingEval;
  int _hintWordCount = 0;

  // First-Letter Recall state
  bool _firstLetterRevealed = false;

  @override
  void dispose() {
    _wordCtrl.dispose();
    _typingCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ayahs = state.quran.getPageAyahs(widget.page);
    if (ayahs.isEmpty) return const Center(child: Text('لا توجد آيات'));
    final safeIdx = _ayahIdx.clamp(0, ayahs.length - 1);
    final ayah = ayahs[safeIdx];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            ChoiceChip(
              selected: _mode == _WrittenMode.wordByWordTyping,
              label: const Text('كتابي كلمة بكلمة', style: TextStyle(fontSize: 12)),
              onSelected: (_) => setState(() => _mode = _WrittenMode.wordByWordTyping),
            ),
            ChoiceChip(
              selected: _mode == _WrittenMode.handwritingBoard,
              label: const Text('لوح الكتابة باليد', style: TextStyle(fontSize: 12)),
              onSelected: (_) => setState(() => _mode = _WrittenMode.handwritingBoard),
            ),
            ChoiceChip(
              selected: _mode == _WrittenMode.smartTyping,
              label: const Text('إملاء الآية كاملة', style: TextStyle(fontSize: 12)),
              onSelected: (_) => setState(() => _mode = _WrittenMode.smartTyping),
            ),
            ChoiceChip(
              selected: _mode == _WrittenMode.firstLetters,
              label: const Text('أوائل الأحرف', style: TextStyle(fontSize: 12)),
              onSelected: (_) => setState(() => _mode = _WrittenMode.firstLetters),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Ayah Navigation Bar
        Row(
          children: [
            IconButton.filledTonal(
              onPressed: safeIdx > 0
                  ? () => setState(() {
                        _ayahIdx = safeIdx - 1;
                        _resetPerAyah();
                      })
                  : null,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
            ),
            Expanded(
              child: Text(
                '${state.quran.getSurah(ayah.surahNumber).arabicName} • آية ${ArabicMatcher.toArabicDigits(ayah.numberInSurah)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton.filledTonal(
              onPressed: safeIdx < ayahs.length - 1
                  ? () => setState(() {
                        _ayahIdx = safeIdx + 1;
                        _resetPerAyah();
                      })
                  : null,
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_mode == _WrittenMode.wordByWordTyping)
          _buildWordByWordTyping(context, state, ayahs, ayah, safeIdx)
        else if (_mode == _WrittenMode.handwritingBoard)
          _buildHandwritingBoard(context, state, ayah)
        else if (_mode == _WrittenMode.smartTyping)
          _buildSmartTyping(context, state, ayah)
        else
          _buildFirstLettersChallenge(context, ayah),
      ],
    );
  }

  void _resetPerAyah() {
    _strokes.clear();
    _wordCtrl.clear();
    _currentWordStep = 0;
    _wordFeedback = null;
    _wordMistakes = 0;
    _typingCtrl.clear();
    _typingEval = null;
    _hintWordCount = 0;
    _firstLetterRevealed = false;
  }

  Widget _buildWordByWordTyping(
    BuildContext context,
    AppState state,
    List<Ayah> ayahs,
    Ayah ayah,
    int safeIdx,
  ) {
    final words = ayah.uthmaniWords;
    final normWords = ayah.normalizedWords;
    final completed = _currentWordStep >= words.length;

    void checkWord(String rawInput) {
      if (completed) return;
      final typed = rawInput.trim();
      if (typed.isEmpty) return;
      final expectedNorm = _currentWordStep < normWords.length
          ? normWords[_currentWordStep]
          : ArabicMatcher.normalize(words[_currentWordStep]);
      final sim = ArabicMatcher.wordSimilarity(expectedNorm, typed);
      if (sim >= 0.82) {
        setState(() {
          _currentWordStep++;
          _wordCtrl.clear();
          _wordFeedback = 'صحيح! ✓';
        });
      } else {
        setState(() {
          _wordMistakes++;
          _wordFeedback = 'حاول مجدداً أو اضغط تلميح الحرف الأول';
        });
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'التسميع الكتابي كلمةً بكلمة (${_currentWordStep.clamp(0, words.length)}/${words.length})',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                Text(
                  'أخطاء: $_wordMistakes',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _wordMistakes > 0 ? Colors.red : const Color(0xFF059669),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF065F46).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF065F46).withValues(alpha: 0.3)),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 8,
                children: [
                  for (int i = 0; i < words.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: i < _currentWordStep
                            ? const Color(0xFF059669).withValues(alpha: 0.16)
                            : (i == _currentWordStep
                                ? const Color(0xFFC89B3C).withValues(alpha: 0.28)
                                : Colors.grey.withValues(alpha: 0.18)),
                        borderRadius: BorderRadius.circular(8),
                        border: i == _currentWordStep
                            ? Border.all(color: const Color(0xFFC89B3C), width: 1.8)
                            : null,
                      ),
                      child: Text(
                        i < _currentWordStep ? words[i] : (i == _currentWordStep ? 'اكتب...' : '•••'),
                        style: TextStyle(
                          fontFamily: i < _currentWordStep ? 'AmiriQuran' : 'Cairo',
                          fontSize: i < _currentWordStep ? 22 : 13,
                          fontWeight: i < _currentWordStep ? FontWeight.normal : FontWeight.w700,
                          color: i < _currentWordStep ? const Color(0xFF047857) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (completed) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text('أحسنت! أتممت تسميع الآية كتابةً كلمة بكلمة ⭐',
                        style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () {
                        final next = (safeIdx + 1) % ayahs.length;
                        setState(() {
                          _ayahIdx = next;
                          _resetPerAyah();
                        });
                      },
                      child: const Text('الآية التالية ←'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              TextField(
                controller: _wordCtrl,
                textDirection: TextDirection.rtl,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'اكتب الكلمة رقم ${_currentWordStep + 1} (اضغط مسافة أو إدخال للتحقق)',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF065F46)),
                    onPressed: () => checkWord(_wordCtrl.text),
                  ),
                ),
                onChanged: (v) {
                  if (v.endsWith(' ')) {
                    checkWord(v);
                  }
                },
                onSubmitted: checkWord,
              ),
              if (_wordFeedback != null) ...[
                const SizedBox(height: 6),
                Text(
                  _wordFeedback!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _wordFeedback!.contains('صحيح') ? const Color(0xFF059669) : Colors.orange.shade800,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      final norm = ArabicMatcher.normalize(words[_currentWordStep]);
                      final first = norm.isNotEmpty ? norm[0] : words[_currentWordStep][0];
                      setState(() => _wordFeedback = 'تلميح: تبدأ بحرف «$first»');
                    },
                    icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                    label: const Text('تلميح حرف'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final missedWord = words[_currentWordStep];
                      await state.logWordMistake(
                        ayah: ayah,
                        wordIndex: _currentWordStep,
                        wordText: missedWord,
                        type: MistakeType.hifzForget,
                        note: 'تخطّي كلمة في التسميع الكتابي',
                      );
                      setState(() {
                        _wordMistakes++;
                        _currentWordStep++;
                        _wordCtrl.clear();
                        _wordFeedback = 'الكلمة كانت: «$missedWord» (سُجلت في بنك الأخطاء)';
                      });
                    },
                    icon: const Icon(Icons.visibility_rounded, size: 17),
                    label: const Text('كشف وتخطّي'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHandwritingBoard(BuildContext context, AppState state, Ayah ayah) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _showTraceGuide ? 'وضع التتبع الشفاف (اكتب فوق الآية)' : 'اللوح المفرّغ (اكتب من ذاكرتك)',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
                Switch(
                  value: _showTraceGuide,
                  onChanged: (v) => setState(() => _showTraceGuide = v),
                ),
              ],
            ),
            // Ink controls
            Row(
              children: [
                for (final col in const [
                  Color(0xFF065F46),
                  Color(0xFF1F2937),
                  Color(0xFFB45309),
                  Color(0xFF1D4ED8),
                ])
                  GestureDetector(
                    onTap: () => setState(() => _inkColor = col),
                    child: Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: col,
                        shape: BoxShape.circle,
                        border: _inkColor == col ? Border.all(color: Colors.amber, width: 3) : null,
                      ),
                    ),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: 'تراجع',
                  icon: const Icon(Icons.undo_rounded),
                  onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
                ),
                IconButton(
                  tooltip: 'مسح اللوح',
                  icon: const Icon(Icons.delete_sweep_rounded),
                  onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.clear()),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Interactive Drawing Surface
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 300,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF162420) : const Color(0xFFFAF4E4),
                  border: Border.all(color: const Color(0xFFC89B3C), width: 1.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Ruled notebook lines
                    CustomPaint(painter: _LinedPaperPainter(isDark: isDark)),
                    // Faint Tracing Guide Text when enabled
                    if (_showTraceGuide)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: Text(
                            ayah.textUthmani,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'AmiriQuran',
                              fontSize: 30,
                              height: 2.0,
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.2),
                            ),
                          ),
                        ),
                      ),
                    // Handwriting Gesture Layer
                    GestureDetector(
                      onPanStart: (d) {
                        setState(() {
                          _strokes.add(_DrawStroke([d.localPosition], _inkColor, _strokeWidth));
                        });
                      },
                      onPanUpdate: (d) {
                        setState(() {
                          _strokes.last.points.add(d.localPosition);
                        });
                      },
                      child: CustomPaint(
                        painter: _HandwritingCanvasPainter(_strokes),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _showTraceGuide = !_showTraceGuide),
                    icon: Icon(_showTraceGuide ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    label: Text(_showTraceGuide ? 'إخفاء النص للاختبار' : 'كشف النص للمطابقة'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => state.audio.playAyah(state.selectedReciter, ayah, repeats: 2),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('استمع'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmartTyping(BuildContext context, AppState state, Ayah ayah) {
    final words = ayah.uthmaniWords;
    final normWords = ayah.normalizedWords;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اكتب الآية من حفظك (بدون الحاجة للتشكيل) وسيصححها التطبيق كلمة بكلمة:',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 10),
            if (_hintWordCount > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFC89B3C).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'تلميح: ${words.take(_hintWordCount.clamp(1, words.length)).join(' ')} ...',
                  style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 20),
                ),
              ),
            TextField(
              controller: _typingCtrl,
              maxLines: 3,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: 'ابدأ بكتابة الآية هنا...',
                border: OutlineInputBorder(),
              ),
              onChanged: (val) {
                setState(() {
                  _typingEval = ArabicMatcher.evaluateSequence(
                    expectedDisplayWords: words,
                    expectedNormalizedWords: normWords,
                    spokenOrTypedRaw: val,
                    isFinal: false,
                  );
                });
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() => _hintWordCount = (_hintWordCount + 1).clamp(1, words.length)),
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                  label: const Text('تلميح +كلمة'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final finalEval = ArabicMatcher.evaluateSequence(
                        expectedDisplayWords: words,
                        expectedNormalizedWords: normWords,
                        spokenOrTypedRaw: _typingCtrl.text,
                        isFinal: true,
                      );
                      setState(() => _typingEval = finalEval);
                      for (final w in finalEval.words) {
                        if (w.status == WordMatchStatus.missed) {
                          await state.logWordMistake(
                            ayah: ayah,
                            wordIndex: w.wordIndex,
                            wordText: w.expectedDisplay,
                            type: MistakeType.hifzForget,
                            note: 'خطأ في التسميع الكتابي',
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('تصحيح نهائي'),
                  ),
                ),
              ],
            ),
            if (_typingEval != null) ...[
              const SizedBox(height: 14),
              Text(
                'نتيجة التصحيح: ${_typingEval!.accuracyPercent.round()}% (صحيح ${_typingEval!.correctCount} • قريب ${_typingEval!.closeCount} • ناقص/خطأ ${_typingEval!.missedCount})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _typingEval!.words.map((w) {
                  final (bg, fg) = switch (w.status) {
                    WordMatchStatus.correct => (const Color(0xFF059669).withValues(alpha: 0.16), const Color(0xFF047857)),
                    WordMatchStatus.close => (Colors.orange.withValues(alpha: 0.2), Colors.orange.shade800),
                    WordMatchStatus.missed => (Colors.red.withValues(alpha: 0.18), Colors.red.shade700),
                    WordMatchStatus.pending => (Colors.grey.withValues(alpha: 0.16), Colors.grey),
                  };
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      w.status == WordMatchStatus.pending ? '•••' : w.expectedDisplay,
                      style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 21, color: fg),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFirstLettersChallenge(BuildContext context, Ayah ayah) {
    final words = ayah.uthmaniWords;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تحدي أوائل الأحرف — استدعِ كل كلمة من حرفها الأول فقط:',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: words.map((w) {
                final clean = ArabicMatcher.normalize(w);
                final firstChar = clean.isNotEmpty ? clean[0] : w[0];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF065F46).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF065F46).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _firstLetterRevealed ? w : '$firstChar•••',
                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => setState(() => _firstLetterRevealed = !_firstLetterRevealed),
              icon: Icon(_firstLetterRevealed ? Icons.visibility_off_rounded : Icons.visibility_rounded),
              label: Text(_firstLetterRevealed ? 'إخفاء مجدداً' : 'كشف الآية كاملة للمراجعة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinedPaperPainter extends CustomPainter {
  final bool isDark;
  _LinedPaperPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = (isDark ? Colors.white12 : const Color(0xFFC89B3C).withValues(alpha: 0.25))
      ..strokeWidth = 1;
    for (double y = 44; y < size.height; y += 44) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _LinedPaperPainter oldDelegate) => false;
}

class _HandwritingCanvasPainter extends CustomPainter {
  final List<_DrawStroke> strokes;
  _HandwritingCanvasPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx, s.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HandwritingCanvasPainter oldDelegate) => true;
}
