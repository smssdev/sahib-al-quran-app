import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/hifz_models.dart';
import '../models/quran_models.dart';
import '../services/audio_service.dart';
import '../services/database_service.dart';
import '../services/plan_scheduler.dart';
import '../services/quran_repository.dart';
import '../theme/app_theme.dart';

enum HidingMode {
  visible,        // ظاهر بالكامل
  firstWordsOnly, // إظهار أول كلمتين من كل آية فقط
  halfHidden,     // إخفاء ٥٠٪ من الكلمات
  endingsHidden,  // إخفاء خواتيم الآيات فقط (تثبيت الفواصل)
  allHidden,      // إخفاء كامل للتسميع
}

class AppState extends ChangeNotifier {
  final QuranRepository quran = QuranRepository();
  final DatabaseService db = DatabaseService();
  final QuranAudioService audio = QuranAudioService();

  bool _initialized = false;
  String? _initError;

  HifzPlan _plan = HifzPlan.defaultPlan();
  Map<int, PageProgress> _pageProgress = {};
  List<MistakeEntry> _mistakes = [];
  Map<int, PageAnchorNote> _pageNotes = {};
  Map<String, DailyCompletionRecord> _dailyLogs = {};
  Set<int> _bookmarks = {};

  // Visual Mushaf & User Preferences
  MushafVisualTheme _mushafTheme = MushafVisualTheme.parchment;
  bool _appDarkMode = false;
  double _mushafFontSize = 24.0;
  bool _showTajweedColors = true;
  bool _showVisualAnchors = true;      // إبراز رؤوس الآيات والخواتيم والروابط المتكررة
  bool _showSemanticChunks = true;     // التقسيم المقطعي اللوني (أميرة يسري / أمل ثابت)
  bool _showMutashabihatBadges = true; // شارات المتشابهات داخل الصفحة
  bool _showPageBridge = true;         // جسر أول آية في الصفحة التالية (عفاف مرعي)
  bool _showVisualImagery = true;      // الرموز والصور الذهنية التخيلية للمقاطع
  bool _cardViewMode = false;          // false = مصحف 604 صفحة، true = بطاقات الآيات التفاعلية
  HidingMode _hidingMode = HidingMode.visible;
  int _currentMushafPage = 1;
  String _selectedReciterId = 'hassan_saleh';
  String _geminiApiKey = '';

  // Navigation trigger to jump smoothly between tabs with a target page
  int _selectedNavIndex = 0;
  int _practiceTargetPage = 1;
  int _practiceInitialTab = 0;

  bool get initialized => _initialized;
  String? get initError => _initError;
  HifzPlan get plan => _plan;
  Map<int, PageProgress> get pageProgress => _pageProgress;
  List<MistakeEntry> get mistakes => _mistakes;
  Map<int, PageAnchorNote> get pageNotes => _pageNotes;
  Map<String, DailyCompletionRecord> get dailyLogs => _dailyLogs;
  Set<int> get bookmarks => _bookmarks;

  MushafVisualTheme get mushafTheme => _mushafTheme;
  MushafPalette get mushafPalette => MushafPalette.fromTheme(_mushafTheme);
  bool get appDarkMode => _appDarkMode;
  double get mushafFontSize => _mushafFontSize;
  bool get showTajweedColors => _showTajweedColors;
  bool get showVisualAnchors => _showVisualAnchors;
  bool get showSemanticChunks => _showSemanticChunks;
  bool get showMutashabihatBadges => _showMutashabihatBadges;
  bool get showPageBridge => _showPageBridge;
  bool get showVisualImagery => _showVisualImagery;
  bool get cardViewMode => _cardViewMode;
  HidingMode get hidingMode => _hidingMode;
  int get currentMushafPage => _currentMushafPage;
  ReciterInfo get selectedReciter => ReciterInfo.byId(_selectedReciterId);
  String get geminiApiKey => _geminiApiKey;

  int get selectedNavIndex => _selectedNavIndex;
  int get practiceTargetPage => _practiceTargetPage;
  int get practiceInitialTab => _practiceInitialTab;

  int get memorizedPagesCount => _pageProgress.values.where((p) => p.isMemorized).length;
  int get masteredPagesCount =>
      _pageProgress.values.where((p) => p.stage == PageMasteryStage.mastered).length;
  double get overallCompletionRatio => (memorizedPagesCount / 604.0).clamp(0.0, 1.0);
  int get currentStreak => PlanScheduler.calculateStreak(_dailyLogs);

  DateTime? get estimatedKhatmDate => PlanScheduler.estimateKhatmDate(
        plan: _plan,
        progressMap: _pageProgress,
      );

  DailyCompletionRecord get todayLog {
    final key = PlanScheduler.todayKey();
    return _dailyLogs[key] ?? DailyCompletionRecord(dateKey: key, completedTaskIds: {});
  }

  List<DailyWirdTask> get todayWirdTasks {
    if (!_initialized) return const [];
    return PlanScheduler.buildDailyWird(
      plan: _plan,
      progressMap: _pageProgress,
      completedTodayIds: todayLog.completedTaskIds,
      quran: quran,
    );
  }

  PageProgress progressForPage(int page) =>
      _pageProgress[page] ?? PageProgress(page: page);

  Map<int, Set<int>> mistakesByAyahOnPage(int page) {
    final map = <int, Set<int>>{};
    for (final m in _mistakes) {
      if (!m.resolved && m.page == page) {
        (map[m.globalAyahId] ??= <int>{}).add(m.wordIndex);
      }
    }
    return map;
  }

  Future<void> initialize() async {
    try {
      await quran.ensureLoaded();
      final prefs = await SharedPreferences.getInstance();
      _mushafTheme = MushafVisualTheme.values[
          (prefs.getInt('mushaf_theme') ?? 0).clamp(0, MushafVisualTheme.values.length - 1)];
      _appDarkMode = prefs.getBool('app_dark_mode') ?? false;
      _mushafFontSize = prefs.getDouble('mushaf_font_size') ?? 24.0;
      _showTajweedColors = prefs.getBool('show_tajweed') ?? true;
      _showVisualAnchors = prefs.getBool('show_anchors') ?? true;
      _showSemanticChunks = prefs.getBool('show_chunks') ?? true;
      _showMutashabihatBadges = prefs.getBool('show_mutashabihat') ?? true;
      _showPageBridge = prefs.getBool('show_bridge') ?? true;
      _showVisualImagery = prefs.getBool('show_imagery') ?? true;
      _cardViewMode = prefs.getBool('card_view_mode') ?? false;
      _currentMushafPage = (prefs.getInt('last_mushaf_page') ?? 1).clamp(1, 604);
      _practiceTargetPage = _currentMushafPage;
      _selectedReciterId = prefs.getString('reciter_id') ?? 'hassan_saleh';
      _geminiApiKey = prefs.getString('gemini_api_key') ?? '';

      await _reloadFromDb();
      _initialized = true;
    } catch (e) {
      _initError = e.toString();
    }
    notifyListeners();
  }

  Future<void> _reloadFromDb() async {
    _plan = await db.loadPlan();
    _pageProgress = await db.loadAllPageProgress();
    _mistakes = await db.loadMistakes();
    _pageNotes = await db.loadAllPageNotes();
    _dailyLogs = await db.loadDailyLogs();
    _bookmarks = await db.loadBookmarks();
  }

  void setNavIndex(int index) {
    _selectedNavIndex = index;
    notifyListeners();
  }

  void openMushafPage(int page, {bool? cardMode}) {
    _currentMushafPage = page.clamp(1, 604);
    if (cardMode != null) _cardViewMode = cardMode;
    _selectedNavIndex = 1;
    _savePrefInt('last_mushaf_page', _currentMushafPage);
    notifyListeners();
  }

  void openPracticeForPage(int page, {int initialTab = 0}) {
    _practiceTargetPage = page.clamp(1, 604);
    _practiceInitialTab = initialTab;
    _selectedNavIndex = 2;
    notifyListeners();
  }

  void setCurrentMushafPage(int page) {
    final p = page.clamp(1, 604);
    if (_currentMushafPage == p) return;
    _currentMushafPage = p;
    _practiceTargetPage = p;
    _savePrefInt('last_mushaf_page', p);
    notifyListeners();
  }

  void setMushafTheme(MushafVisualTheme theme) {
    _mushafTheme = theme;
    _appDarkMode = theme == MushafVisualTheme.nightDark;
    _savePrefInt('mushaf_theme', theme.index);
    _savePrefBool('app_dark_mode', _appDarkMode);
    notifyListeners();
  }

  void setAppDarkMode(bool dark) {
    _appDarkMode = dark;
    if (dark) {
      _mushafTheme = MushafVisualTheme.nightDark;
      _savePrefInt('mushaf_theme', _mushafTheme.index);
    } else if (_mushafTheme == MushafVisualTheme.nightDark) {
      _mushafTheme = MushafVisualTheme.parchment;
      _savePrefInt('mushaf_theme', _mushafTheme.index);
    }
    _savePrefBool('app_dark_mode', dark);
    notifyListeners();
  }

  void setMushafFontSize(double size) {
    _mushafFontSize = size.clamp(18.0, 36.0);
    _savePrefDouble('mushaf_font_size', _mushafFontSize);
    notifyListeners();
  }

  void toggleTajweedColors() {
    _showTajweedColors = !_showTajweedColors;
    _savePrefBool('show_tajweed', _showTajweedColors);
    notifyListeners();
  }

  void toggleVisualAnchors() {
    _showVisualAnchors = !_showVisualAnchors;
    _savePrefBool('show_anchors', _showVisualAnchors);
    notifyListeners();
  }

  void toggleSemanticChunks() {
    _showSemanticChunks = !_showSemanticChunks;
    _savePrefBool('show_chunks', _showSemanticChunks);
    notifyListeners();
  }

  void toggleMutashabihatBadges() {
    _showMutashabihatBadges = !_showMutashabihatBadges;
    _savePrefBool('show_mutashabihat', _showMutashabihatBadges);
    notifyListeners();
  }

  void togglePageBridge() {
    _showPageBridge = !_showPageBridge;
    _savePrefBool('show_bridge', _showPageBridge);
    notifyListeners();
  }

  void toggleVisualImagery() {
    _showVisualImagery = !_showVisualImagery;
    _savePrefBool('show_imagery', _showVisualImagery);
    notifyListeners();
  }

  void toggleCardViewMode() {
    _cardViewMode = !_cardViewMode;
    _savePrefBool('card_view_mode', _cardViewMode);
    notifyListeners();
  }

  void setHidingMode(HidingMode mode) {
    _hidingMode = mode;
    notifyListeners();
  }

  Future<void> setReciter(String reciterId) async {
    _selectedReciterId = reciterId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('reciter_id', reciterId);
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_api_key', _geminiApiKey);
    notifyListeners();
  }

  Future<void> updatePlan(HifzPlan newPlan) async {
    _plan = newPlan;
    await db.savePlan(newPlan);
    notifyListeners();
  }

  /// Marks pages as pre-memorized (e.g. user already memorized Juz 30 or Al-Baqarah!).
  Future<void> markPreMemorizedPages(List<int> pages, {double initialMastery = 82.0}) async {
    final now = DateTime.now();
    final batch = <PageProgress>[];
    for (final p in pages) {
      final existing = _pageProgress[p];
      final updated = (existing ?? PageProgress(page: p)).copyWith(
        stage: initialMastery >= 88
            ? PageMasteryStage.mastered
            : (initialMastery >= 70 ? PageMasteryStage.farReview : PageMasteryStage.nearReview),
        masteryScore: initialMastery,
        stabilityDays: initialMastery >= 85 ? 10.0 : 4.0,
        memorizedAt: existing?.memorizedAt ?? now.subtract(const Duration(days: 15)),
        lastReviewedAt: now.subtract(const Duration(days: 3)),
        nextReviewAt: now.add(Duration(days: initialMastery >= 85 ? 4 : 1)),
      );
      _pageProgress[p] = updated;
      batch.add(updated);
    }
    await db.upsertBatchPageProgress(batch);
    notifyListeners();
  }

  Future<void> clearPageMemorization(List<int> pages) async {
    final batch = <PageProgress>[];
    for (final p in pages) {
      final reset = PageProgress(page: p);
      _pageProgress[p] = reset;
      batch.add(reset);
    }
    await db.upsertBatchPageProgress(batch);
    notifyListeners();
  }

  /// Records a completed review / recitation / sard session for a page and updates FSRS schedule!
  Future<void> recordPageEvaluation({
    required int page,
    required int rating, // 1=ضعيف 2=بصعوبة 3=جيد 4=متقن
    double? accuracyPercent,
    int addedMistakes = 0,
    int addedSard = 0,
    bool isNewMemorization = false,
  }) async {
    final current = progressForPage(page);
    final updated = PlanScheduler.applyFsrsReview(
      current: current,
      rating: rating,
      measuredAccuracy: accuracyPercent,
      addedMistakes: addedMistakes,
      addedSard: addedSard,
    );
    _pageProgress[page] = updated;
    await db.upsertPageProgress(updated);

    // Update today's log stats
    final key = PlanScheduler.todayKey();
    final log = todayLog;
    final newLog = DailyCompletionRecord(
      dateKey: key,
      completedTaskIds: log.completedTaskIds,
      minutesStudied: log.minutesStudied + 8,
      pagesReviewed: log.pagesReviewed + (isNewMemorization ? 0 : 1),
      newPagesDone: log.newPagesDone + (isNewMemorization ? 1 : 0),
    );
    _dailyLogs[key] = newLog;
    await db.saveDailyLog(newLog);
    notifyListeners();
  }

  /// Marks a daily Wird task completed (and advances FSRS on its pages if appropriate!).
  Future<void> completeWirdTask(DailyWirdTask task, {int rating = 3}) async {
    final key = PlanScheduler.todayKey();
    final log = todayLog;
    final newDone = Set<String>.from(log.completedTaskIds)..add(task.id);

    final isNew = task.kind == WirdTaskKind.newHifz;
    final isReview = task.kind == WirdTaskKind.nearReview || task.kind == WirdTaskKind.farReview;

    if (isNew || isReview) {
      final batch = <PageProgress>[];
      for (final p in task.pages) {
        final upd = PlanScheduler.applyFsrsReview(
          current: progressForPage(p),
          rating: rating,
          addedSard: isNew ? 1 : 0,
        );
        _pageProgress[p] = upd;
        batch.add(upd);
      }
      await db.upsertBatchPageProgress(batch);
    }

    final updatedLog = DailyCompletionRecord(
      dateKey: key,
      completedTaskIds: newDone,
      minutesStudied: log.minutesStudied + 12,
      pagesReviewed: log.pagesReviewed + (isReview ? task.pages.length : 0),
      newPagesDone: log.newPagesDone + (isNew ? task.pages.length : 0),
    );
    _dailyLogs[key] = updatedLog;
    await db.saveDailyLog(updatedLog);
    notifyListeners();
  }

  Future<void> applyGentleReschedule() async {
    final updated = PlanScheduler.buildGentleReschedule(_pageProgress);
    for (final p in updated) {
      _pageProgress[p.page] = p;
    }
    await db.upsertBatchPageProgress(updated);
    notifyListeners();
  }

  Future<void> logWordMistake({
    required Ayah ayah,
    required int wordIndex,
    required String wordText,
    required MistakeType type,
    String note = '',
  }) async {
    await db.logMistake(
      globalAyahId: ayah.globalId,
      page: ayah.page,
      wordIndex: wordIndex,
      wordText: wordText,
      type: type,
      note: note,
    );
    // Slightly bump page mistake count so FSRS prioritizes it!
    final cur = progressForPage(ayah.page);
    if (cur.isMemorized) {
      final upd = cur.copyWith(
        mistakeCount: cur.mistakeCount + 1,
        masteryScore: (cur.masteryScore - 4).clamp(20.0, 100.0),
      );
      _pageProgress[ayah.page] = upd;
      await db.upsertPageProgress(upd);
    }
    _mistakes = await db.loadMistakes();
    notifyListeners();
  }

  Future<void> resolveMistake(int id) async {
    await db.resolveMistake(id);
    _mistakes = await db.loadMistakes();
    notifyListeners();
  }

  Future<void> savePageNote(int page, {required String mentalLink, required String bridgeNote}) async {
    final note = PageAnchorNote(
      page: page,
      mentalLink: mentalLink.trim(),
      pageBridgeNote: bridgeNote.trim(),
      updatedAt: DateTime.now(),
    );
    _pageNotes[page] = note;
    await db.savePageNote(note);
    notifyListeners();
  }

  Future<void> toggleBookmark(int page) async {
    await db.toggleBookmark(page, quran.pageHeaderTitle(page));
    _bookmarks = await db.loadBookmarks();
    notifyListeners();
  }

  Future<String> exportBackup() => db.exportFullBackupJson();

  Future<void> importBackup(String jsonStr) async {
    await db.importFullBackupJson(jsonStr);
    await _reloadFromDb();
    notifyListeners();
  }

  Future<void> _savePrefInt(String k, int v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(k, v);
  }

  Future<void> _savePrefBool(String k, bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(k, v);
  }

  Future<void> _savePrefDouble(String k, double v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(k, v);
  }

  @override
  void dispose() {
    audio.dispose();
    super.dispose();
  }
}
