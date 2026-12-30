import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/hifz_models.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../services/arabic_matcher.dart';
import '../services/gemini_tajweed_service.dart';
import '../services/tajweed_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/audio_player_bar.dart';
import '../widgets/tajweed_text.dart';
import '../widgets/visual_imagery_helper.dart';

/// «مصحف صاحب القرآن البصري»
/// Combines:
/// - Authentic 604-page Madinah Mushaf layout + Toggleable Interactive Ayah Cards view
/// - 17-Rule Offline Color-Coded Tajweed + Tap any Ayah for full rule breakdown & Tafsir Muyassar
/// - Visual Memory Layers: Semantic Color Chunks (أميرة يسري / أمل ثابت), Anchor & Repeated-Word
///   Golden Highlights (عفاف مرعي), Visual-Imaginative Scene Badges, Mutashabihat ⇄ side-by-side
///   color-diff badges, Word-Level Red Mistake Markers (Long-press any word!), Next-Page Visual Bridge,
///   5-Stage Progressive Hiding with Tap-to-Reveal, Personal Mental Link Notes + Gemini AI Link Builder!
class VisualMushafScreen extends StatefulWidget {
  const VisualMushafScreen({super.key});

  @override
  State<VisualMushafScreen> createState() => _VisualMushafScreenState();
}

class _VisualMushafScreenState extends State<VisualMushafScreen> {
  late PageController _pageController;
  int _lastSyncedPage = 1;
  // Revealed words per ayah globalId when in hiding mode
  final Map<int, Set<int>> _revealedWords = {};
  bool _bridgeRevealed = false;
  bool _generatingAiLinks = false;

  @override
  void initState() {
    super.initState();
    final initial = context.read<AppState>().currentMushafPage;
    _lastSyncedPage = initial;
    _pageController = PageController(initialPage: initial - 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final desired = context.watch<AppState>().currentMushafPage;
    if (desired != _lastSyncedPage && _pageController.hasClients) {
      _lastSyncedPage = desired;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(desired - 1);
        }
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _jumpToPage(int page) {
    final p = page.clamp(1, 604);
    _lastSyncedPage = p;
    _revealedWords.clear();
    _bridgeRevealed = false;
    context.read<AppState>().setCurrentMushafPage(p);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(p - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = state.mushafPalette;
    final currentPage = state.currentMushafPage;
    final pageAyahs = state.quran.getPageAyahs(currentPage);
    final primarySurah = pageAyahs.isNotEmpty ? pageAyahs.first.surahNumber : 1;

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _showNavigationJumpSheet(context, state),
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.quran.pageHeaderTitle(currentPage),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down_rounded, size: 20),
                ],
              ),
              Text(
                'مصحف صاحب القرآن • ص ${ArabicMatcher.toArabicDigits(currentPage)} • ج ${ArabicMatcher.toArabicDigits(state.quran.pageJuz(currentPage))}',
                style: const TextStyle(fontSize: 11, color: Color(0xFFFDE68A)),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: state.cardViewMode ? 'التبديل لعرض مصحف ٦٠٤ صفحة' : 'التبديل لوضع بطاقات الآيات',
            icon: Icon(state.cardViewMode ? Icons.menu_book_rounded : Icons.view_agenda_rounded),
            onPressed: state.toggleCardViewMode,
          ),
          IconButton(
            tooltip: 'حفظ علامة مرجعية',
            icon: Icon(
              state.bookmarks.contains(currentPage)
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: state.bookmarks.contains(currentPage) ? const Color(0xFFFBBF24) : Colors.white,
            ),
            onPressed: () => state.toggleBookmark(currentPage),
          ),
          IconButton(
            tooltip: 'إعدادات المصحف البصري',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => _showVisualSettingsSheet(context, state),
          ),
        ],
      ),
      body: Column(
        children: [
          // Visual Memory Super-Toolbar (1-tap toggles for all visual Hifz techniques!)
          _buildVisualToolbar(context, state, palette, currentPage),

          // Main 604-Page Swipeable Mushaf
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: 604,
              onPageChanged: (idx) {
                _lastSyncedPage = idx + 1;
                _revealedWords.clear();
                _bridgeRevealed = false;
                state.setCurrentMushafPage(idx + 1);
              },
              itemBuilder: (ctx, idx) {
                final pageNum = idx + 1;
                return state.cardViewMode
                    ? _buildInteractiveCardsView(ctx, state, palette, pageNum)
                    : _buildVisualMushafPage(ctx, state, palette, pageNum);
              },
            ),
          ),

          // Sticky Smart Audio Repetition & Chaining Player Bar
          SmartAudioPlayerBar(
            targetAyahs: pageAyahs,
            primarySurah: primarySurah,
          ),
        ],
      ),
    );
  }

  Widget _buildVisualToolbar(
    BuildContext context,
    AppState state,
    MushafPalette palette,
    int pageNum,
  ) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: palette.cardBg,
        border: Border(bottom: BorderSide(color: palette.frameBorder.withValues(alpha: 0.35))),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        children: [
          _toolChip(
            label: _hidingModeLabel(state.hidingMode),
            icon: Icons.visibility_off_rounded,
            active: state.hidingMode != HidingMode.visible,
            color: const Color(0xFF7E22CE),
            onTap: () {
              final nextIdx = (state.hidingMode.index + 1) % HidingMode.values.length;
              setState(() => _revealedWords.clear());
              state.setHidingMode(HidingMode.values[nextIdx]);
            },
          ),
          _toolChip(
            label: 'تجويد ملون',
            icon: Icons.color_lens_rounded,
            active: state.showTajweedColors,
            color: const Color(0xFF059669),
            onTap: state.toggleTajweedColors,
          ),
          _toolChip(
            label: 'روابط بصرية',
            icon: Icons.link_rounded,
            active: state.showVisualAnchors,
            color: const Color(0xFFD97706),
            onTap: state.toggleVisualAnchors,
          ),
          _toolChip(
            label: 'تقسيم مقطعي',
            icon: Icons.view_quilt_rounded,
            active: state.showSemanticChunks,
            color: const Color(0xFF0284C7),
            onTap: state.toggleSemanticChunks,
          ),
          _toolChip(
            label: 'خريطة وروابط الصفحة',
            icon: Icons.hub_rounded,
            active: state.pageNotes.containsKey(pageNum),
            color: const Color(0xFF065F46),
            onTap: () => _showPageVisualMapAndNotesSheet(context, state, pageNum),
          ),
          _toolChip(
            label: 'مختبر الحفظ',
            icon: Icons.psychology_rounded,
            active: false,
            color: const Color(0xFFB91C1C),
            onTap: () => state.openPracticeForPage(pageNum, initialTab: 0),
          ),
        ],
      ),
    );
  }

  Widget _toolChip({
    required String label,
    required IconData icon,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: active ? color : color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: active ? Colors.white : color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Authentic 604-page «مصحف صاحب القرآن البصري» with ornate frame, visual chunks,
  /// repeated-word golden links, Mutashabihat badges, mistake markers, and Next-Page Bridge!
  Widget _buildVisualMushafPage(
    BuildContext context,
    AppState state,
    MushafPalette palette,
    int pageNum,
  ) {
    final chunks = state.quran.getPageVisualChunks(pageNum);
    final repeatedWords = state.quran.repeatedNormalizedWordsOnPage(pageNum);
    final pageMistakes = state.mistakesByAyahOnPage(pageNum);
    final progress = state.progressForPage(pageNum);
    final note = state.pageNotes[pageNum];
    final bridgeAyah = state.quran.getNextPageBridgeAyah(pageNum);
    final isRightPage = pageNum.isOdd;

    return AnimatedBuilder(
      animation: state.audio,
      builder: (ctx, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
          child: Container(
            decoration: BoxDecoration(
              color: palette.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.frameBorder, width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: palette.isDark ? 0.35 : 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Ornate Top Mushaf Page Ribbon
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: palette.emerald.withValues(alpha: palette.isDark ? 0.25 : 0.09),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                    border: Border(bottom: BorderSide(color: palette.frameBorder.withValues(alpha: 0.45))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'الجزء ${ArabicMatcher.toArabicDigits(state.quran.pageJuz(pageNum))} • الحزب ${ArabicMatcher.toArabicDigits(state.quran.pageHizb(pageNum))}',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: palette.secondaryText),
                      ),
                      Row(
                        children: [
                          Icon(
                            isRightPage ? Icons.align_horizontal_right : Icons.align_horizontal_left,
                            size: 14,
                            color: palette.goldAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isRightPage ? 'صفحة يمنى' : 'صفحة يسرى',
                            style: TextStyle(fontSize: 11, color: palette.goldAccent, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      _masteryPill(progress),
                    ],
                  ),
                ),

                // Hint bar when hiding mode is active
                if (state.hidingMode != HidingMode.visible)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    color: const Color(0xFF7E22CE).withValues(alpha: 0.1),
                    child: Row(
                      children: [
                        const Icon(Icons.touch_app_rounded, size: 16, color: Color(0xFF7E22CE)),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'انقر على أي كلمة مخفية لكشفها • اضغط مطولاً لتسجيل خطأ',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                          ),
                          onPressed: () {
                            setState(() {
                              for (final a in state.quran.getPageAyahs(pageNum)) {
                                _revealedWords[a.globalId] =
                                    Set.from(List.generate(a.uthmaniWords.length, (i) => i));
                              }
                            });
                          },
                          child: const Text('كشف الكل', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ),

                // Visual Semantic Chunks + Ayahs
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int cIdx = 0; cIdx < chunks.length; cIdx++)
                        _buildChunkBlock(
                          context: context,
                          state: state,
                          palette: palette,
                          chunkIndex: cIdx,
                          chunkAyahs: chunks[cIdx],
                          repeatedWords: repeatedWords,
                          pageMistakes: pageMistakes,
                        ),
                    ],
                  ),
                ),

                // Personal Visual Link Note Banner (if user saved a mental link!)
                if (note != null && note.mentalLink.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.goldAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.goldAccent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_fix_high_rounded, size: 17, color: palette.goldAccent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'رابطك الذهني: ${note.mentalLink}',
                            style: TextStyle(fontSize: 12, color: palette.primaryText, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Next-Page Visual Bridge (م. عفاف مرعي — جسر الانتقال للصفحة التالية)
                if (state.showPageBridge && bridgeAyah != null)
                  InkWell(
                    onTap: () => setState(() => _bridgeRevealed = !_bridgeRevealed),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: palette.emerald.withValues(alpha: palette.isDark ? 0.2 : 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.emerald.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.compare_arrows_rounded, size: 16, color: palette.emerald),
                              const SizedBox(width: 6),
                              Text(
                                'جسر الصفحة التالية (ص ${ArabicMatcher.toArabicDigits(pageNum + 1)}) — انقر للكشف/الإخفاء',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: palette.emerald,
                                ),
                              ),
                            ],
                          ),
                          if (_bridgeRevealed) ...[
                            const SizedBox(height: 4),
                            Text(
                              '«${bridgeAyah.uthmaniWords.take(8).join(' ')}...»',
                              style: TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: state.mushafFontSize * 0.78,
                                color: palette.primaryText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                // Page Footer (Number + Quick Mastery Evaluation Button)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: palette.frameBorder.withValues(alpha: 0.35))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () => _showQuickPageEvalSheet(context, state, pageNum),
                        icon: const Icon(Icons.verified_outlined, size: 18),
                        label: Text(
                          progress.isMemorized
                              ? 'تقييم المراجعة (سرد ×${progress.sardCount})'
                              : 'تسجيل حفظ هذه الصفحة',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                        decoration: BoxDecoration(
                          color: palette.goldAccent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.goldAccent.withValues(alpha: 0.6)),
                        ),
                        child: Text(
                          ArabicMatcher.toArabicDigits(pageNum),
                          style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: palette.goldAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChunkBlock({
    required BuildContext context,
    required AppState state,
    required MushafPalette palette,
    required int chunkIndex,
    required List<Ayah> chunkAyahs,
    required Set<String> repeatedWords,
    required Map<int, Set<int>> pageMistakes,
  }) {
    final chunkColor = palette.chunkTintColors[chunkIndex % palette.chunkTintColors.length];
    final scene = chunkAyahs.isNotEmpty ? VisualImageryHelper.sceneForAyah(chunkAyahs.first) : null;

    return Container(
      margin: EdgeInsets.only(bottom: state.showSemanticChunks ? 10 : 2),
      padding: state.showSemanticChunks ? const EdgeInsets.fromLTRB(8, 8, 10, 8) : EdgeInsets.zero,
      decoration: state.showSemanticChunks
          ? BoxDecoration(
              color: chunkColor.withValues(alpha: palette.isDark ? 0.08 : 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border(
                right: BorderSide(color: chunkColor, width: 3.5),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.showSemanticChunks && state.showVisualImagery && scene != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(scene.icon, size: 14, color: chunkColor),
                  const SizedBox(width: 5),
                  Text(
                    'مقطع ${ArabicMatcher.toArabicDigits(chunkIndex + 1)} • ${scene.title}',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: chunkColor),
                  ),
                ],
              ),
            ),
          for (final ayah in chunkAyahs) ...[
            if (ayah.numberInSurah == 1) _buildSurahOrnamentHeader(state, palette, ayah.surahNumber),
            VisualAyahWidget(
              ayah: ayah,
              palette: palette,
              fontSize: state.mushafFontSize,
              showTajweed: state.showTajweedColors,
              showVisualAnchors: state.showVisualAnchors,
              repeatedPageWords: repeatedWords,
              mistakeWordIndices: pageMistakes[ayah.globalId] ?? const {},
              hidingMode: state.hidingMode,
              revealedWordIndices: _revealedWords[ayah.globalId] ?? const {},
              isCurrentlyPlaying: state.audio.isPlaying &&
                  state.audio.currentSurah == ayah.surahNumber &&
                  state.audio.currentAyah == ayah.numberInSurah,
              mutashabihatCount: state.showMutashabihatBadges
                  ? state.quran.getMutashabihat(ayah.globalId).length
                  : 0,
              onTapAyah: () => _showAyahDeepSheet(context, state, ayah),
              onTapWord: (wordIdx, wordText) {
                if (state.hidingMode != HidingMode.visible) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    (_revealedWords[ayah.globalId] ??= <int>{}).add(wordIdx);
                  });
                } else {
                  _showAyahDeepSheet(context, state, ayah);
                }
              },
              onLongPressWord: (wordIdx, wordText) {
                HapticFeedback.mediumImpact();
                _showLogWordMistakeDialog(context, state, ayah, wordIdx, wordText);
              },
              onTapMutashabihat: () => _showMutashabihatSheet(context, state, ayah),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSurahOrnamentHeader(AppState state, MushafPalette palette, int surahNum) {
    final surah = state.quran.getSurah(surahNum);
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                palette.emerald.withValues(alpha: palette.isDark ? 0.35 : 0.14),
                palette.goldAccent.withValues(alpha: palette.isDark ? 0.25 : 0.16),
                palette.emerald.withValues(alpha: palette.isDark ? 0.35 : 0.14),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.goldAccent, width: 1.4),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                surah.revelationArabic,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.secondaryText),
              ),
              Text(
                surah.arabicName,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: palette.primaryText,
                ),
              ),
              Text(
                '${ArabicMatcher.toArabicDigits(surah.ayahCount)} آية',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.secondaryText),
              ),
            ],
          ),
        ),
        if (surahNum != 1 && surahNum != 9)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'AmiriQuran',
                fontSize: state.mushafFontSize * 0.92,
                color: palette.emerald,
              ),
            ),
          ),
      ],
    );
  }

  /// Mode 2: Interactive Ayah Cards view (بطاقات الآيات التفاعلية للحفظ والتخيل والتكرار)
  Widget _buildInteractiveCardsView(
    BuildContext context,
    AppState state,
    MushafPalette palette,
    int pageNum,
  ) {
    final ayahs = state.quran.getPageAyahs(pageNum);
    final repeated = state.quran.repeatedNormalizedWordsOnPage(pageNum);
    final pageMistakes = state.mistakesByAyahOnPage(pageNum);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      itemCount: ayahs.length,
      itemBuilder: (ctx, i) {
        final ayah = ayahs[i];
        final scene = VisualImageryHelper.sceneForAyah(ayah);
        final spatial = VisualImageryHelper.spatialPositionOnPage(ayah, ayahs);
        final mutCount = state.quran.getMutashabihat(ayah.globalId).length;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.frameBorder.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Scene + Spatial badge row
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: scene.primaryColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(scene.icon, size: 14, color: scene.primaryColor),
                        const SizedBox(width: 5),
                        Text(
                          scene.title,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: scene.primaryColor),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    spatial.label,
                    style: TextStyle(fontSize: 10.5, color: palette.secondaryText),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              VisualAyahWidget(
                ayah: ayah,
                palette: palette,
                fontSize: state.mushafFontSize,
                showTajweed: state.showTajweedColors,
                showVisualAnchors: state.showVisualAnchors,
                repeatedPageWords: repeated,
                mistakeWordIndices: pageMistakes[ayah.globalId] ?? const {},
                hidingMode: state.hidingMode,
                revealedWordIndices: _revealedWords[ayah.globalId] ?? const {},
                mutashabihatCount: mutCount,
                onTapAyah: () => _showAyahDeepSheet(context, state, ayah),
                onTapWord: (idx, _) {
                  if (state.hidingMode != HidingMode.visible) {
                    setState(() => (_revealedWords[ayah.globalId] ??= <int>{}).add(idx));
                  } else {
                    _showAyahDeepSheet(context, state, ayah);
                  }
                },
                onLongPressWord: (idx, w) => _showLogWordMistakeDialog(context, state, ayah, idx, w),
                onTapMutashabihat: () => _showMutashabihatSheet(context, state, ayah),
              ),
              const SizedBox(height: 8),
              // Tafsir Muyassar teaser + Imaginative cue
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.pageBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'التفسير الميسر: ${ayah.tafsirMuyassar}',
                      style: TextStyle(fontSize: 12, color: palette.secondaryText, height: 1.45),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'تخيّل بصري: ${scene.cuePrompt}',
                      style: TextStyle(fontSize: 11.5, color: scene.primaryColor, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => state.audio.playAyah(state.selectedReciter, ayah, repeats: 3),
                    icon: const Icon(Icons.volume_up_rounded, size: 16),
                    label: const Text('استماع ×٣', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showAyahDeepSheet(context, state, ayah),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                    label: const Text('أحكام التجويد', style: TextStyle(fontSize: 12)),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'تدرّب كلمة بكلمة',
                    onPressed: () => state.openPracticeForPage(pageNum, initialTab: 0),
                    icon: Icon(Icons.psychology_rounded, color: palette.emerald),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _masteryPill(PageProgress p) {
    final (label, col) = switch (p.stage) {
      PageMasteryStage.mastered => ('متقن ⭐', const Color(0xFF059669)),
      PageMasteryStage.farReview => ('تعاهد ${p.masteryScore.round()}%', const Color(0xFF0284C7)),
      PageMasteryStage.nearReview => ('ربط قريب', const Color(0xFFD97706)),
      PageMasteryStage.learning => ('جديد', const Color(0xFF7E22CE)),
      PageMasteryStage.unmemorized => ('غير محفوظ', Colors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: col)),
    );
  }

  String _hidingModeLabel(HidingMode m) {
    switch (m) {
      case HidingMode.visible:
        return 'إخفاء: ظاهر';
      case HidingMode.firstWordsOnly:
        return 'أوائل الآيات';
      case HidingMode.halfHidden:
        return 'إخفاء ٥٠٪';
      case HidingMode.endingsHidden:
        return 'إخفاء الخواتيم';
      case HidingMode.allHidden:
        return 'مخفي بالكامل';
    }
  }

  /// Detailed Ayah Sheet: Full Tajweed Rules Breakdown, Tafsir Muyassar, Visual Scene, Spatial Map, Mutashabihat!
  void _showAyahDeepSheet(BuildContext context, AppState state, Ayah ayah) {
    final surah = state.quran.getSurah(ayah.surahNumber);
    final rules = TajweedEngine.extractRulesInAyah(ayah.textTajweed);
    final scene = VisualImageryHelper.sceneForAyah(ayah);
    final pageAyahs = state.quran.getPageAyahs(ayah.page);
    final spatial = VisualImageryHelper.spatialPositionOnPage(ayah, pageAyahs);
    final muts = state.quran.getMutashabihat(ayah.globalId);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${surah.arabicName} — آية ${ArabicMatcher.toArabicDigits(ayah.numberInSurah)} (ص ${ArabicMatcher.toArabicDigits(ayah.page)})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => state.audio.playAyah(state.selectedReciter, ayah, repeats: 3),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('استمع ×٣'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SimpleTajweedRichText(tajweedText: ayah.textTajweed, fontSize: 25),
            const SizedBox(height: 12),

            // Photographic Spatial Map + Visual-Imaginative Scene Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scene.primaryColor.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scene.primaryColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  MushafSpatialPositionDiagram(
                    pageNumber: ayah.page,
                    highlightRatio: spatial.ratio,
                    isRightPage: ayah.page.isOdd,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(scene.icon, size: 17, color: scene.primaryColor),
                            const SizedBox(width: 6),
                            Text(scene.title, style: TextStyle(fontWeight: FontWeight.w800, color: scene.primaryColor)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'موضعها البصري: ${spatial.label} (${ayah.page.isOdd ? "صفحة يمنى" : "صفحة يسرى"})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(scene.cuePrompt, style: const TextStyle(fontSize: 12, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Tafsir Muyassar
            const Text('التفسير الميسّر (فهم المعنى نصف الحفظ):', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            const SizedBox(height: 6),
            Text(ayah.tafsirMuyassar, style: const TextStyle(fontSize: 13.5, height: 1.6)),
            const SizedBox(height: 16),

            // Tajweed Rules in this Ayah
            Text('أحكام التجويد في هذه الآية (${rules.length}):', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            const SizedBox(height: 8),
            ...rules.map((r) {
              final isDark = Theme.of(ctx).brightness == Brightness.dark;
              final col = isDark ? r.rule.darkColor : r.rule.lightColor;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: col.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: col.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            r.sampleText,
                            style: const TextStyle(fontFamily: 'AmiriQuran', color: Colors.white, fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(r.rule.arabicName, style: TextStyle(fontWeight: FontWeight.w800, color: col)),
                        ),
                        Text(r.rule.harakat, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(r.rule.description, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              );
            }),

            if (muts.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showMutashabihatSheet(context, state, ayah);
                },
                icon: const Icon(Icons.compare_arrows_rounded),
                label: Text('عرض المتشابهات القرآنية (${muts.length} مواضع) مع التمييز اللوني للفرق'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Mutashabihat Side-by-Side Color-Diff Sheet (عفاف مرعي & عادل الجندي style!)
  void _showMutashabihatSheet(BuildContext context, AppState state, Ayah sourceAyah) {
    final matches = state.quran.getMutashabihat(sourceAyah.globalId);
    final srcSurah = state.quran.getSurah(sourceAyah.surahNumber);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'المتشابهات القرآنية — تظليل الفروق الدقيقة',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'الكلمات المظلّلة باللون الأحمر/الذهبي هي موضع الاختلاف بين الآيتين لضبطها دون التباس:',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFF065F46).withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الآية الحالية: ${srcSurah.arabicName} (${sourceAyah.numberInSurah}) — ص ${sourceAyah.page}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sourceAyah.textUthmani,
                      style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 1.8),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...matches.map((m) {
              final other = state.quran.ayahByGlobalId[m.targetGlobalId];
              if (other == null) return const SizedBox.shrink();
              final otherSurah = state.quran.getSurah(other.surahNumber);
              final diff = ArabicMatcher.diffMutashabihat(sourceAyah.uthmaniWords, other.uthmaniWords);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${otherSurah.arabicName} (آية ${other.numberInSurah}) — ص ${other.page}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Chip(
                            label: Text('تشابه ${(m.similarity * 100).round()}%', style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          for (int i = 0; i < other.uthmaniWords.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: diff.diffInB.contains(i)
                                  ? BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.red.withValues(alpha: 0.5)),
                                    )
                                  : null,
                              child: Text(
                                other.uthmaniWords[i],
                                style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 21,
                                  color: diff.diffInB.contains(i) ? Colors.red.shade700 : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _jumpToPage(other.page);
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('الانتقال لصفحة الآية'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Visual Page Mind-Map & Personal Mental Links Sheet (أمل ثابت + أميرة يسري + عفاف مرعي + Gemini AI!)
  void _showPageVisualMapAndNotesSheet(BuildContext context, AppState state, int pageNum) {
    final existing = state.pageNotes[pageNum];
    final linkCtrl = TextEditingController(text: existing?.mentalLink ?? '');
    final bridgeCtrl = TextEditingController(text: existing?.pageBridgeNote ?? '');
    final chunks = state.quran.getPageVisualChunks(pageNum);
    final repeated = state.quran.repeatedNormalizedWordsOnPage(pageNum);
    final ayahs = state.quran.getPageAyahs(pageNum);
    final bridgeAyah = state.quran.getNextPageBridgeAyah(pageNum);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الخريطة البصرية وروابط صفحة ${ArabicMatcher.toArabicDigits(pageNum)}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                // Visual Flowchart of the page chunks!
                for (int i = 0; i < chunks.length; i++) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF065F46).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF065F46).withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مقطع ${i + 1}: آية ${chunks[i].first.numberInSurah} ← آية ${chunks[i].last.numberInSurah} (${VisualImageryHelper.sceneForAyah(chunks[i].first).title})',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Color(0xFF065F46)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'البداية: «${chunks[i].first.uthmaniWords.take(5).join(' ')}...»\nالخاتمة: «...${chunks[i].last.uthmaniWords.reversed.take(4).toList().reversed.join(' ')}»',
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  if (i < chunks.length - 1)
                    const Center(child: Icon(Icons.arrow_downward_rounded, size: 18, color: Color(0xFFC89B3C))),
                ],
                if (repeated.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'الكلمات المتكررة بالصفحة (روابط لفظية تلقائية): ${repeated.take(10).join(' • ')}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB45309)),
                  ),
                ],
                const SizedBox(height: 12),
                // Generate with Gemini AI button!
                OutlinedButton.icon(
                  onPressed: _generatingAiLinks
                      ? null
                      : () async {
                          setModalState(() => _generatingAiLinks = true);
                          try {
                            final generated = await GeminiTajweedService.generateVisualLinksForPage(
                              apiKey: state.geminiApiKey,
                              page: pageNum,
                              surahHeader: state.quran.pageHeaderTitle(pageNum),
                              ayahs: ayahs,
                              nextPageFirstAyah: bridgeAyah,
                            );
                            linkCtrl.text = generated;
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                              );
                            }
                          } finally {
                            setModalState(() => _generatingAiLinks = false);
                          }
                        },
                  icon: _generatingAiLinks
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome_rounded),
                  label: const Text('توليد الروابط البصرية وخريطة الصفحة عبر Gemini AI'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: linkCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'رابطك الذهني والتدبري الشخصي للصفحة',
                    hintText: 'اكتب رابط المعاني والخواتيم كما تفهمه...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bridgeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'رابط الانتقال للصفحة التالية (جسر عفاف مرعي)',
                    hintText: 'مثال: خُتمت بـ «أفلا تعقلون» فتفتح الصفحة التالية بـ...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    await state.savePageNote(
                      pageNum,
                      mentalLink: linkCtrl.text,
                      bridgeNote: bridgeCtrl.text,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ الروابط على هذه الصفحة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogWordMistakeDialog(
    BuildContext context,
    AppState state,
    Ayah ayah,
    int wordIdx,
    String wordText,
  ) {
    MistakeType chosen = MistakeType.hifzForget;
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('تسجيل موضع تنبيه عند «$wordText»'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('اختر نوع الملاحظة ليتم تظليل الكلمة ورفع أولوية مراجعتها:'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: MistakeType.values.map((t) {
                  return ChoiceChip(
                    selected: chosen == t,
                    label: Text(MistakeEntry.typeArabic(t), style: const TextStyle(fontSize: 12)),
                    onSelected: (_) => setDlg(() => chosen = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة قصيرة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                await state.logWordMistake(
                  ayah: ayah,
                  wordIndex: wordIdx,
                  wordText: wordText,
                  type: chosen,
                  note: noteCtrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('تسجيل'),
            ),
          ],
        ),
      ),
    );
  }

  void _showQuickPageEvalSheet(BuildContext context, AppState state, int pageNum) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('تقييم إتقان صفحة ${ArabicMatcher.toArabicDigits(pageNum)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _evalBtn(ctx, state, pageNum, 4, 'متقن كالفاتحة ⭐', const Color(0xFF059669)),
                _evalBtn(ctx, state, pageNum, 3, 'حفظ/مراجعة جيدة ✓', const Color(0xFF0284C7)),
                _evalBtn(ctx, state, pageNum, 2, 'يحتاج تثبيت قريب', const Color(0xFFD97706)),
                _evalBtn(ctx, state, pageNum, 1, 'متفلت / أعده غداً', const Color(0xFFDC2626)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _evalBtn(BuildContext ctx, AppState state, int page, int rating, String label, Color col) {
    return FilledButton(
      style: FilledButton.styleFrom(backgroundColor: col),
      onPressed: () async {
        await state.recordPageEvaluation(page: page, rating: rating, addedSard: 1);
        if (ctx.mounted) {
          Navigator.pop(ctx);
          ScaffoldMessenger.of(ctx).showSnackBar(
            const SnackBar(content: Text('تم تحديث حالة الصفحة وموعد المراجعة القادم (FSRS)')),
          );
        }
      },
      child: Text(label),
    );
  }

  void _showVisualSettingsSheet(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('تخصيص مصحف صاحب القرآن البصري', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text('لون ورق المصحف:', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: MushafVisualTheme.values.map((t) {
                    return ChoiceChip(
                      selected: state.mushafTheme == t,
                      label: Text(MushafPalette.themeLabel(t)),
                      onSelected: (_) {
                        state.setMushafTheme(t);
                        setS(() {});
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Text('حجم الخط العثماني: ${state.mushafFontSize.round()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Slider(
                  value: state.mushafFontSize,
                  min: 18,
                  max: 34,
                  divisions: 16,
                  onChanged: (v) {
                    state.setMushafFontSize(v);
                    setS(() {});
                  },
                ),
                SwitchListTile(
                  title: const Text('جسر الصفحة التالية (عفاف مرعي)'),
                  value: state.showPageBridge,
                  onChanged: (_) {
                    state.togglePageBridge();
                    setS(() {});
                  },
                ),
                SwitchListTile(
                  title: const Text('شارات المتشابهات داخل الصفحة (⇄)'),
                  value: state.showMutashabihatBadges,
                  onChanged: (_) {
                    state.toggleMutashabihatBadges();
                    setS(() {});
                  },
                ),
                SwitchListTile(
                  title: const Text('مشاهد وأيقونات التخيل البصري للمقاطع'),
                  value: state.showVisualImagery,
                  onChanged: (_) {
                    state.toggleVisualImagery();
                    setS(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fast Surah / Juz / Page / Full-Quran Search Navigator!
  void _showNavigationJumpSheet(BuildContext context, AppState state) {
    final searchCtrl = TextEditingController();
    List<Ayah> searchResults = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DefaultTabController(
        length: 3,
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Column(
            children: [
              const SizedBox(height: 10),
              const TabBar(
                tabs: [
                  Tab(text: 'السور (١١٤)'),
                  Tab(text: 'الأجزاء والصفحة'),
                  Tab(text: 'بحث فوري'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    // 114 Surahs list
                    ListView.builder(
                      itemCount: state.quran.surahs.length,
                      itemBuilder: (_, i) {
                        final s = state.quran.surahs[i];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 17,
                            child: Text('${s.number}', style: const TextStyle(fontSize: 12)),
                          ),
                          title: Text(s.arabicName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${s.revelationArabic} • ${s.ayahCount} آية • ص ${s.startPage}–${s.endPage}'),
                          onTap: () {
                            Navigator.pop(ctx);
                            _jumpToPage(s.startPage);
                          },
                        );
                      },
                    ),
                    // 30 Juzs + Direct Page Jump
                    ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'انتقل إلى رقم صفحة (١ – ٦٠٤)',
                                  border: OutlineInputBorder(),
                                ),
                                onSubmitted: (val) {
                                  final p = int.tryParse(val);
                                  if (p != null && p >= 1 && p <= 604) {
                                    Navigator.pop(ctx);
                                    _jumpToPage(p);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List.generate(30, (jIdx) {
                            final juz = jIdx + 1;
                            final juzAyahs = state.quran.ayahsByJuz[juz];
                            final page = juzAyahs != null && juzAyahs.isNotEmpty ? juzAyahs.first.page : 1;
                            return ActionChip(
                              label: Text('الجزء $juz (ص $page)'),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _jumpToPage(page);
                              },
                            );
                          }),
                        ),
                      ],
                    ),
                    // Instant Full-Quran Offline Search
                    StatefulBuilder(
                      builder: (_, setSearchState) => Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: TextField(
                              controller: searchCtrl,
                              decoration: const InputDecoration(
                                hintText: 'ابحث في ٦٢٣٦ آية بدون إنترنت...',
                                prefixIcon: Icon(Icons.search_rounded),
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (q) {
                                setSearchState(() {
                                  searchResults = state.quran.searchAyahs(q);
                                });
                              },
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: searchResults.length,
                              itemBuilder: (_, i) {
                                final a = searchResults[i];
                                final s = state.quran.getSurah(a.surahNumber);
                                return ListTile(
                                  title: Text(
                                    a.textUthmani,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 18),
                                  ),
                                  subtitle: Text('${s.arabicName} (${a.numberInSurah}) — ص ${a.page}'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _jumpToPage(a.page);
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
