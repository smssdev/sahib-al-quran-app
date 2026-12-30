import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/hifz_models.dart';
import '../providers/app_state.dart';
import '../services/arabic_matcher.dart';
import '../widgets/visual_imagery_helper.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tasks = state.todayWirdTasks;
    final doneTasks = tasks.where((t) => t.completed).length;
    final tip = VisualImageryHelper.tipForToday();
    final khatmDate = state.estimatedKhatmDate;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/images/app_icon.png', width: 28, height: 28),
            ),
            const SizedBox(width: 10),
            const Text('صاحب القرآن'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'مخارج الحروف ودليل التجويد البصري',
            icon: const Icon(Icons.graphic_eq_rounded),
            onPressed: () => _showMakhaarijSheet(context),
          ),
          IconButton(
            tooltip: 'تبديل الوضع الليلي',
            icon: Icon(state.appDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () => state.setAppDarkMode(!state.appDarkMode),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // 1. Hero Progress & Multi-Track Summary Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF065F46), Color(0xFF023426)],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF065F46).withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.plan.title,
                            style: const TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            HifzPlan.methodologyName(state.plan.methodology),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    // Circular Mastery Ring
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 66,
                          height: 66,
                          child: CircularProgressIndicator(
                            value: state.overallCompletionRatio,
                            strokeWidth: 6,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation(Color(0xFFFBBF24)),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(state.overallCompletionRatio * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            const Text('ختمة', style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _heroStat('المحفوظ', '${ArabicMatcher.toArabicDigits(state.memorizedPagesCount)} / ٦٠٤ ص'),
                    _heroStat('المتقن', '${ArabicMatcher.toArabicDigits(state.masteredPagesCount)} ص'),
                    _heroStat('السلسلة', '${ArabicMatcher.toArabicDigits(state.currentStreak)} يوم 🔥'),
                    _heroStat(
                      'الختم المتوقع',
                      khatmDate != null ? DateFormat('yyyy/MM').format(khatmDate) : 'مجمّد',
                    ),
                  ],
                ),
                if (state.plan.tracks.where((t) => t.active).isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: state.plan.tracks.where((t) => t.active).map((tr) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          'مسار: ${tr.name} (${tr.dailyPages} ص/يوم)',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                if (state.plan.freezeNewMemorization) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.ac_unit_rounded, color: Color(0xFFFDE68A), size: 16),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'الحفظ الجديد مجمّد مؤقتاً — التركيز الآن على تثبيت القريب والبعيد',
                            style: TextStyle(color: Colors.white, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Quick-Launch Hybrid Studio Tiles
          SizedBox(
            height: 94,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _quickAction(
                  context,
                  icon: Icons.menu_book_rounded,
                  label: 'المصحف البصري',
                  sub: 'ص ${state.currentMushafPage}',
                  color: const Color(0xFF065F46),
                  onTap: () => state.openMushafPage(state.currentMushafPage),
                ),
                _quickAction(
                  context,
                  icon: Icons.psychology_alt_rounded,
                  label: 'بصري+تخيلي\nكلمة بكلمة',
                  sub: 'تراكمي',
                  color: const Color(0xFFB45309),
                  onTap: () => state.openPracticeForPage(state.currentMushafPage, initialTab: 0),
                ),
                _quickAction(
                  context,
                  icon: Icons.mic_rounded,
                  label: 'تسميع ذكي\n+ تجويد AI',
                  sub: 'مكين وترتيل',
                  color: const Color(0xFF0F766E),
                  onTap: () => state.openPracticeForPage(state.currentMushafPage, initialTab: 1),
                ),
                _quickAction(
                  context,
                  icon: Icons.draw_rounded,
                  label: 'لوح الكتابة\nوالإملاء',
                  sub: 'كتابي ويدوي',
                  color: const Color(0xFF1D4ED8),
                  onTap: () => state.openPracticeForPage(state.currentMushafPage, initialTab: 3),
                ),
                _quickAction(
                  context,
                  icon: Icons.quiz_rounded,
                  label: 'برهان الإتقان\nومسبار',
                  sub: 'اختبارات',
                  color: const Color(0xFF7E22CE),
                  onTap: () => state.openPracticeForPage(state.currentMushafPage, initialTab: 5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Today's Wird Section Header
          Row(
            children: [
              const Expanded(
                child: Text(
                  'ورد اليوم المتكامل',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'أُنجز $doneTasks من ${tasks.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (tasks.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 36, color: Color(0xFFC89B3C)),
                    const SizedBox(height: 8),
                    const Text('اضبط خطتك القرآنية لتوليد وردك اليومي', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => state.setNavIndex(3),
                      child: const Text('إعداد الخطة والمسارات'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...tasks.map((task) => _buildWirdCard(context, state, task)),

          const SizedBox(height: 16),

          // 4. Daily Wisdom Card (عادل الجندي، الحصون الخمسة، أمل ثابت، عفاف مرعي، الشيماء الجندي)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A2B25) : const Color(0xFFFFFBF0),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFC89B3C).withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lightbulb_rounded, color: Color(0xFFD97706), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'قاعدة الإتقان اليومية • ${tip.source}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  tip.tip,
                  style: const TextStyle(fontSize: 13.5, height: 1.55),
                ),
              ],
            ),
          ),

          if (state.mistakes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.red.withValues(alpha: 0.14),
                  child: const Icon(Icons.warning_amber_rounded, color: Colors.red),
                ),
                title: Text(
                  'لديك ${state.mistakes.length} موضع خطأ أو متشابه للمراجعة',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: const Text('مراجعة مواضع الخطأ قبل الحفظ الجديد تمنع تكرارها — عادل الجندي'),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => state.setNavIndex(3),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String sub,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 112,
        margin: const EdgeInsets.only(left: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? color.withValues(alpha: 0.22) : color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 22),
                Text(sub, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w700)),
              ],
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.25),
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWirdCard(BuildContext context, AppState state, DailyWirdTask task) {
    final (icon, color, badge) = _taskVisualMeta(task.kind);
    final firstPage = task.pages.isNotEmpty ? task.pages.first : 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: (task.completed ? const Color(0xFF059669) : color).withValues(alpha: 0.14),
                  child: Icon(
                    task.completed ? Icons.check_circle_rounded : icon,
                    color: task.completed ? const Color(0xFF059669) : color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              badge,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (task.completed)
                            const Text(
                              'مُنجز ✓',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF059669)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        task.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          decoration: task.completed ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(task.subtitle, style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => state.openMushafPage(firstPage),
                    icon: const Icon(Icons.menu_book_rounded, size: 17),
                    label: const Text('المصحف البصري', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => state.openPracticeForPage(
                      firstPage,
                      initialTab: task.kind == WirdTaskKind.newHifz ? 0 : 1,
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: const Text('تدرّب وسمّع', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: task.completed ? Colors.grey.shade600 : color,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onPressed: () => _showCompleteRatingDialog(context, state, task),
                  child: Text(task.completed ? 'تحديث' : 'إتمام', style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  (IconData, Color, String) _taskVisualMeta(WirdTaskKind kind) {
    switch (kind) {
      case WirdTaskKind.newHifz:
        return (Icons.auto_stories_rounded, const Color(0xFF065F46), 'حفظ جديد');
      case WirdTaskKind.nearReview:
        return (Icons.link_rounded, const Color(0xFF0284C7), 'مراجعة قريب');
      case WirdTaskKind.farReview:
        return (Icons.history_rounded, const Color(0xFFB45309), 'مراجعة بعيد');
      case WirdTaskKind.preparation:
        return (Icons.visibility_rounded, const Color(0xFF7E22CE), 'الحصون الخمسة');
      case WirdTaskKind.bedtimeRecall:
        return (Icons.bedtime_rounded, const Color(0xFF4338CA), 'استدعاء الوسادة');
      case WirdTaskKind.listeningWird:
        return (Icons.headphones_rounded, const Color(0xFF0F766E), 'تلقين سماعي');
    }
  }

  void _showCompleteRatingDialog(BuildContext context, AppState state, DailyWirdTask task) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('قيّم جودة إتقانك في: ${task.title}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('تقييمك يضبط خوارزمية التكرار المتباعد الذكي (FSRS) لتحديد موعد المراجعة القادم تلقائياً:', style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ratingBtn(ctx, state, task, 4, 'متقن كالفاتحة ⭐', const Color(0xFF059669)),
                _ratingBtn(ctx, state, task, 3, 'جيد جداً ✓', const Color(0xFF0284C7)),
                _ratingBtn(ctx, state, task, 2, 'بصعوبة وتردد', const Color(0xFFD97706)),
                _ratingBtn(ctx, state, task, 1, 'نسيان / أعده غداً', const Color(0xFFDC2626)),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _ratingBtn(
    BuildContext ctx,
    AppState state,
    DailyWirdTask task,
    int rating,
    String label,
    Color color,
  ) {
    return FilledButton(
      style: FilledButton.styleFrom(backgroundColor: color),
      onPressed: () async {
        await state.completeWirdTask(task, rating: rating);
        if (ctx.mounted) {
          Navigator.pop(ctx);
          ScaffoldMessenger.of(ctx).showSnackBar(
            const SnackBar(content: Text('بارك الله فيك! تم تسجيل الإنجاز وتحديث جدول المراجعة الذكي')),
          );
        }
      },
      child: Text(label),
    );
  }

  void _showMakhaarijSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(18),
          children: const [
            Text(
              'الدليل البصري لمخارج الحروف والمدود',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 14),
            TajweedMakhaarijVisualChart(),
          ],
        ),
      ),
    );
  }
}
