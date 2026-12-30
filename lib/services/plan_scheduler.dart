import 'dart:math';
import '../models/hifz_models.dart';
import 'quran_repository.dart';

/// Multi-track Hifz Plan & FSRS Spaced Repetition Engine.
/// Supports:
/// - Parallel memorization tracks (e.g., Surah Al-Baqarah + Surah Yunus in ONE plan!)
/// - Near Review (الربط — latest N memorized pages across all tracks)
/// - Far Review (التعاهد — FSRS priority queue weighting overdue + mistakes + weak mastery)
/// - Five Fortresses Preparation (التحضير القبلي والليلي)
/// - Amal Thabet Bedtime Pillow Recall (الاستدعاء قبل النوم)
/// - Al-Shaimaa Al-Gendy Cumulative Sard & Old Hifz Recovery
class PlanScheduler {
  static String todayKey([DateTime? dt]) {
    final d = dt ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// Generates today's complete, flexible daily Wird across all active tracks.
  static List<DailyWirdTask> buildDailyWird({
    required HifzPlan plan,
    required Map<int, PageProgress> progressMap,
    required Set<String> completedTodayIds,
    required QuranRepository quran,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final isStudyDay = plan.activeWeekdays.contains(today.weekday);
    final tasks = <DailyWirdTask>[];

    // All memorized pages sorted by most recently memorized (for Near vs Far split)
    final memorized = progressMap.values.where((p) => p.isMemorized).toList()
      ..sort((a, b) {
        final da = a.memorizedAt ?? DateTime(2000);
        final db = b.memorizedAt ?? DateTime(2000);
        return db.compareTo(da);
      });

    // 1. New Memorization per Active Track (unless Khatim-only, frozen, or rest day)
    final allTodayNewPages = <int>[];
    if (plan.methodology != PlanMethodology.khatimMastery &&
        !plan.freezeNewMemorization &&
        isStudyDay) {
      final activeTracks = plan.tracks.where((t) => t.active).toList();
      for (final track in activeTracks) {
        final nextPages = _nextUnmemorizedPagesForTrack(
          track: track,
          progressMap: progressMap,
          count: max(1, track.dailyPages.ceil()),
        );
        if (nextPages.isNotEmpty) {
          allTodayNewPages.addAll(nextPages);
          final pageLabel = nextPages.length == 1
              ? 'صفحة ${nextPages.first} (${quran.pageHeaderTitle(nextPages.first)})'
              : 'صفحات ${nextPages.first}–${nextPages.last}';
          final portionLabel = track.dailyPages < 1.0
              ? ' (${(track.dailyPages * 100).round()}% من الصفحة)'
              : '';
          final taskId = 'new_${track.id}';
          tasks.add(DailyWirdTask(
            id: taskId,
            kind: WirdTaskKind.newHifz,
            title: 'الحفظ الجديد — ${track.name}',
            subtitle: '$pageLabel$portionLabel • سرد مستهدف ${plan.dailySardTarget} مرات',
            pages: nextPages,
            completed: completedTodayIds.contains(taskId),
          ));
        }
      }
    }

    // 2. Near Review (مراجعة القريب / الربط — latest N memorized pages across ALL tracks!)
    final nearPages = memorized
        .take(plan.nearReviewWindowPages)
        .map((e) => e.page)
        .toList();
    if (nearPages.isNotEmpty) {
      final preview = nearPages.length <= 4
          ? nearPages.join('، ')
          : '${nearPages.first}، ${nearPages[1]} ... (${nearPages.length} صفحة)';
      tasks.add(DailyWirdTask(
        id: 'near_review',
        kind: WirdTaskKind.nearReview,
        title: 'مراجعة القريب (الربط اليومي)',
        subtitle: 'ربط آخر ${nearPages.length} صفحات محفوظة: ص $preview',
        pages: nearPages,
        completed: completedTodayIds.contains('near_review'),
      ));
    }

    // 3. Far Review (مراجعة البعيد / التعاهد الذكي — FSRS + Mistakes + Overdue priority!)
    final nearSet = nearPages.toSet();
    final farCandidates = memorized.where((p) => !nearSet.contains(p.page)).toList();

    // In Old Hifz Recovery or Khatim mode, include ALL memorized pages if farCandidates is empty
    final pool = farCandidates.isNotEmpty
        ? farCandidates
        : (plan.methodology == PlanMethodology.khatimMastery ||
                plan.methodology == PlanMethodology.oldHifzRecovery)
            ? memorized
            : <PageProgress>[];

    if (pool.isNotEmpty) {
      pool.sort((a, b) => _fsrsUrgencyScore(b, today).compareTo(_fsrsUrgencyScore(a, today)));
      // Calculate dynamic daily far review quota based on cycleDays OR configured farReviewPagesPerDay
      final cycleQuota = (pool.length / max(1, plan.farReviewCycleDays)).ceil();
      final quota = max(plan.farReviewPagesPerDay, cycleQuota).clamp(1, pool.length);
      final dueFar = pool.take(quota).map((e) => e.page).toList()..sort();

      final weakCount = pool.take(quota).where((p) => p.masteryScore < 70 || p.mistakeCount > 0).length;
      final weakHint = weakCount > 0 ? ' (تتضمن $weakCount صفحات تحتاج تقوية)' : '';
      tasks.add(DailyWirdTask(
        id: 'far_review',
        kind: WirdTaskKind.farReview,
        title: 'مراجعة البعيد (التعاهد الذكي FSRS)',
        subtitle: '${dueFar.length} صفحة مُرتبة حسب الأولوية والأخطاء$weakHint',
        pages: dueFar,
        completed: completedTodayIds.contains('far_review'),
      ));
    }

    // 4. Five Fortresses Preparation (التحضير القبلي والليلي للغد)
    if (plan.includePreparation &&
        plan.methodology != PlanMethodology.khatimMastery &&
        !plan.freezeNewMemorization) {
      final tomorrowPages = <int>[];
      for (final track in plan.tracks.where((t) => t.active)) {
        final next = _nextUnmemorizedPagesForTrack(
          track: track,
          progressMap: progressMap,
          count: max(1, track.dailyPages.ceil()) + 1,
        );
        if (next.length > max(1, track.dailyPages.ceil())) {
          tomorrowPages.add(next.last);
        } else if (next.isNotEmpty) {
          final after = track.isReverse ? next.last - 1 : next.last + 1;
          if (after >= 1 && after <= 604) tomorrowPages.add(after);
        }
      }
      if (tomorrowPages.isNotEmpty) {
        tasks.add(DailyWirdTask(
          id: 'preparation',
          kind: WirdTaskKind.preparation,
          title: 'حصن التحضير (قراءة واستماع لصفحة الغد)',
          subtitle: 'قراءة بالتدبر + استماع 3 مرات لصفحة ${tomorrowPages.join(' و ')} قبل النوم',
          pages: tomorrowPages,
          completed: completedTodayIds.contains('preparation'),
        ));
      }
    }

    // 5. Amal Thabet Bedtime Recall (الاستدعاء الذهني على الوسادة قبل النوم)
    if (plan.includeBedtimeRecall && (allTodayNewPages.isNotEmpty || nearPages.isNotEmpty)) {
      final recallPages = allTodayNewPages.isNotEmpty ? allTodayNewPages : nearPages.take(2).toList();
      tasks.add(DailyWirdTask(
        id: 'bedtime_recall',
        kind: WirdTaskKind.bedtimeRecall,
        title: 'استدعاء الوسادة قبل النوم (تثبيت أمل ثابت)',
        subtitle: 'استرجاع ذهني صامت لصفحة ${recallPages.join('، ')} قبل النوم لترسيخها في الذاكرة طويلة المدى',
        pages: recallPages,
        completed: completedTodayIds.contains('bedtime_recall'),
      ));
    }

    // 6. Auditory Listening Wird (ورد الاستماع اليومي)
    final listenPages = allTodayNewPages.isNotEmpty
        ? allTodayNewPages
        : (nearPages.isNotEmpty ? nearPages.take(3).toList() : [1]);
    tasks.add(DailyWirdTask(
      id: 'listening_wird',
      kind: WirdTaskKind.listeningWird,
      title: 'ورد الاستماع والتلقين السماعي',
      subtitle: 'الاستماع المركز بصوت شيخك المفضّل مع تتبّع المصحف البصري',
      pages: listenPages,
      completed: completedTodayIds.contains('listening_wird'),
    ));

    return tasks;
  }

  static List<int> _nextUnmemorizedPagesForTrack({
    required HifzTrack track,
    required Map<int, PageProgress> progressMap,
    required int count,
  }) {
    final ordered = track.allPagesInOrder();
    // Start scanning from currentPage index
    int startIdx = ordered.indexOf(track.currentPage);
    if (startIdx < 0) startIdx = 0;

    final result = <int>[];
    for (int i = startIdx; i < ordered.length && result.length < count; i++) {
      final p = ordered[i];
      if (!(progressMap[p]?.isMemorized ?? false)) {
        result.add(p);
      }
    }
    // Wrap check if earlier pages in track remain unmemorized
    if (result.length < count) {
      for (int i = 0; i < startIdx && result.length < count; i++) {
        final p = ordered[i];
        if (!(progressMap[p]?.isMemorized ?? false)) {
          result.add(p);
        }
      }
    }
    return result;
  }

  /// Computes FSRS review urgency score: higher = needs review SOONER!
  static double _fsrsUrgencyScore(PageProgress p, DateTime now) {
    final last = p.lastReviewedAt ?? p.memorizedAt ?? now.subtract(const Duration(days: 7));
    final elapsedDays = max(0.0, now.difference(last).inHours / 24.0);
    // Retrievability R(t) = exp(-t / S)
    final stability = max(0.8, p.stabilityDays);
    final retrievability = exp(-elapsedDays / stability);
    final overdueFactor = (1.0 - retrievability) * 100.0;
    final weaknessBonus = (100.0 - p.masteryScore) * 0.65;
    final mistakeBonus = min(40.0, p.mistakeCount * 8.0);
    return overdueFactor + weaknessBonus + mistakeBonus;
  }

  /// Updates a page's FSRS stability, difficulty, mastery score, and next review date
  /// after a memorization, recitation, quiz, or review session!
  /// [rating]: 1 = ضعيف/نسيان (Again), 2 = بصعوبة (Hard), 3 = جيد (Good), 4 = متقن راسخ (Easy/Mastered)
  static PageProgress applyFsrsReview({
    required PageProgress current,
    required int rating,
    double? measuredAccuracy, // optional 0..100 from AI/typing/quiz
    int addedMistakes = 0,
    int addedSard = 0,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final clampedRating = rating.clamp(1, 4);

    double stability = current.stabilityDays;
    double difficulty = current.difficulty;
    double mastery = current.masteryScore;

    switch (clampedRating) {
      case 1: // نسيان — يرجع للمراجعة القريبة سريعاً (بعد يوم واحد)
        stability = max(1.0, stability * 0.35);
        difficulty = min(10.0, difficulty + 1.4);
        mastery = max(25.0, mastery - 18.0);
        break;
      case 2: // بصعوبة — مراجعة قريبة (بعد يومين)
        stability = max(1.5, stability * 1.15);
        difficulty = min(10.0, difficulty + 0.5);
        mastery = max(55.0, (mastery + 62.0) / 2.0);
        break;
      case 3: // جيد — تكرار متباعد قياسي (3 -> 7 -> 14 -> 28 يوم — منهج عفاف مرعي و FSRS)
        stability = current.reviewCount == 0
            ? 3.0
            : min(45.0, stability * (2.1 - difficulty * 0.06));
        difficulty = max(1.0, difficulty - 0.3);
        mastery = min(94.0, max(78.0, mastery * 0.4 + 88.0 * 0.6));
        break;
      case 4: // متقن كالفاتحة
        stability = current.reviewCount == 0
            ? 5.0
            : min(60.0, stability * (2.6 - difficulty * 0.05));
        difficulty = max(1.0, difficulty - 0.7);
        mastery = min(100.0, max(92.0, mastery * 0.3 + 100.0 * 0.7));
        break;
    }

    if (measuredAccuracy != null) {
      mastery = (mastery * 0.5 + measuredAccuracy * 0.5).clamp(0.0, 100.0);
    }

    final newReviewCount = current.reviewCount + 1;
    final newSard = current.sardCount + addedSard;
    final newMistakes = max(0, current.mistakeCount + addedMistakes - (clampedRating == 4 ? 1 : 0));

    PageMasteryStage nextStage;
    if (mastery >= 90 && newReviewCount >= 3 && newMistakes == 0) {
      nextStage = PageMasteryStage.mastered;
    } else if (newReviewCount >= 2 && stability >= 4.0) {
      nextStage = PageMasteryStage.farReview;
    } else if (current.isMemorized || clampedRating >= 2) {
      nextStage = PageMasteryStage.nearReview;
    } else {
      nextStage = PageMasteryStage.learning;
    }

    final nextDays = stability.round().clamp(1, 45);
    return current.copyWith(
      stage: nextStage,
      masteryScore: mastery,
      stabilityDays: stability,
      difficulty: difficulty,
      reviewCount: newReviewCount,
      sardCount: newSard,
      mistakeCount: newMistakes,
      memorizedAt: current.memorizedAt ?? t,
      lastReviewedAt: t,
      nextReviewAt: t.add(Duration(days: nextDays)),
    );
  }

  /// Smart Anti-Burnout Reschedule: gently redistributes overdue pages across the next 5 days
  /// so a missed week never creates an overwhelming wall of overdue pages!
  static List<PageProgress> buildGentleReschedule(
    Map<int, PageProgress> progressMap, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final overdue = progressMap.values
        .where((p) => p.isMemorized && p.nextReviewAt != null && p.nextReviewAt!.isBefore(t))
        .toList()
      ..sort((a, b) => a.masteryScore.compareTo(b.masteryScore)); // Weakest first!

    final updated = <PageProgress>[];
    for (int i = 0; i < overdue.length; i++) {
      final spreadDay = (i ~/ max(1, (overdue.length / 5).ceil())).clamp(0, 5);
      updated.add(overdue[i].copyWith(
        nextReviewAt: t.add(Duration(days: spreadDay)),
      ));
    }
    return updated;
  }

  /// Estimates expected full-Quran Khatm completion date given remaining pages & weekly pace.
  static DateTime? estimateKhatmDate({
    required HifzPlan plan,
    required Map<int, PageProgress> progressMap,
    DateTime? now,
  }) {
    final memorizedCount = progressMap.values.where((p) => p.isMemorized).length;
    final remaining = max(0, 604 - memorizedCount);
    if (remaining == 0) return now ?? DateTime.now();
    final dailyRate = plan.effectiveDailyNewPages;
    if (dailyRate <= 0 || plan.activeWeekdays.isEmpty || plan.freezeNewMemorization) {
      return null;
    }
    final studyDaysNeeded = (remaining / dailyRate).ceil();
    final calendarDays = (studyDaysNeeded * 7 / plan.activeWeekdays.length).ceil();
    return (now ?? DateTime.now()).add(Duration(days: calendarDays));
  }

  /// Calculates consecutive study streak days from daily logs.
  static int calculateStreak(Map<String, DailyCompletionRecord> logs, {DateTime? now}) {
    final today = now ?? DateTime.now();
    int streak = 0;
    for (int offset = 0; offset < 3650; offset++) {
      final day = today.subtract(Duration(days: offset));
      final rec = logs[todayKey(day)];
      if (rec != null && rec.completedTaskIds.isNotEmpty) {
        streak++;
      } else if (offset == 0) {
        // Still allow streak from yesterday if today hasn't finished yet
        continue;
      } else {
        break;
      }
    }
    return streak;
  }
}
