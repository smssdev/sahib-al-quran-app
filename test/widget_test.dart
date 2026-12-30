import 'package:flutter_test/flutter_test.dart';
import 'package:sahib_al_quran/models/hifz_models.dart';
import 'package:sahib_al_quran/models/quran_models.dart';
import 'package:sahib_al_quran/services/arabic_matcher.dart';
import 'package:sahib_al_quran/services/plan_scheduler.dart';
import 'package:sahib_al_quran/services/quran_repository.dart';
import 'package:sahib_al_quran/services/tajweed_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TajweedEngine', () {
    test('parses AlQuran.cloud tajweed tags and normalizes U+0672', () {
      const sample = 'بِسْمِ [h:1[ٱ]للَّهِ [h:2[ٱ][l[ل]رَّحْمَ[n[َٲ]نِ [h:3[ٱ][l[ل]رَّح[p[ِي]مِ';
      final segs = TajweedEngine.parse(sample);
      expect(segs.any((s) => s.ruleCode == 'h'), isTrue);
      expect(segs.any((s) => s.ruleCode == 'n'), isTrue);
      expect(segs.any((s) => s.ruleCode == 'p'), isTrue);
      expect(segs.map((s) => s.text).join(), isNot(contains('\u0672')));
      final rules = TajweedEngine.extractRulesInAyah(sample);
      expect(rules.length, greaterThanOrEqualTo(3));
    });
  });

  group('ArabicMatcher', () {
    test('aligns live spoken recitation accurately and detects skipped words', () {
      const display = ['قُلْ', 'هُوَ', 'ٱللَّهُ', 'أَحَدٌ'];
      const norm = ['قل', 'هو', 'الله', 'احد'];

      final perfect = ArabicMatcher.evaluateSequence(
        expectedDisplayWords: display,
        expectedNormalizedWords: norm,
        spokenOrTypedRaw: 'قل هو الله احد',
        isFinal: true,
      );
      expect(perfect.accuracyPercent, greaterThanOrEqualTo(99.0));
      expect(perfect.missedCount, 0);

      final skipped = ArabicMatcher.evaluateSequence(
        expectedDisplayWords: display,
        expectedNormalizedWords: norm,
        spokenOrTypedRaw: 'قل الله احد',
        isFinal: true,
      );
      expect(skipped.words[0].status, WordMatchStatus.correct);
      expect(skipped.words[1].status, WordMatchStatus.missed);
      expect(skipped.words[2].status, WordMatchStatus.correct);
      expect(skipped.words[3].status, WordMatchStatus.correct);
    });

    test('diffs Mutashabihat verses accurately', () {
      final diff = ArabicMatcher.diffMutashabihat(
        ['إِنَّ', 'ٱلَّذِينَ', 'ءَامَنُوا۟', 'وَعَمِلُوا۟', 'ٱلصَّٰلِحَٰتِ', 'يَهْدِيهِمْ', 'رَبُّهُم'],
        ['إِنَّ', 'ٱلَّذِينَ', 'ءَامَنُوا۟', 'وَعَمِلُوا۟', 'ٱلصَّٰلِحَٰتِ', 'وَأَخْبَتُوٓا۟', 'إِلَىٰ', 'رَبِّهِمْ'],
      );
      expect(diff.diffInA, isNotEmpty);
      expect(diff.diffInB, isNotEmpty);
    });
  });

  group('Multi-Track PlanScheduler & FSRS', () {
    test('supports parallel Al-Baqarah + Yunus tracks in one unified plan with Near/Far review', () async {
      final repo = QuranRepository();
      await repo.ensureLoaded();
      expect(repo.surahs.length, 114);
      expect(repo.allAyahs.length, 6236);
      expect(repo.ayahsByPage.length, 604);

      final plan = HifzPlan(
        title: 'خطة مزدوجة: البقرة + يونس',
        methodology: PlanMethodology.fiveFortresses,
        direction: PlanDirection.fromBaqarah,
        dailyNewPages: 1.0,
        nearReviewWindowPages: 5,
        farReviewPagesPerDay: 5,
        farReviewCycleDays: 14,
        activeWeekdays: const [1, 2, 3, 4, 5, 6, 7],
        startDate: DateTime(2026, 12, 1),
        currentCursorPage: 2,
        tracks: const [
          HifzTrack(id: 'baqarah', name: 'سورة البقرة', startPage: 2, endPage: 49, currentPage: 2, dailyPages: 0.5),
          HifzTrack(id: 'yunus', name: 'سورة يونس', startPage: 208, endPage: 221, currentPage: 208, dailyPages: 0.5),
        ],
      );

      // Simulate 10 already memorized pages so Near & Far reviews trigger
      final now = DateTime(2026, 12, 30);
      final progress = <int, PageProgress>{};
      for (int p = 582; p <= 591; p++) {
        progress[p] = PageProgress(
          page: p,
          stage: PageMasteryStage.farReview,
          masteryScore: p == 585 ? 50 : 85,
          stabilityDays: 3,
          memorizedAt: now.subtract(Duration(days: 600 - p)),
          lastReviewedAt: now.subtract(const Duration(days: 5)),
          nextReviewAt: now.subtract(const Duration(days: 1)),
        );
      }

      final tasks = PlanScheduler.buildDailyWird(
        plan: plan,
        progressMap: progress,
        completedTodayIds: {},
        quran: repo,
        now: now,
      );

      final newTasks = tasks.where((t) => t.kind == WirdTaskKind.newHifz).toList();
      expect(newTasks.length, 2);
      expect(newTasks[0].pages, contains(2));
      expect(newTasks[1].pages, contains(208));
      expect(tasks.any((t) => t.kind == WirdTaskKind.nearReview), isTrue);
      expect(tasks.any((t) => t.kind == WirdTaskKind.farReview), isTrue);
      expect(tasks.any((t) => t.kind == WirdTaskKind.preparation), isTrue);
      expect(tasks.any((t) => t.kind == WirdTaskKind.bedtimeRecall), isTrue);

      // FSRS update check
      final updated = PlanScheduler.applyFsrsReview(
        current: progress[585]!,
        rating: 4,
        measuredAccuracy: 96,
        addedSard: 3,
        now: now,
      );
      expect(updated.masteryScore, greaterThan(progress[585]!.masteryScore));
      expect(updated.stabilityDays, greaterThan(progress[585]!.stabilityDays));
    });

    test('includes user requested reciters Hassan Saleh, Yasser Al-Dosari, Nasser Al-Qatami', () {
      final ids = ReciterInfo.catalog.map((r) => r.id).toList();
      expect(ids.sublist(0, 3), ['hassan_saleh', 'yasser_dosari', 'nasser_qatami']);
      expect(ids, containsAll(['haitham_dukhain', 'khalifa_tunaiji']));
    });
  });
}
