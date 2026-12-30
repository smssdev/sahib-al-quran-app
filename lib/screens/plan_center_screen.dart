import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/hifz_models.dart';
import '../providers/app_state.dart';
import '../services/arabic_matcher.dart';

/// «مركز الخطط والتعاهد المرن متعدد المسارات»
/// Supports:
/// - Parallel Tracks inside ONE unified plan (e.g., Surah Al-Baqarah + Surah Yunus together!)
/// - 5 Methodologies (Five Fortresses, Balanced Near+Far, Cumulative Sard, Old Hifz Recovery, Khatim)
/// - Pre-memorized Surahs/Juzs quick selector
/// - Anti-Burnout: Freeze New Memorization + Gentle Smart Rescheduler
/// - 604-Page Interactive Mastery Heatmap + Mistake Bank
class PlanCenterScreen extends StatefulWidget {
  const PlanCenterScreen({super.key});

  @override
  State<PlanCenterScreen> createState() => _PlanCenterScreenState();
}

class _PlanCenterScreenState extends State<PlanCenterScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الخطة المتكاملة والتعاهد'),
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: const Color(0xFFFBBF24),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'خطتي والمسارات'),
            Tab(text: 'خريطة ٦٠٤ صفحة'),
            Tab(text: 'بنك الأخطاء'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildPlanConfigTab(context, state),
          _buildHeatmapTab(context, state),
          _buildMistakeBankTab(context, state),
        ],
      ),
    );
  }

  Widget _buildPlanConfigTab(BuildContext context, AppState state) {
    final plan = state.plan;
    final khatmDate = state.estimatedKhatmDate;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Live Khatm Preview + Anti-Burnout Quick Controls
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.event_available_rounded, color: Color(0xFF065F46)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        khatmDate != null
                            ? 'تاريخ ختم القرآن المتوقع: ${DateFormat('yyyy / MM / dd').format(khatmDate)}'
                            : 'الحفظ الجديد مجمّد حالياً (مراجعة فقط)',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'مجموع الحفظ اليومي عبر المسارات النشطة: ${plan.effectiveDailyNewPages.toStringAsFixed(2)} صفحة/يوم • المتبقي ${604 - state.memorizedPagesCount} صفحة',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await state.updatePlan(plan.copyWith(
                            freezeNewMemorization: !plan.freezeNewMemorization,
                          ));
                        },
                        icon: Icon(plan.freezeNewMemorization ? Icons.play_arrow_rounded : Icons.ac_unit_rounded, size: 18),
                        label: Text(
                          plan.freezeNewMemorization ? 'استئناف الجديد' : 'تجميد الجديد مؤقتاً',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await state.applyGentleReschedule();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تمت إعادة جدولة الصفحات المتأخرة برفق على ٥ أيام')),
                            );
                          }
                        },
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: const Text('إعادة جدولة ذكية', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 1. Methodology Selection
        const Text('١. منهجية الحفظ والمراجعة:', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...PlanMethodology.values.map((m) {
          final selected = plan.methodology == m;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: selected ? const Color(0xFF059669) : Colors.grey.withValues(alpha: 0.25),
                width: selected ? 2 : 1,
              ),
            ),
            child: ListTile(
              onTap: () => state.updatePlan(plan.copyWith(methodology: m)),
              leading: Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? const Color(0xFF059669) : Colors.grey,
              ),
              title: Text(HifzPlan.methodologyName(m), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              subtitle: Text(HifzPlan.methodologyDescription(m), style: const TextStyle(fontSize: 11.5)),
            ),
          );
        }),
        const SizedBox(height: 14),

        // 2. Multi-Track Parallel Memorization Section! (e.g., البقرة + يونس معاً!)
        Row(
          children: [
            const Expanded(
              child: Text(
                '٢. مسارات الحفظ المتوازية (ضمن خطة واحدة):',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showAddTrackDialog(context, state),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('إضافة مسار', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Quick Dual-Track Preset matching user's exact example (البقرة + يونس)!
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              avatar: const Icon(Icons.call_split_rounded, size: 16, color: Color(0xFF065F46)),
              label: const Text('قالب جاهز: مسار البقرة + مسار يونس معاً', style: TextStyle(fontSize: 11.5)),
              onPressed: () async {
                final baqarah = state.quran.getSurah(2);
                final yunus = state.quran.getSurah(10);
                await state.updatePlan(plan.copyWith(
                  tracks: [
                    HifzTrack(
                      id: 'track_baqarah',
                      name: 'مسار سورة البقرة',
                      startPage: baqarah.startPage,
                      endPage: baqarah.endPage,
                      currentPage: baqarah.startPage,
                      dailyPages: 0.5,
                    ),
                    HifzTrack(
                      id: 'track_yunus',
                      name: 'مسار سورة يونس',
                      startPage: yunus.startPage,
                      endPage: yunus.endPage,
                      currentPage: yunus.startPage,
                      dailyPages: 0.5,
                    ),
                  ],
                ));
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.book_rounded, size: 16),
              label: const Text('المصحف كاملاً (من البقرة)', style: TextStyle(fontSize: 11.5)),
              onPressed: () => state.updatePlan(plan.copyWith(
                tracks: const [
                  HifzTrack(
                    id: 'track_full_asc',
                    name: 'المصحف كاملاً (من الفاتحة للناس)',
                    startPage: 1,
                    endPage: 604,
                    currentPage: 1,
                    dailyPages: 1.0,
                  ),
                ],
              )),
            ),
            ActionChip(
              avatar: const Icon(Icons.north_rounded, size: 16),
              label: const Text('من جزء عمّ صعوداً', style: TextStyle(fontSize: 11.5)),
              onPressed: () => state.updatePlan(plan.copyWith(
                tracks: const [
                  HifzTrack(
                    id: 'track_full_desc',
                    name: 'من جزء عمّ صعوداً للبقرة',
                    startPage: 604,
                    endPage: 1,
                    currentPage: 604,
                    dailyPages: 1.0,
                  ),
                ],
              )),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...plan.tracks.map((tr) {
          final doneInTrack = tr.allPagesInOrder().where((p) => state.progressForPage(p).isMemorized).length;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Switch(
                value: tr.active,
                onChanged: (val) {
                  final nextTracks = plan.tracks
                      .map((e) => e.id == tr.id ? e.copyWith(active: val) : e)
                      .toList();
                  state.updatePlan(plan.copyWith(tracks: nextTracks));
                },
              ),
              title: Text(tr.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              subtitle: Text(
                'ص ${tr.startPage} ← ص ${tr.endPage} • ${tr.dailyPages} ص/يوم • أُنجز $doneInTrack / ${tr.totalPages}',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: plan.tracks.length > 1
                  ? IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                      onPressed: () {
                        final next = plan.tracks.where((e) => e.id != tr.id).toList();
                        state.updatePlan(plan.copyWith(tracks: next));
                      },
                    )
                  : null,
            ),
          );
        }),
        const SizedBox(height: 14),

        // 3. Near Review & Far Review & Five Fortresses Sliders
        const Text('٣. ضبط مراجعة القريب والبعيد والحصون:', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('نطاق مراجعة القريب (الربط اليومي): آخر ${plan.nearReviewWindowPages} صفحات محفوظة',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Slider(
                  value: plan.nearReviewWindowPages.toDouble(),
                  min: 3,
                  max: 20,
                  divisions: 17,
                  onChanged: (v) => state.updatePlan(plan.copyWith(nearReviewWindowPages: v.round())),
                ),
                Text('ورد مراجعة البعيد اليومي (التعاهد): ${plan.farReviewPagesPerDay} صفحات/يوم',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Slider(
                  value: plan.farReviewPagesPerDay.toDouble(),
                  min: 2,
                  max: 30,
                  divisions: 14,
                  onChanged: (v) => state.updatePlan(plan.copyWith(farReviewPagesPerDay: v.round())),
                ),
                Text('دورة ختم المحفوظ البعيد: كل ${plan.farReviewCycleDays} يوماً',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Slider(
                  value: plan.farReviewCycleDays.toDouble(),
                  min: 7,
                  max: 30,
                  divisions: 23,
                  onChanged: (v) => state.updatePlan(plan.copyWith(farReviewCycleDays: v.round())),
                ),
                Text('هدف السرد الغيبي التراكمي للصفحة (د. الشيماء الجندي): ${plan.dailySardTarget} مرات',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Slider(
                  value: plan.dailySardTarget.toDouble(),
                  min: 1,
                  max: 15,
                  divisions: 14,
                  onChanged: (v) => state.updatePlan(plan.copyWith(dailySardTarget: v.round())),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل حصن التحضير الليلي والقبلي لصفحة الغد'),
                  value: plan.includePreparation,
                  onChanged: (v) => state.updatePlan(plan.copyWith(includePreparation: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل استدعاء الوسادة قبل النوم (أمل ثابت)'),
                  value: plan.includeBedtimeRecall,
                  onChanged: (v) => state.updatePlan(plan.copyWith(includeBedtimeRecall: v)),
                ),
                const SizedBox(height: 6),
                const Text('أيام الحفظ الأسبوعية:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final entry in const [
                      (6, 'السبت'),
                      (7, 'الأحد'),
                      (1, 'الإثنين'),
                      (2, 'الثلاثاء'),
                      (3, 'الأربعاء'),
                      (4, 'الخميس'),
                      (5, 'الجمعة'),
                    ])
                      FilterChip(
                        selected: plan.activeWeekdays.contains(entry.$1),
                        label: Text(entry.$2, style: const TextStyle(fontSize: 12)),
                        onSelected: (sel) {
                          final days = List<int>.from(plan.activeWeekdays);
                          if (sel && !days.contains(entry.$1)) {
                            days.add(entry.$1);
                          } else if (!sel && days.length > 1) {
                            days.remove(entry.$1);
                          }
                          state.updatePlan(plan.copyWith(activeWeekdays: days));
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Pre-Memorized Juzs / Surahs Picker
        FilledButton.icon(
          onPressed: () => _showPreMemorizedPicker(context, state),
          icon: const Icon(Icons.checklist_rtl_rounded),
          label: const Text('تحديد ما تحفظه مسبقاً من الأجزاء أو السور'),
        ),
      ],
    );
  }

  /// Interactive 604-Page Mastery Heatmap!
  Widget _buildHeatmapTab(BuildContext context, AppState state) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _legendDot('متقن', const Color(0xFF059669)),
              _legendDot('تعاهد بعيد', const Color(0xFF0284C7)),
              _legendDot('ربط قريب', const Color(0xFFD97706)),
              _legendDot('جديد', const Color(0xFF7E22CE)),
              _legendDot('غير محفوظ', Colors.grey.shade400),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 8,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: 604,
            itemBuilder: (ctx, i) {
              final page = i + 1;
              final p = state.progressForPage(page);
              final col = switch (p.stage) {
                PageMasteryStage.mastered => const Color(0xFF059669),
                PageMasteryStage.farReview => const Color(0xFF0284C7),
                PageMasteryStage.nearReview => const Color(0xFFD97706),
                PageMasteryStage.learning => const Color(0xFF7E22CE),
                PageMasteryStage.unmemorized => Colors.grey.withValues(alpha: 0.22),
              };
              final hasMistakes = p.mistakeCount > 0;

              return InkWell(
                onTap: () => state.openMushafPage(page),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: col,
                    borderRadius: BorderRadius.circular(8),
                    border: hasMistakes ? Border.all(color: Colors.redAccent, width: 2) : null,
                  ),
                  child: Text(
                    '$page',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: p.isMemorized ? Colors.white : null,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _legendDot(String label, Color col) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11.5)),
      ],
    );
  }

  /// Word-Level Mistake Bank (بنك الأخطاء والمتشابهات — عادل الجندي)
  Widget _buildMistakeBankTab(BuildContext context, AppState state) {
    final list = state.mistakes;
    if (list.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_rounded, size: 54, color: Color(0xFF059669)),
              SizedBox(height: 10),
              Text('سجل الأخطاء نظيف تماماً!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text(
                'أي كلمة تخطئ فيها أثناء التسميع الصوتي أو الكتابي أو بالضغط المطول في المصحف ستُحفظ هنا تلقائياً لمراجعتها وإتقانها.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final m = list[i];
        final ayah = state.quran.ayahByGlobalId[m.globalAyahId];
        final surah = ayah != null ? state.quran.getSurah(ayah.surahNumber) : null;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.red.withValues(alpha: 0.14),
              child: Text(
                '×${m.occurrences}',
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
            title: Text(
              '«${m.wordText}» — ${MistakeEntry.typeArabic(m.type)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${surah?.arabicName ?? ''} آية ${ayah?.numberInSurah ?? ''} (ص ${m.page})${m.note.isNotEmpty ? '\n${m.note}' : ''}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'فتح في المصحف',
                  icon: const Icon(Icons.menu_book_rounded, color: Color(0xFF065F46)),
                  onPressed: () => state.openMushafPage(m.page),
                ),
                IconButton(
                  tooltip: 'تم إتقانها ✓',
                  icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF059669)),
                  onPressed: () {
                    if (m.id != null) state.resolveMistake(m.id!);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddTrackDialog(BuildContext context, AppState state) {
    int startSurah = 10; // سورة يونس مثالاً!
    int endSurah = 10;
    double daily = 0.5;
    final nameCtrl = TextEditingController(text: 'مسار سورة يونس');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final s1 = state.quran.getSurah(startSurah);
          final s2 = state.quran.getSurah(endSurah);
          return AlertDialog(
            title: const Text('إضافة مسار حفظ متوازٍ جديد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المسار', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: startSurah,
                    decoration: const InputDecoration(labelText: 'من سورة', border: OutlineInputBorder()),
                    items: state.quran.surahs
                        .map((s) => DropdownMenuItem(value: s.number, child: Text('${s.number}. ${s.arabicName}')))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setDlg(() {
                        startSurah = v;
                        if (endSurah < startSurah) endSurah = startSurah;
                        nameCtrl.text = 'مسار ${state.quran.getSurah(v).arabicName}';
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: endSurah,
                    decoration: const InputDecoration(labelText: 'إلى سورة', border: OutlineInputBorder()),
                    items: state.quran.surahs
                        .map((s) => DropdownMenuItem(value: s.number, child: Text('${s.number}. ${s.arabicName}')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => endSurah = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Text('المقدار اليومي لهذا المسار: $daily صفحة', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Slider(
                    value: daily,
                    min: 0.25,
                    max: 3.0,
                    divisions: 11,
                    onChanged: (v) => setDlg(() => daily = (v * 4).round() / 4.0),
                  ),
                  Text(
                    'النطاق: من ص ${s1.startPage} إلى ص ${s2.endPage}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF065F46)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                onPressed: () async {
                  final newTrack = HifzTrack(
                    id: 'track_${DateTime.now().millisecondsSinceEpoch}',
                    name: nameCtrl.text.trim().isEmpty ? 'مسار ${s1.cleanName}' : nameCtrl.text.trim(),
                    startPage: s1.startPage,
                    endPage: s2.endPage,
                    currentPage: s1.startPage,
                    dailyPages: daily,
                  );
                  await state.updatePlan(state.plan.copyWith(
                    tracks: [...state.plan.tracks, newTrack],
                  ));
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('إضافة للخطة'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showPreMemorizedPicker(BuildContext context, AppState state) {
    double strength = 82.0;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('حدّد الأجزاء التي تحفظها مسبقاً', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('مستوى إتقانك الحالي لها: ${strength >= 88 ? "متقن" : strength >= 70 ? "متوسط" : "ضعيف يحتاج تقوية"}'),
                Slider(
                  value: strength,
                  min: 55,
                  max: 95,
                  divisions: 2,
                  onChanged: (v) => setS(() => strength = v),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.2,
                    ),
                    itemCount: 30,
                    itemBuilder: (_, i) {
                      final juz = i + 1;
                      final juzPages = (state.quran.ayahsByJuz[juz] ?? const [])
                          .map((a) => a.page)
                          .toSet()
                          .toList();
                      final allDone = juzPages.isNotEmpty &&
                          juzPages.every((p) => state.progressForPage(p).isMemorized);
                      return FilterChip(
                        selected: allDone,
                        label: Text('الجزء ${ArabicMatcher.toArabicDigits(juz)}'),
                        onSelected: (sel) async {
                          if (sel) {
                            await state.markPreMemorizedPages(juzPages, initialMastery: strength);
                          } else {
                            await state.clearPageMemorization(juzPages);
                          }
                          setS(() {});
                        },
                      );
                    },
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('حفظ وإدراج في جدول المراجعة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
