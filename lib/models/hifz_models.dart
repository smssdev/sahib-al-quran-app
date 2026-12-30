enum PlanMethodology {
  fiveFortresses, // منهجية الحصون الخمسة (قراءة/استماع + تحضير + جديد + قريب 20 صفحة + بعيد)
  balancedNearFar,// خطة التوازن المرنة (جديد + ربط قريب + تعاهد بعيد)
  cumulativeSard, // التثبيت التراكمي والسرد (منهج د. الشيماء الجندي)
  oldHifzRecovery,// استرجاع المحفوظ القديم وتقويته مع الجديد
  khatimMastery,  // خطة الحافظ الخاتم (تعاهد وتثبيت ومتشابهات فقط)
}

enum PlanDirection {
  fromBaqarah, // من الفاتحة والبقرة حتى الناس (صفحة 1 -> 604)
  fromNas,     // من جزء عمّ والناس صعوداً (صفحة 604 -> 1)
  customOrder, // ترتيب مخصص يختاره المستخدم
}

enum PageMasteryStage {
  unmemorized, // لم يُحفظ بعد
  learning,    // قيد الحفظ الجديد
  nearReview,  // في دائرة مراجعة القريب (الربط)
  farReview,   // في دائرة مراجعة البعيد (التعاهد)
  mastered,    // راسخ متقن
}

class HifzTrack {
  final String id;
  final String name;
  final int startPage; // 1..604
  final int endPage;   // 1..604 (can be < startPage when going backwards from Nas)
  final int currentPage;
  final double dailyPages; // e.g. 0.5, 1.0, 2.0
  final bool active;

  const HifzTrack({
    required this.id,
    required this.name,
    required this.startPage,
    required this.endPage,
    required this.currentPage,
    this.dailyPages = 1.0,
    this.active = true,
  });

  bool get isReverse => startPage > endPage;

  int get totalPages => (endPage - startPage).abs() + 1;

  List<int> allPagesInOrder() {
    if (!isReverse) {
      return List<int>.generate(endPage - startPage + 1, (i) => startPage + i);
    }
    return List<int>.generate(startPage - endPage + 1, (i) => startPage - i);
  }

  HifzTrack copyWith({
    String? name,
    int? startPage,
    int? endPage,
    int? currentPage,
    double? dailyPages,
    bool? active,
  }) =>
      HifzTrack(
        id: id,
        name: name ?? this.name,
        startPage: startPage ?? this.startPage,
        endPage: endPage ?? this.endPage,
        currentPage: currentPage ?? this.currentPage,
        dailyPages: dailyPages ?? this.dailyPages,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sp': startPage,
        'ep': endPage,
        'cp': currentPage,
        'dp': dailyPages,
        'ac': active ? 1 : 0,
      };

  factory HifzTrack.fromJson(Map<String, dynamic> j) => HifzTrack(
        id: j['id'] as String? ?? 'track_1',
        name: j['name'] as String? ?? 'المسار الرئيسي',
        startPage: (j['sp'] as num? ?? 1).toInt().clamp(1, 604),
        endPage: (j['ep'] as num? ?? 604).toInt().clamp(1, 604),
        currentPage: (j['cp'] as num? ?? 1).toInt().clamp(1, 604),
        dailyPages: (j['dp'] as num? ?? 1.0).toDouble(),
        active: (j['ac'] as num? ?? 1) == 1,
      );
}

class HifzPlan {
  final int id;
  final String title;
  final PlanMethodology methodology;
  final PlanDirection direction;
  final double dailyNewPages; // Fallback / total daily new pages across tracks
  final int nearReviewWindowPages; // e.g. 5, 7, 10, 20 pages
  final int farReviewPagesPerDay; // e.g. 5, 10, 20 pages
  final int farReviewCycleDays; // e.g. 7, 14, 30 days
  final List<int> activeWeekdays; // 1=Mon..7=Sun (6=Sat, 7=Sun, 5=Fri)
  final bool freezeNewMemorization; // تجميد الجديد مؤقتاً للتركيز على المراجعة
  final bool includePreparation; // التحضير الليلي والقبلي (الحصون الخمسة)
  final bool includeBedtimeRecall; // الاستدعاء على الوسادة قبل النوم (أمل ثابت)
  final int dailySardTarget; // عدد مرات السرد التراكمي المستهدف (الشيماء الجندي)
  final DateTime startDate;
  final int currentCursorPage; // Legacy primary cursor
  final List<HifzTrack> tracks; // مسارات حفظ متوازية ضمن نفس الخطة (مثلاً البقرة + يونس معاً!)

  const HifzPlan({
    this.id = 1,
    required this.title,
    required this.methodology,
    required this.direction,
    required this.dailyNewPages,
    required this.nearReviewWindowPages,
    required this.farReviewPagesPerDay,
    required this.farReviewCycleDays,
    required this.activeWeekdays,
    this.freezeNewMemorization = false,
    this.includePreparation = true,
    this.includeBedtimeRecall = true,
    this.dailySardTarget = 5,
    required this.startDate,
    required this.currentCursorPage,
    this.tracks = const [],
  });

  double get effectiveDailyNewPages {
    final activeTracks = tracks.where((t) => t.active).toList();
    if (activeTracks.isEmpty) return dailyNewPages;
    return activeTracks.fold<double>(0, (sum, t) => sum + t.dailyPages);
  }

  HifzPlan copyWith({
    String? title,
    PlanMethodology? methodology,
    PlanDirection? direction,
    double? dailyNewPages,
    int? nearReviewWindowPages,
    int? farReviewPagesPerDay,
    int? farReviewCycleDays,
    List<int>? activeWeekdays,
    bool? freezeNewMemorization,
    bool? includePreparation,
    bool? includeBedtimeRecall,
    int? dailySardTarget,
    DateTime? startDate,
    int? currentCursorPage,
    List<HifzTrack>? tracks,
  }) {
    return HifzPlan(
      id: id,
      title: title ?? this.title,
      methodology: methodology ?? this.methodology,
      direction: direction ?? this.direction,
      dailyNewPages: dailyNewPages ?? this.dailyNewPages,
      nearReviewWindowPages: nearReviewWindowPages ?? this.nearReviewWindowPages,
      farReviewPagesPerDay: farReviewPagesPerDay ?? this.farReviewPagesPerDay,
      farReviewCycleDays: farReviewCycleDays ?? this.farReviewCycleDays,
      activeWeekdays: activeWeekdays ?? this.activeWeekdays,
      freezeNewMemorization: freezeNewMemorization ?? this.freezeNewMemorization,
      includePreparation: includePreparation ?? this.includePreparation,
      includeBedtimeRecall: includeBedtimeRecall ?? this.includeBedtimeRecall,
      dailySardTarget: dailySardTarget ?? this.dailySardTarget,
      startDate: startDate ?? this.startDate,
      currentCursorPage: currentCursorPage ?? this.currentCursorPage,
      tracks: tracks ?? this.tracks,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'methodology': methodology.index,
        'direction': direction.index,
        'daily_new_pages': dailyNewPages,
        'near_window': nearReviewWindowPages,
        'far_pages_per_day': farReviewPagesPerDay,
        'far_cycle_days': farReviewCycleDays,
        'active_weekdays': activeWeekdays.join(','),
        'freeze_new': freezeNewMemorization ? 1 : 0,
        'include_prep': includePreparation ? 1 : 0,
        'include_bedtime': includeBedtimeRecall ? 1 : 0,
        'daily_sard_target': dailySardTarget,
        'start_date': startDate.toIso8601String(),
        'cursor_page': currentCursorPage,
        'tracks_json': tracks.map((t) => t.toJson()).toList(),
      };

  factory HifzPlan.fromMap(Map<String, dynamic> m, {List<HifzTrack>? parsedTracks}) => HifzPlan(
        id: m['id'] as int? ?? 1,
        title: m['title'] as String? ?? 'خطتي القرآنية',
        methodology: PlanMethodology.values[(m['methodology'] as int? ?? 0).clamp(0, PlanMethodology.values.length - 1)],
        direction: PlanDirection.values[(m['direction'] as int? ?? 0).clamp(0, PlanDirection.values.length - 1)],
        dailyNewPages: (m['daily_new_pages'] as num? ?? 1.0).toDouble(),
        nearReviewWindowPages: m['near_window'] as int? ?? 10,
        farReviewPagesPerDay: m['far_pages_per_day'] as int? ?? 10,
        farReviewCycleDays: m['far_cycle_days'] as int? ?? 14,
        activeWeekdays: (m['active_weekdays'] as String? ?? '6,7,1,2,3,4')
            .split(',')
            .where((e) => e.isNotEmpty)
            .map(int.parse)
            .toList(),
        freezeNewMemorization: (m['freeze_new'] as int? ?? 0) == 1,
        includePreparation: (m['include_prep'] as int? ?? 1) == 1,
        includeBedtimeRecall: (m['include_bedtime'] as int? ?? 1) == 1,
        dailySardTarget: m['daily_sard_target'] as int? ?? 5,
        startDate: DateTime.tryParse(m['start_date'] as String? ?? '') ?? DateTime.now(),
        currentCursorPage: m['cursor_page'] as int? ?? 1,
        tracks: parsedTracks ??
            [
              HifzTrack(
                id: 'track_main',
                name: 'المسار الرئيسي (المصحف كاملاً)',
                startPage: (m['direction'] as int? ?? 0) == 1 ? 604 : 1,
                endPage: (m['direction'] as int? ?? 0) == 1 ? 1 : 604,
                currentPage: m['cursor_page'] as int? ?? 1,
                dailyPages: (m['daily_new_pages'] as num? ?? 1.0).toDouble(),
              ),
            ],
      );

  static HifzPlan defaultPlan() => HifzPlan(
        title: 'خطة صاحب القرآن الشاملة',
        methodology: PlanMethodology.fiveFortresses,
        direction: PlanDirection.fromBaqarah,
        dailyNewPages: 1.0,
        nearReviewWindowPages: 10,
        farReviewPagesPerDay: 10,
        farReviewCycleDays: 14,
        activeWeekdays: const [6, 7, 1, 2, 3, 4], // السبت إلى الخميس، الجمعة راحة/تجميع
        startDate: DateTime.now(),
        currentCursorPage: 1,
        tracks: const [
          HifzTrack(
            id: 'track_main',
            name: 'المسار الرئيسي (من الفاتحة والبقرة)',
            startPage: 1,
            endPage: 604,
            currentPage: 1,
            dailyPages: 1.0,
          ),
        ],
      );

  static String methodologyName(PlanMethodology m) {
    switch (m) {
      case PlanMethodology.fiveFortresses:
        return 'منهجية الحصون الخمسة (الأشمل للإتقان)';
      case PlanMethodology.balancedNearFar:
        return 'خطة التوازن المرنة (جديد + قريب + بعيد)';
      case PlanMethodology.cumulativeSard:
        return 'التثبيت التراكمي والسرد (د. الشيماء الجندي)';
      case PlanMethodology.oldHifzRecovery:
        return 'استرجاع المحفوظ القديم وتثبيته';
      case PlanMethodology.khatimMastery:
        return 'خطة الخاتم المتقن (تعاهد ومتشابهات)';
    }
  }

  static String methodologyDescription(PlanMethodology m) {
    switch (m) {
      case PlanMethodology.fiveFortresses:
        return 'تجمع القراءة اليومية + التحضير القبلي والليلي + الحفظ الجديد + مراجعة القريب (الربط) + مراجعة البعيد بالتكرار المتباعد.';
      case PlanMethodology.balancedNearFar:
        return 'جدول عملي مرن يوزع يومك بين ورد الحفظ الجديد، وربط الصفحات القريبة، وتعاهد المحفوظ البعيد.';
      case PlanMethodology.cumulativeSard:
        return 'تربط المقاطع تراكمياً (١ ثم ٢ ثم ١+٢) مع عدّاد السرد الغيبي اليومي لترسيخ الصفحة دون تردد.';
      case PlanMethodology.oldHifzRecovery:
        return 'مصممة لمن حفظ أجزاءً سابقاً وتفلتت منه؛ تركز على ترميم الصفحات الضعيفة أولاً بالتكرار المتباعد.';
      case PlanMethodology.khatimMastery:
        return 'لمن أتم الحفظ ويريد جدول تعاهد ذكي يركز على المواضع الضعيفة والمتشابهات واختبارات مسبار.';
    }
  }
}

class PageProgress {
  final int page; // 1..604
  final PageMasteryStage stage;
  final double masteryScore; // 0..100
  final double stabilityDays; // FSRS stability in days
  final double difficulty; // 1..10
  final int reviewCount;
  final int sardCount; // عدد مرات السرد الغيبي
  final int mistakeCount;
  final DateTime? memorizedAt;
  final DateTime? lastReviewedAt;
  final DateTime? nextReviewAt;

  const PageProgress({
    required this.page,
    this.stage = PageMasteryStage.unmemorized,
    this.masteryScore = 0,
    this.stabilityDays = 1.0,
    this.difficulty = 5.0,
    this.reviewCount = 0,
    this.sardCount = 0,
    this.mistakeCount = 0,
    this.memorizedAt,
    this.lastReviewedAt,
    this.nextReviewAt,
  });

  bool get isMemorized => stage != PageMasteryStage.unmemorized;

  PageProgress copyWith({
    PageMasteryStage? stage,
    double? masteryScore,
    double? stabilityDays,
    double? difficulty,
    int? reviewCount,
    int? sardCount,
    int? mistakeCount,
    DateTime? memorizedAt,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
  }) =>
      PageProgress(
        page: page,
        stage: stage ?? this.stage,
        masteryScore: masteryScore ?? this.masteryScore,
        stabilityDays: stabilityDays ?? this.stabilityDays,
        difficulty: difficulty ?? this.difficulty,
        reviewCount: reviewCount ?? this.reviewCount,
        sardCount: sardCount ?? this.sardCount,
        mistakeCount: mistakeCount ?? this.mistakeCount,
        memorizedAt: memorizedAt ?? this.memorizedAt,
        lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
        nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      );

  Map<String, dynamic> toMap() => {
        'page': page,
        'stage': stage.index,
        'mastery_score': masteryScore,
        'stability_days': stabilityDays,
        'difficulty': difficulty,
        'review_count': reviewCount,
        'sard_count': sardCount,
        'mistake_count': mistakeCount,
        'memorized_at': memorizedAt?.toIso8601String(),
        'last_reviewed_at': lastReviewedAt?.toIso8601String(),
        'next_review_at': nextReviewAt?.toIso8601String(),
      };

  factory PageProgress.fromMap(Map<String, dynamic> m) => PageProgress(
        page: m['page'] as int,
        stage: PageMasteryStage.values[(m['stage'] as int? ?? 0).clamp(0, PageMasteryStage.values.length - 1)],
        masteryScore: (m['mastery_score'] as num? ?? 0).toDouble(),
        stabilityDays: (m['stability_days'] as num? ?? 1.0).toDouble(),
        difficulty: (m['difficulty'] as num? ?? 5.0).toDouble(),
        reviewCount: m['review_count'] as int? ?? 0,
        sardCount: m['sard_count'] as int? ?? 0,
        mistakeCount: m['mistake_count'] as int? ?? 0,
        memorizedAt: m['memorized_at'] != null ? DateTime.tryParse(m['memorized_at'] as String) : null,
        lastReviewedAt: m['last_reviewed_at'] != null ? DateTime.tryParse(m['last_reviewed_at'] as String) : null,
        nextReviewAt: m['next_review_at'] != null ? DateTime.tryParse(m['next_review_at'] as String) : null,
      );
}

enum MistakeType {
  hifzForget,   // نسيان / توقف
  wordSwap,     // إبدال كلمة أو متشابه
  harakatLahn,  // خطأ تشكيل وحركات
  tajweedRule,  // خطأ تجويد (مد/غنة/قلقلة)
}

class MistakeEntry {
  final int? id;
  final int globalAyahId;
  final int page;
  final int wordIndex;
  final String wordText;
  final MistakeType type;
  final String note;
  final int occurrences;
  final bool resolved;
  final DateTime updatedAt;

  const MistakeEntry({
    this.id,
    required this.globalAyahId,
    required this.page,
    required this.wordIndex,
    required this.wordText,
    required this.type,
    this.note = '',
    this.occurrences = 1,
    this.resolved = false,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'ayah_gid': globalAyahId,
        'page': page,
        'word_index': wordIndex,
        'word_text': wordText,
        'type': type.index,
        'note': note,
        'occurrences': occurrences,
        'resolved': resolved ? 1 : 0,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory MistakeEntry.fromMap(Map<String, dynamic> m) => MistakeEntry(
        id: m['id'] as int?,
        globalAyahId: m['ayah_gid'] as int,
        page: m['page'] as int,
        wordIndex: m['word_index'] as int,
        wordText: m['word_text'] as String,
        type: MistakeType.values[(m['type'] as int? ?? 0).clamp(0, MistakeType.values.length - 1)],
        note: m['note'] as String? ?? '',
        occurrences: m['occurrences'] as int? ?? 1,
        resolved: (m['resolved'] as int? ?? 0) == 1,
        updatedAt: DateTime.tryParse(m['updated_at'] as String? ?? '') ?? DateTime.now(),
      );

  static String typeArabic(MistakeType t) {
    switch (t) {
      case MistakeType.hifzForget:
        return 'نسيان / توقف';
      case MistakeType.wordSwap:
        return 'متشابه / إبدال كلمة';
      case MistakeType.harakatLahn:
        return 'خطأ حركة / تشكيل';
      case MistakeType.tajweedRule:
        return 'حكم تجويد';
    }
  }
}

class PageAnchorNote {
  final int page;
  final String mentalLink; // الرابط الذهني والتدبري (أمل ثابت / أميرة يسري / عفاف مرعي)
  final String pageBridgeNote; // رابط الانتقال للصفحة التالية
  final DateTime updatedAt;

  const PageAnchorNote({
    required this.page,
    required this.mentalLink,
    required this.pageBridgeNote,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'page': page,
        'mental_link': mentalLink,
        'bridge_note': pageBridgeNote,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory PageAnchorNote.fromMap(Map<String, dynamic> m) => PageAnchorNote(
        page: m['page'] as int,
        mentalLink: m['mental_link'] as String? ?? '',
        pageBridgeNote: m['bridge_note'] as String? ?? '',
        updatedAt: DateTime.tryParse(m['updated_at'] as String? ?? '') ?? DateTime.now(),
      );
}

enum WirdTaskKind {
  newHifz,       // الحفظ الجديد
  nearReview,    // مراجعة القريب (الربط)
  farReview,     // مراجعة البعيد (التعاهد)
  preparation,   // التحضير القبلي والليلي (الحصون الخمسة)
  bedtimeRecall, // الاستدعاء على الوسادة قبل النوم (أمل ثابت)
  listeningWird, // ورد الاستماع والتلقين السماعي
}

class DailyWirdTask {
  final String id;
  final WirdTaskKind kind;
  final String title;
  final String subtitle;
  final List<int> pages;
  final bool completed;

  const DailyWirdTask({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.pages,
    this.completed = false,
  });
}

class DailyCompletionRecord {
  final String dateKey; // yyyy-MM-dd
  final Set<String> completedTaskIds;
  final int minutesStudied;
  final int pagesReviewed;
  final int newPagesDone;

  const DailyCompletionRecord({
    required this.dateKey,
    required this.completedTaskIds,
    this.minutesStudied = 0,
    this.pagesReviewed = 0,
    this.newPagesDone = 0,
  });

  Map<String, dynamic> toMap() => {
        'date_key': dateKey,
        'completed_tasks': completedTaskIds.join(','),
        'minutes_studied': minutesStudied,
        'pages_reviewed': pagesReviewed,
        'new_pages_done': newPagesDone,
      };

  factory DailyCompletionRecord.fromMap(Map<String, dynamic> m) => DailyCompletionRecord(
        dateKey: m['date_key'] as String,
        completedTaskIds: (m['completed_tasks'] as String? ?? '')
            .split(',')
            .where((e) => e.isNotEmpty)
            .toSet(),
        minutesStudied: m['minutes_studied'] as int? ?? 0,
        pagesReviewed: m['pages_reviewed'] as int? ?? 0,
        newPagesDone: m['new_pages_done'] as int? ?? 0,
      );
}
