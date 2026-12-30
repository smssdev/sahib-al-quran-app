import 'package:flutter/material.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../services/arabic_matcher.dart';
import '../services/tajweed_engine.dart';
import '../theme/app_theme.dart';

/// Renders an Uthmani Ayah with ALL «مصحف صاحب القرآن البصري» visual memory overlays:
/// - Authentic AmiriQuran font & 17-rule color-coded Tajweed
/// - 5-Stage Progressive Hiding + Tap-to-Reveal word by word
/// - Visual Anchors (first words + endings highlighted softly)
/// - Automatic Repeated-Word Golden Links on the page
/// - Red mistake indicators on words logged in Mistake Bank
/// - Long-press any word to mark/unmark a personal mistake anchor!
class VisualAyahWidget extends StatelessWidget {
  final Ayah ayah;
  final MushafPalette palette;
  final double fontSize;
  final bool showTajweed;
  final bool showVisualAnchors;
  final Set<String> repeatedPageWords;
  final Set<int> mistakeWordIndices;
  final HidingMode hidingMode;
  final Set<int> revealedWordIndices;
  final bool isCurrentlyPlaying;
  final int mutashabihatCount;
  final VoidCallback? onTapAyah;
  final void Function(int wordIndex, String wordText)? onTapWord;
  final void Function(int wordIndex, String wordText)? onLongPressWord;
  final VoidCallback? onTapMutashabihat;

  const VisualAyahWidget({
    super.key,
    required this.ayah,
    required this.palette,
    required this.fontSize,
    required this.showTajweed,
    required this.showVisualAnchors,
    this.repeatedPageWords = const {},
    this.mistakeWordIndices = const {},
    this.hidingMode = HidingMode.visible,
    this.revealedWordIndices = const {},
    this.isCurrentlyPlaying = false,
    this.mutashabihatCount = 0,
    this.onTapAyah,
    this.onTapWord,
    this.onLongPressWord,
    this.onTapMutashabihat,
  });

  bool _isWordHidden(int idx, int total) {
    if (revealedWordIndices.contains(idx)) return false;
    switch (hidingMode) {
      case HidingMode.visible:
        return false;
      case HidingMode.firstWordsOnly:
        return idx >= 2;
      case HidingMode.halfHidden:
        return idx.isOdd;
      case HidingMode.endingsHidden:
        return total >= 3 && idx >= total - 2;
      case HidingMode.allHidden:
        return true;
    }
  }

  /// Splits Tajweed segments cleanly into word-aligned lists so each word retains its exact Tajweed colors!
  List<List<TajweedSegment>> _wordAlignedTajweedSegments() {
    final segs = TajweedEngine.parse(ayah.textTajweed);
    final words = <List<TajweedSegment>>[];
    var current = <TajweedSegment>[];

    for (final seg in segs) {
      final parts = seg.text.split(' ');
      for (int i = 0; i < parts.length; i++) {
        final piece = parts[i];
        if (piece.isNotEmpty) {
          current.add(TajweedSegment(piece, seg.ruleCode));
        }
        if (i < parts.length - 1) {
          if (current.isNotEmpty) {
            words.add(current);
            current = [];
          }
        }
      }
    }
    if (current.isNotEmpty) words.add(current);
    return words;
  }

  @override
  Widget build(BuildContext context) {
    final tajweedWords = _wordAlignedTajweedSegments();
    final uthmaniWords = ayah.uthmaniWords;
    final wordCount = tajweedWords.isNotEmpty ? tajweedWords.length : uthmaniWords.length;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: isCurrentlyPlaying
            ? palette.emerald.withValues(alpha: palette.isDark ? 0.22 : 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        alignment: WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 5,
        runSpacing: 6,
        children: [
          for (int i = 0; i < wordCount; i++)
            _buildWordTile(
              index: i,
              total: wordCount,
              rawWord: i < uthmaniWords.length
                  ? uthmaniWords[i]
                  : tajweedWords[i].map((e) => e.text).join(),
              segments: i < tajweedWords.length
                  ? tajweedWords[i]
                  : [TajweedSegment(uthmaniWords[i], null)],
            ),
          // Authentic Ornate Ayah Number Medallion
          GestureDetector(
            onTap: onTapAyah,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: palette.goldAccent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.goldAccent.withValues(alpha: 0.65), width: 1),
              ),
              child: Text(
                '﴿${ArabicMatcher.toArabicDigits(ayah.numberInSurah)}﴾',
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: fontSize * 0.72,
                  color: palette.goldAccent,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                ),
              ),
            ),
          ),
          // Mutashabihat visual badge right on the Mushaf!
          if (mutashabihatCount > 0)
            GestureDetector(
              onTap: onTapMutashabihat,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.55)),
                ),
                child: Text(
                  '⇄ ${ArabicMatcher.toArabicDigits(mutashabihatCount)}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWordTile({
    required int index,
    required int total,
    required String rawWord,
    required List<TajweedSegment> segments,
  }) {
    final hidden = _isWordHidden(index, total);
    final isMistake = mistakeWordIndices.contains(index);
    final norm = ArabicMatcher.normalize(rawWord);
    final isRepeatedLink = showVisualAnchors && repeatedPageWords.contains(norm);
    final isAnchorWord = showVisualAnchors && (index == 0 || (total >= 4 && index == total - 1));

    Color? bg;
    if (hidden) {
      bg = palette.hiddenBoxBg;
    } else if (isMistake) {
      bg = palette.mistakeBg;
    } else if (isRepeatedLink) {
      bg = palette.repeatedWordHighlight;
    } else if (isAnchorWord) {
      bg = palette.anchorHighlight;
    }

    return GestureDetector(
      onTap: () {
        if (onTapWord != null) {
          onTapWord!(index, rawWord);
        } else if (onTapAyah != null) {
          onTapAyah!();
        }
      },
      onLongPress: onLongPressWord != null ? () => onLongPressWord!(index, rawWord) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(
          horizontal: (bg != null) ? 5 : 1,
          vertical: 1,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(7),
          border: isMistake
              ? Border(bottom: BorderSide(color: Colors.red.shade600, width: 2.2))
              : (hidden
                  ? Border.all(color: palette.goldAccent.withValues(alpha: 0.35))
                  : null),
        ),
        child: hidden
            ? Opacity(
                opacity: 0.0,
                child: Text(
                  rawWord,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: fontSize,
                    height: 1.85,
                  ),
                ),
              )
            : RichText(
                textDirection: TextDirection.rtl,
                text: TextSpan(
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: fontSize,
                    color: palette.primaryText,
                    height: 1.85,
                  ),
                  children: segments.map((seg) {
                    final color = showTajweed
                        ? (TajweedEngine.colorForCode(seg.ruleCode, isDark: palette.isDark) ??
                            palette.primaryText)
                        : palette.primaryText;
                    return TextSpan(
                      text: seg.text,
                      style: TextStyle(color: color),
                    );
                  }).toList(),
                ),
              ),
      ),
    );
  }
}

/// Simple inline Tajweed RichText widget for cards, Tafsir sheets, and Mutashabihat diffs.
class SimpleTajweedRichText extends StatelessWidget {
  final String tajweedText;
  final double fontSize;
  final bool showTajweed;
  final TextAlign textAlign;

  const SimpleTajweedRichText({
    super.key,
    required this.tajweedText,
    this.fontSize = 23,
    this.showTajweed = true,
    this.textAlign = TextAlign.right,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFFF2EDE0) : const Color(0xFF1F1A12);
    final segments = TajweedEngine.parse(tajweedText);

    return RichText(
      textAlign: textAlign,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: fontSize,
          color: baseColor,
          height: 1.9,
        ),
        children: segments.map((seg) {
          final col = showTajweed
              ? (TajweedEngine.colorForCode(seg.ruleCode, isDark: isDark) ?? baseColor)
              : baseColor;
          return TextSpan(text: seg.text, style: TextStyle(color: col));
        }).toList(),
      ),
    );
  }
}
