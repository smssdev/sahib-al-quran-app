import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/quran_models.dart';
import '../../providers/app_state.dart';

enum _TactileDrillType { wordOrder, clozeBlanks, ayahChain }

/// Tab 2: «الحفظ باللمس التفاعلي»
/// 3 rich touch-kinesthetic drills inspired by Quran Companion, Tarteel, & Makeen:
/// 1. Word-Order Tactile Builder (تركيب كلمات الآية باللمس)
/// 2. Cloze Fill-in-the-Blanks (ملء الفراغات الذكي بـ 3 مستويات صعوبة)
/// 3. Ayah & Page-Bridge Chaining Match (ربط نهاية كل آية ببداية التالية)
class TactileGamesTab extends StatefulWidget {
  final int page;
  const TactileGamesTab({super.key, required this.page});

  @override
  State<TactileGamesTab> createState() => _TactileGamesTabState();
}

class _TactileGamesTabState extends State<TactileGamesTab> {
  _TactileDrillType _drill = _TactileDrillType.wordOrder;
  int _ayahIdx = 0;

  // Word-Order state
  List<int> _shuffledIndices = [];
  List<int> _pickedOrder = [];
  int _wrongTaps = 0;

  // Cloze state
  double _clozeDifficulty = 0.5; // 0.25 / 0.5 / 0.75
  Set<int> _blankPositions = {};
  Map<int, String> _filledBlanks = {};
  int? _activeBlankPos;

  // Ayah Chain state
  int _chainIdx = 0;
  int? _chainSelectedOption;
  bool _chainAnsweredCorrectly = false;

  void _initWordOrder(Ayah ayah) {
    final n = ayah.uthmaniWords.length;
    final list = List<int>.generate(n, (i) => i);
    list.shuffle(Random(ayah.globalId + DateTime.now().millisecond));
    _shuffledIndices = list;
    _pickedOrder = [];
    _wrongTaps = 0;
  }

  void _initCloze(Ayah ayah) {
    final n = ayah.uthmaniWords.length;
    final rng = Random(ayah.globalId + (_clozeDifficulty * 100).round());
    final indices = List<int>.generate(n, (i) => i)..shuffle(rng);
    final hideCount = max(1, (n * _clozeDifficulty).round().clamp(1, max(1, n - 1)).toInt());
    _blankPositions = indices.take(hideCount).toSet();
    _filledBlanks = {};
    final sorted = _blankPositions.toList()..sort();
    _activeBlankPos = sorted.isNotEmpty ? sorted.first : null;
  }

  @override
  void didUpdateWidget(covariant TactileGamesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _ayahIdx = 0;
      _shuffledIndices = [];
      _blankPositions = {};
      _chainIdx = 0;
      _chainSelectedOption = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ayahs = state.quran.getPageAyahs(widget.page);
    if (ayahs.isEmpty) return const Center(child: Text('لا توجد آيات'));

    final safeIdx = _ayahIdx.clamp(0, ayahs.length - 1);
    final ayah = ayahs[safeIdx];

    if (_shuffledIndices.length != ayah.uthmaniWords.length) {
      _initWordOrder(ayah);
    }
    if (_blankPositions.isEmpty) {
      _initCloze(ayah);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Tactile Drill Switcher
        SegmentedButton<_TactileDrillType>(
          segments: const [
            ButtonSegment(value: _TactileDrillType.wordOrder, label: Text('ترتيب الكلمات', style: TextStyle(fontSize: 12))),
            ButtonSegment(value: _TactileDrillType.clozeBlanks, label: Text('ملء الفراغات', style: TextStyle(fontSize: 12))),
            ButtonSegment(value: _TactileDrillType.ayahChain, label: Text('ربط الآيات', style: TextStyle(fontSize: 12))),
          ],
          selected: {_drill},
          onSelectionChanged: (s) => setState(() => _drill = s.first),
        ),
        const SizedBox(height: 12),

        if (_drill == _TactileDrillType.wordOrder)
          _buildWordOrderCard(context, state, ayahs, ayah, safeIdx)
        else if (_drill == _TactileDrillType.clozeBlanks)
          _buildClozeCard(context, state, ayahs, ayah, safeIdx)
        else
          _buildAyahChainCard(context, state, ayahs),
      ],
    );
  }

  Widget _buildWordOrderCard(
    BuildContext context,
    AppState state,
    List<Ayah> ayahs,
    Ayah ayah,
    int safeIdx,
  ) {
    final words = ayah.uthmaniWords;
    final done = _pickedOrder.length == words.length;
    final nextExpected = _pickedOrder.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('رتّب كلمات آية ${ayah.numberInSurah} باللمس', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text('الأخطاء: $_wrongTaps', style: TextStyle(color: _wrongTaps > 0 ? Colors.red : const Color(0xFF059669), fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 10),
            // Assembled Answer Box
            Container(
              constraints: const BoxConstraints(minHeight: 80),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF065F46).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF065F46).withValues(alpha: 0.35)),
              ),
              child: _pickedOrder.isEmpty
                  ? const Center(child: Text('انقر الكلمات بالأسفل بالترتيب الصحيح لبناء الآية'))
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _pickedOrder.map((idx) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            words[idx],
                            style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22),
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 14),
            if (done) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text('أحسنت! ركّبت الآية بنجاح ⭐', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: () => setState(() => _initWordOrder(ayah)),
                          child: const Text('إعادة'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            final next = (safeIdx + 1) % ayahs.length;
                            setState(() {
                              _ayahIdx = next;
                              _initWordOrder(ayahs[next]);
                              _initCloze(ayahs[next]);
                            });
                          },
                          child: const Text('الآية التالية'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _shuffledIndices.where((idx) => !_pickedOrder.contains(idx)).map((idx) {
                  return ActionChip(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    label: Text(
                      words[idx],
                      style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 21),
                    ),
                    onPressed: () {
                      // Allow duplicate identical words in same ayah!
                      final isMatch = idx == nextExpected || words[idx] == words[nextExpected];
                      if (isMatch) {
                        HapticFeedback.lightImpact();
                        setState(() => _pickedOrder.add(idx));
                      } else {
                        HapticFeedback.heavyImpact();
                        setState(() => _wrongTaps++);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            duration: Duration(milliseconds: 900),
                            content: Text('ليست هذه الكلمة التالية — ركّز في تسلسل الآية!'),
                          ),
                        );
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => _pickedOrder.add(nextExpected));
                  },
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                  label: const Text('تلميح: أكشف الكلمة التالية'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClozeCard(
    BuildContext context,
    AppState state,
    List<Ayah> ayahs,
    Ayah ayah,
    int safeIdx,
  ) {
    final words = ayah.uthmaniWords;
    final allFilled = _blankPositions.every((pos) => _filledBlanks[pos] == words[pos]);

    // Build 4 smart choices for active blank position
    final choices = <String>[];
    if (_activeBlankPos != null && _activeBlankPos! < words.length) {
      final correctWord = words[_activeBlankPos!];
      choices.add(correctWord);
      final pool = ayahs
          .expand((a) => a.uthmaniWords)
          .where((w) => w != correctWord && w.length >= 2)
          .toSet()
          .toList()
        ..shuffle(Random(ayah.globalId + _activeBlankPos!));
      choices.addAll(pool.take(3));
      choices.shuffle(Random(_activeBlankPos! + 17));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('ملء الفراغات — آية ${ayah.numberInSurah}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                ChoiceChip(
                  label: const Text('٢٥٪'),
                  selected: _clozeDifficulty == 0.25,
                  onSelected: (_) => setState(() {
                    _clozeDifficulty = 0.25;
                    _initCloze(ayah);
                  }),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  label: const Text('٥٠٪'),
                  selected: _clozeDifficulty == 0.5,
                  onSelected: (_) => setState(() {
                    _clozeDifficulty = 0.5;
                    _initCloze(ayah);
                  }),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  label: const Text('٧٥٪'),
                  selected: _clozeDifficulty == 0.75,
                  onSelected: (_) => setState(() {
                    _clozeDifficulty = 0.75;
                    _initCloze(ayah);
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 8,
              children: [
                for (int i = 0; i < words.length; i++)
                  if (!_blankPositions.contains(i))
                    Text(words[i], style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 23))
                  else
                    GestureDetector(
                      onTap: () => setState(() => _activeBlankPos = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _filledBlanks[i] == words[i]
                              ? const Color(0xFF059669).withValues(alpha: 0.18)
                              : (_activeBlankPos == i
                                  ? const Color(0xFFC89B3C).withValues(alpha: 0.25)
                                  : Colors.grey.withValues(alpha: 0.18)),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _activeBlankPos == i ? const Color(0xFFC89B3C) : Colors.grey,
                            width: _activeBlankPos == i ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          _filledBlanks[i] ?? '______',
                          style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 22,
                            color: _filledBlanks[i] == words[i] ? const Color(0xFF059669) : null,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 16),
            if (allFilled)
              FilledButton.icon(
                onPressed: () {
                  final next = (safeIdx + 1) % ayahs.length;
                  setState(() {
                    _ayahIdx = next;
                    _initCloze(ayahs[next]);
                    _initWordOrder(ayahs[next]);
                  });
                },
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('ممتاز! انتقل للآية التالية'),
              )
            else if (choices.isNotEmpty) ...[
              const Text('اختر الكلمة الصحيحة للفراغ المحدد:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: choices.map((c) {
                  return FilledButton.tonal(
                    onPressed: () {
                      if (_activeBlankPos == null) return;
                      if (c == words[_activeBlankPos!]) {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _filledBlanks[_activeBlankPos!] = c;
                          final remaining = _blankPositions.where((p) => _filledBlanks[p] != words[p]).toList()..sort();
                          _activeBlankPos = remaining.isNotEmpty ? remaining.first : null;
                        });
                      } else {
                        HapticFeedback.heavyImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(duration: Duration(milliseconds: 800), content: Text('حاول مرة أخرى!')),
                        );
                      }
                    },
                    child: Text(c, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 21)),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Ayah Chaining Match: Connect current ayah to the exact opening of the next ayah (or next page bridge!)
  Widget _buildAyahChainCard(BuildContext context, AppState state, List<Ayah> ayahs) {
    final safeIdx = _chainIdx.clamp(0, ayahs.length - 1);
    final current = ayahs[safeIdx];
    final nextAyah = state.quran.getNextAyah(current);
    if (nextAyah == null) {
      return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('نهاية المصحف الشريف!')));
    }

    // Build 3 distractors from same page or neighboring pages
    final distractors = state.quran
        .getPageAyahs(widget.page)
        .where((a) => a.globalId != nextAyah.globalId && a.globalId != current.globalId)
        .toList();
    if (distractors.length < 3 && widget.page < 604) {
      distractors.addAll(state.quran.getPageAyahs(widget.page + 1).where((a) => a.globalId != nextAyah.globalId));
    }
    distractors.shuffle(Random(current.globalId + 99));
    final options = [nextAyah, ...distractors.take(3)]..shuffle(Random(current.globalId * 7));

    final isPageBridge = nextAyah.page != current.page;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(isPageBridge ? Icons.compare_arrows_rounded : Icons.link_rounded, color: const Color(0xFFB45309)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isPageBridge
                        ? 'تحدي جسر الصفحة (ما أول آية في ص ${nextAyah.page}؟)'
                        : 'ما الآية التي تلي آية ${current.numberInSurah} مباشرة؟',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFC89B3C).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                current.textUthmani,
                style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 1.8),
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(options.length, (i) {
              final opt = options[i];
              final isCorrect = opt.globalId == nextAyah.globalId;
              final selected = _chainSelectedOption == i;
              Color? bg;
              if (_chainSelectedOption != null) {
                if (isCorrect) bg = const Color(0xFF059669).withValues(alpha: 0.18);
                if (selected && !isCorrect) bg = Colors.red.withValues(alpha: 0.18);
              }
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
                ),
                child: ListTile(
                  title: Text(
                    '«${opt.uthmaniWords.take(8).join(' ')}...»',
                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 20),
                  ),
                  onTap: () {
                    setState(() {
                      _chainSelectedOption = i;
                      _chainAnsweredCorrectly = isCorrect;
                    });
                    if (isCorrect) {
                      HapticFeedback.lightImpact();
                    } else {
                      HapticFeedback.heavyImpact();
                    }
                  },
                ),
              );
            }),
            if (_chainSelectedOption != null)
              FilledButton(
                onPressed: () {
                  setState(() {
                    _chainIdx = (safeIdx + 1) % ayahs.length;
                    _chainSelectedOption = null;
                    _chainAnsweredCorrectly = false;
                  });
                },
                child: Text(_chainAnsweredCorrectly ? 'ممتاز! الرابط التالي ←' : 'جرّب الرابط التالي ←'),
              ),
          ],
        ),
      ),
    );
  }
}
