import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../services/arabic_matcher.dart';
import '../../services/audio_service.dart';
import '../../widgets/tajweed_text.dart';
import '../../widgets/visual_imagery_helper.dart';

/// Tab 0: «الاستوديو البصري + السماعي + التخيلي — كلمةً بكلمة بالتراكم»
/// Combines photographic page positioning, imaginative visual scene cards,
/// word-by-word cumulative buildup (كلمة ١ -> ١+٢ -> ١+٢+٣ -> المقطع كاملاً),
/// guided 5-second eyes-closed visualization timer, Sheikh audio echo,
/// and Al-Shaimaa Al-Gendy's Cumulative Sard Counter!
class VisualWordCumulativeTab extends StatefulWidget {
  final int page;
  const VisualWordCumulativeTab({super.key, required this.page});

  @override
  State<VisualWordCumulativeTab> createState() => _VisualWordCumulativeTabState();
}

class _VisualWordCumulativeTabState extends State<VisualWordCumulativeTab> {
  int _ayahIndex = 0;
  int _revealedWordCount = 1;
  bool _hideForRecall = false;
  int _imaginationSeconds = 0;
  Timer? _imaginationTimer;
  int _sessionSardCount = 0;

  @override
  void didUpdateWidget(covariant VisualWordCumulativeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _ayahIndex = 0;
      _revealedWordCount = 1;
      _hideForRecall = false;
    }
  }

  @override
  void dispose() {
    _imaginationTimer?.cancel();
    super.dispose();
  }

  void _startImaginationCountdown() {
    _imaginationTimer?.cancel();
    setState(() {
      _hideForRecall = true;
      _imaginationSeconds = 5;
    });
    _imaginationTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_imaginationSeconds <= 1) {
        t.cancel();
        HapticFeedback.mediumImpact();
        setState(() => _imaginationSeconds = 0);
      } else {
        setState(() => _imaginationSeconds--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pageAyahs = state.quran.getPageAyahs(widget.page);
    if (pageAyahs.isEmpty) {
      return const Center(child: Text('لا توجد آيات في هذه الصفحة'));
    }

    final safeIdx = _ayahIndex.clamp(0, pageAyahs.length - 1);
    final ayah = pageAyahs[safeIdx];
    final words = ayah.uthmaniWords;
    final visibleCount = _revealedWordCount.clamp(1, words.length);
    final scene = VisualImageryHelper.sceneForAyah(ayah);
    final spatial = VisualImageryHelper.spatialPositionOnPage(ayah, pageAyahs);
    final surah = state.quran.getSurah(ayah.surahNumber);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // 1. Visual-Imaginative Scene & Spatial Position Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                scene.primaryColor.withValues(alpha: isDark ? 0.32 : 0.14),
                scene.secondaryColor.withValues(alpha: isDark ? 0.18 : 0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scene.primaryColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              MushafSpatialPositionDiagram(
                pageNumber: widget.page,
                highlightRatio: spatial.ratio,
                isRightPage: widget.page.isOdd,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(scene.icon, color: scene.primaryColor, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            scene.title,
                            style: TextStyle(fontWeight: FontWeight.w800, color: scene.primaryColor, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${surah.arabicName} • آية ${ArabicMatcher.toArabicDigits(ayah.numberInSurah)} (${spatial.label})',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(scene.cuePrompt, style: const TextStyle(fontSize: 12, height: 1.4)),
                    if (scene.wordSymbols.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: scene.wordSymbols.take(4).map((sym) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: scene.primaryColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(sym.icon, size: 12, color: scene.primaryColor),
                                const SizedBox(width: 4),
                                Text(sym.label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Ayah Step Selector (Navigate across page ayahs)
        Row(
          children: [
            IconButton.filledTonal(
              onPressed: safeIdx > 0
                  ? () => setState(() {
                        _ayahIndex = safeIdx - 1;
                        _revealedWordCount = 1;
                        _hideForRecall = false;
                      })
                  : null,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'الآية ${safeIdx + 1} من ${pageAyahs.length} في الصفحة',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  Text(
                    'التراكم الحالي: $visibleCount / ${words.length} كلمة',
                    style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              onPressed: safeIdx < pageAyahs.length - 1
                  ? () => setState(() {
                        _ayahIndex = safeIdx + 1;
                        _revealedWordCount = 1;
                        _hideForRecall = false;
                      })
                  : null,
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. Word-by-Word Cumulative Spotlight Card!
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_imaginationSeconds > 0)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF065F46).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.self_improvement_rounded, size: 36, color: Color(0xFF065F46)),
                        const SizedBox(height: 6),
                        Text(
                          'أغمض عينيك وتخيّل الكلمات ومشهد الآية... (${ArabicMatcher.toArabicDigits(_imaginationSeconds)})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                else if (_hideForRecall)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC89B3C).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFC89B3C).withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'ردّد المقطع من ذاكرتك البصرية الآن ثم اكشف للتحقق!',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () => setState(() => _hideForRecall = false),
                          icon: const Icon(Icons.visibility_rounded),
                          label: const Text('كشف للمطابقة البصرية'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Big spotlight of the newest added word + cumulative chain below it
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    decoration: BoxDecoration(
                      color: scene.primaryColor.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'الكلمة الجديدة (#${ArabicMatcher.toArabicDigits(visibleCount)})',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scene.primaryColor),
                        ),
                        Text(
                          words[visibleCount - 1],
                          style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 34,
                            color: scene.primaryColor,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('السلسلة التراكمية حتى الآن:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (int i = 0; i < words.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: i < visibleCount
                                ? (i == visibleCount - 1
                                    ? scene.primaryColor.withValues(alpha: 0.22)
                                    : const Color(0xFF065F46).withValues(alpha: 0.08))
                                : Colors.grey.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(9),
                            border: i == visibleCount - 1
                                ? Border.all(color: scene.primaryColor, width: 1.5)
                                : null,
                          ),
                          child: Text(
                            i < visibleCount ? words[i] : '••••',
                            style: TextStyle(
                              fontFamily: 'AmiriQuran',
                              fontSize: 23,
                              color: i < visibleCount ? null : Colors.transparent,
                              height: 1.7,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                // Word-by-Word Cumulative Action Buttons
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: visibleCount < words.length
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _hideForRecall = false;
                                _revealedWordCount++;
                              });
                            }
                          : null,
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text('أضف الكلمة التالية'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _hideForRecall = false;
                        _revealedWordCount = words.length;
                      }),
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: const Text('الآية كاملة'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _startImaginationCountdown,
                      icon: const Icon(Icons.self_improvement_rounded, size: 18),
                      label: const Text('تخيّل ٥ ثوانٍ ثم استرجع'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Auditory pairing buttons!
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => state.audio.playAyah(state.selectedReciter, ayah, repeats: 3),
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: Text('استمع للآية ×٣ (${state.selectedReciter.arabicName.replaceFirst('الشيخ ', '')})',
                            overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () {
                        final cumulativeRange = pageAyahs.sublist(0, safeIdx + 1);
                        state.audio.playAyahRange(
                          reciter: state.selectedReciter,
                          ayahs: cumulativeRange,
                          ayahRepeats: 1,
                          passageRepeats: 2,
                          mode: AudioRepeatMode.rangeLoop,
                        );
                      },
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: Text('اربط ١–${safeIdx + 1}', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // 4. Tafsir Muyassar (Understanding anchors imagination!)
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF065F46)),
            title: const Text('معنى الآية بالتفسير الميسّر (لتعميق التخيل)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            children: [
              Text(ayah.tafsirMuyassar, style: const TextStyle(fontSize: 13.5, height: 1.6)),
              const SizedBox(height: 8),
              SimpleTajweedRichText(tajweedText: ayah.textTajweed, fontSize: 22),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 5. Cumulative Sard Counter (عدّاد السرد الغيبي — د. الشيماء الجندي)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFF065F46).withValues(alpha: 0.14),
                  child: Text(
                    '$_sessionSardCount/${state.plan.dailySardTarget}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF065F46), fontSize: 13),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('عدّاد السرد التراكمي للصفحة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                      Text('اسرد المقطع غيباً بعد كل تراكم لترسيخ الصفحة', style: TextStyle(fontSize: 11.5)),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    setState(() => _sessionSardCount++);
                    if (_sessionSardCount >= state.plan.dailySardTarget) {
                      await state.recordPageEvaluation(
                        page: widget.page,
                        rating: 4,
                        addedSard: _sessionSardCount,
                        isNewMemorization: true,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('ما شاء الله! أتممت هدف السرد التراكمي وتم تثبيت الصفحة')),
                        );
                      }
                    }
                  },
                  child: const Text('+١ سرد'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
