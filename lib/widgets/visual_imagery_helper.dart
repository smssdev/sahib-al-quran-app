import 'dart:math';
import 'package:flutter/material.dart';
import '../models/quran_models.dart';

/// Represents a rich Visual-Imaginative Scene Card derived offline from any Ayah's imagery & theme
/// to anchor photographic + imaginative memory (الحفظ البصري والتخيلي).
class AyahVisualScene {
  final String title;
  final String cuePrompt;
  final IconData icon;
  final Color primaryColor;
  final Color secondaryColor;
  final List<({String keyword, IconData icon, String label})> wordSymbols;

  const AyahVisualScene({
    required this.title,
    required this.cuePrompt,
    required this.icon,
    required this.primaryColor,
    required this.secondaryColor,
    required this.wordSymbols,
  });
}

class VisualImageryHelper {
  /// Daily curated wisdom from Adel Al-Gendy («المئة المانحة» / «الحفاظ على الحفاظ»),
  /// Five Fortresses, Amal Thabet, Amira Yousry, Afaf Marei, and Shaimaa Al-Gendy!
  static const List<({String source, String tip})> dailyMasteryTips = [
    (
      source: 'المئة المانحة لإتقانه كالفاتحة — عادل الجندي',
      tip: 'لا تنتقل إلى محفوظ جديد قبل أن تتقن القديم كالفاتحة؛ فالمحفوظ المتقن القليل خير من كثير متفلت يُتعب صاحبه.',
    ),
    (
      source: 'الحصون الخمسة — د. سعيد حمزة',
      tip: 'التحضير الليلي والقبلي لصفحة الغد (قراءة واستماع) يختصر نصف وقت الحفظ ويجعل الآيات تنساب بسلاسة عجيبة.',
    ),
    (
      source: 'تثبيت وتربيط — أمل ثابت',
      tip: 'استدعِ صفحة يومك بذهنك وأنت على الوسادة قبل النوم؛ فالدماغ يثبّت آخر ما استحضره قبل المنام في الذاكرة طويلة المدى.',
    ),
    (
      source: 'الروابط البصرية — م. عفاف مرعي',
      tip: 'اربط دائماً آخر كلمة في الصفحة بأول كلمة في الصفحة التالية؛ هذا "الجسر البصري" يمنع التوقف عند قلب الصفحة.',
    ),
    (
      source: 'التثبيت التراكمي — د. الشيماء الجندي',
      tip: 'احفظ المقطع الأول، ثم الثاني، ثم ادمج (١+٢)، ثم الثالث وادمج (١+٢+٣)؛ ثم اسرد الصفحة كاملة غيباً ٥ مرات متتالية.',
    ),
    (
      source: 'خرائط السور — أميرة يسري',
      tip: 'قسّم الصفحة بصرياً إلى فقرتين أو ثلاث، وضع لكل فقرة عنواناً ذهنياً يربط معانيها فتستحضر الصفحة كخريطة واضحة.',
    ),
    (
      source: 'الحفاظ على الحفاظ — عادل الجندي',
      tip: 'عند الفتور أو الانشغال، لا تترك القرآن كله؛ جمّد الحفظ الجديد مؤقتاً واكتفِ بتعاهد القريب والبعيد حتى تعود الهمة.',
    ),
    (
      source: 'الخطة المنثورة — عادل الجندي',
      tip: 'خصص دفتراً (أو بنك الأخطاء في التطبيق) لكل كلمة تزلّ فيها أو تتشابه عليك، وراجعها قبل كل تسميع فتزول نهائياً.',
    ),
  ];

  static ({String source, String tip}) tipForToday() {
    final dayIdx = DateTime.now().difference(DateTime(2026, 1, 1)).inDays.abs();
    return dailyMasteryTips[dayIdx % dailyMasteryTips.length];
  }

  /// Generates an offline Visual-Imaginative Scene Card for ANY of the 6,236 ayahs!
  static AyahVisualScene sceneForAyah(Ayah ayah) {
    final n = ayah.textNormalized;
    final symbols = <({String keyword, IconData icon, String label})>[];

    void match(List<String> keys, IconData icon, String label) {
      for (final k in keys) {
        if (n.contains(k)) {
          symbols.add((keyword: k, icon: icon, label: label));
          return;
        }
      }
    }

    match(['السماء', 'السماوات', 'الشمس', 'القمر', 'النجوم', 'البروج'], Icons.nights_stay_rounded, 'السماء والكون');
    match(['الارض', 'الجبال', 'الانهار', 'البحر', 'الماء', 'المطر', 'الشجر'], Icons.landscape_rounded, 'الأرض والطبيعة');
    match(['جنه', 'جنات', 'الفردوس', 'النعيم', 'انهار'], Icons.park_rounded, 'مشهد الجنة');
    match(['النار', 'جهنم', 'الجحيم', 'العذاب', 'السعير'], Icons.local_fire_department_rounded, 'إنذار وعذاب');
    match(['النور', 'الهدي', 'الصراط', 'الكتاب', 'القران', 'الايات'], Icons.auto_stories_rounded, 'النور والوحي');
    match(['القلب', 'قلوب', 'صدور', 'الرحمه', 'الرحمن', 'الرحيم'], Icons.favorite_rounded, 'القلب والرحمة');
    match(['الصلاه', 'الزكاه', 'الصيام', 'الحج', 'الدعاء', 'سبح', 'اسجد'], Icons.mosque_rounded, 'العبادة والدعاء');
    match(['الملائكه', 'جبريل', 'العرش', 'الكرسي'], Icons.auto_awesome_rounded, 'الملأ الأعلى');
    match(['القيامه', 'الساعه', 'الحساب', 'الميزان', 'البعث', 'الاخره'], Icons.balance_rounded, 'اليوم الآخر');
    match(['موسي', 'عيسي', 'ابراهيم', 'نوح', 'يوسف', 'يونس', 'داود', 'سليمان', 'ادم'], Icons.history_edu_rounded, 'قصص الأنبياء');
    match(['الصبر', 'اصبر', 'التقوي', 'المتقين', 'الشكر', 'التوكل'], Icons.shield_rounded, 'التقوى والصبر');
    match(['العلم', 'العقل', 'تتفكرون', 'يعقلون', 'الحكمه', 'البصر'], Icons.psychology_rounded, 'التفكر والعقل');

    // Choose primary visual scene palette based on dominant Quranic theme
    if (n.contains('جنات') || n.contains('جنه') || n.contains('النعيم') || n.contains('الفردوس')) {
      return AyahVisualScene(
        title: 'مشهد الجنة والنعيم',
        cuePrompt: 'تخيّل حدائق خضراء وأنهاراً جارية ونوراً هادئاً يرافق كل كلمة من الآية.',
        icon: Icons.park_rounded,
        primaryColor: const Color(0xFF047857),
        secondaryColor: const Color(0xFF10B981),
        wordSymbols: symbols,
      );
    }
    if (n.contains('النار') || n.contains('جهنم') || n.contains('العذاب') || n.contains('الجحيم')) {
      return AyahVisualScene(
        title: 'مشهد الإنذار والموعظة',
        cuePrompt: 'استحضر رهبة الموقف ووضوح التحذير الإلهي لترسخ ألفاظ الخاتمة بدقة.',
        icon: Icons.local_fire_department_rounded,
        primaryColor: const Color(0xFFB91C1C),
        secondaryColor: const Color(0xFFEA580C),
        wordSymbols: symbols,
      );
    }
    if (n.contains('السماوات') || n.contains('السماء') || n.contains('الارض') || n.contains('الشمس') || n.contains('القمر') || n.contains('البحر')) {
      return AyahVisualScene(
        title: 'مشهد كوني بصري',
        cuePrompt: 'ارسم في خيالك لوحة السماء والأرض والآفاق الواسعة واربط كل لفظ بموضعه في المشهد.',
        icon: Icons.public_rounded,
        primaryColor: const Color(0xFF1D4ED8),
        secondaryColor: const Color(0xFF0EA5E9),
        wordSymbols: symbols,
      );
    }
    if (n.contains('موسي') || n.contains('ابراهيم') || n.contains('نوح') || n.contains('يوسف') || n.contains('يونس') || n.contains('عيسي') || n.contains('قالوا') || n.contains('قال')) {
      return AyahVisualScene(
        title: 'مشهد قصصي وحواري',
        cuePrompt: 'تخيّل الحوار كفيلم متسلسل: من المتكلم؟ وماذا قال؟ وبماذا أُجيب؟',
        icon: Icons.movie_filter_rounded,
        primaryColor: const Color(0xFF92400E),
        secondaryColor: const Color(0xFFD97706),
        wordSymbols: symbols,
      );
    }
    if (n.contains('الرحمن') || n.contains('الرحيم') || n.contains('غفور') || n.contains('رحمه') || n.contains('المؤمنين')) {
      return AyahVisualScene(
        title: 'مشهد الرحمة والإيمان',
        cuePrompt: 'استشعر طمأنينة القلب وسكينة الوعد الإلهي، وانتبه لأسماء الله الحسنى في الخاتمة.',
        icon: Icons.wb_sunny_rounded,
        primaryColor: const Color(0xFF0F766E),
        secondaryColor: const Color(0xFF14B8A6),
        wordSymbols: symbols,
      );
    }

    return AyahVisualScene(
      title: 'مشهد التدبر والهدى',
      cuePrompt: 'تخيّل الآية مكتوبة بنور ذهبي في موضعها الدقيق من الصفحة، واربط بدايتها بخاتمتها.',
      icon: Icons.auto_stories_rounded,
      primaryColor: const Color(0xFF065F46),
      secondaryColor: const Color(0xFFC89B3C),
      wordSymbols: symbols,
    );
  }

  /// Returns spatial position on the Mushaf page (أعلى / وسط / أسفل) for photographic visual memory!
  static ({String label, double ratio, IconData icon}) spatialPositionOnPage(
    Ayah ayah,
    List<Ayah> pageAyahs,
  ) {
    if (pageAyahs.isEmpty) {
      return (label: 'وسط الصفحة', ratio: 0.5, icon: Icons.align_vertical_center);
    }
    final idx = pageAyahs.indexWhere((a) => a.globalId == ayah.globalId);
    final ratio = idx < 0 ? 0.5 : (idx + 0.5) / max(1, pageAyahs.length);
    if (ratio <= 0.34) {
      return (label: 'أعلى الصفحة (الثلث الأول)', ratio: ratio, icon: Icons.vertical_align_top);
    } else if (ratio <= 0.67) {
      return (label: 'وسط الصفحة (الثلث الأوسط)', ratio: ratio, icon: Icons.align_vertical_center);
    } else {
      return (label: 'أسفل الصفحة (الثلث الأخير)', ratio: ratio, icon: Icons.vertical_align_bottom);
    }
  }
}

/// Visual Photographic Mini-Page Map showing exact spatial position of an Ayah on the Mushaf page!
class MushafSpatialPositionDiagram extends StatelessWidget {
  final int pageNumber;
  final double highlightRatio; // 0..1
  final bool isRightPage;

  const MushafSpatialPositionDiagram({
    super.key,
    required this.pageNumber,
    required this.highlightRatio,
    required this.isRightPage,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(68, 92),
      painter: _SpatialPagePainter(
        highlightRatio: highlightRatio,
        isRightPage: isRightPage,
        isDark: Theme.of(context).brightness == Brightness.dark,
      ),
    );
  }
}

class _SpatialPagePainter extends CustomPainter {
  final double highlightRatio;
  final bool isRightPage;
  final bool isDark;

  _SpatialPagePainter({
    required this.highlightRatio,
    required this.isRightPage,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF1A2D27) : const Color(0xFFFAF4E4);
    final borderPaint = Paint()
      ..color = const Color(0xFFC89B3C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    final rect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    canvas.drawRRect(rect, bgPaint);
    canvas.drawRRect(rect, borderPaint);

    // Draw 15 Mushaf lines (classic Madinah 15-line visual rhythm)
    final linePaint = Paint()
      ..color = (isDark ? Colors.white24 : Colors.black12)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final highlightLine = (highlightRatio * 14).round().clamp(0, 14);
    for (int i = 0; i < 15; i++) {
      final y = 10.0 + i * ((size.height - 20.0) / 14.0);
      final isNear = (i - highlightLine).abs() <= 1;
      final paint = isNear
          ? (Paint()
            ..color = const Color(0xFF059669)
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round)
          : linePaint;
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), paint);
    }

    // Spine indicator showing Right vs Left page in the open Mushaf
    final spinePaint = Paint()
      ..color = const Color(0xFF065F46)
      ..strokeWidth = 3.5;
    final spineX = isRightPage ? 2.0 : size.width - 2.0;
    canvas.drawLine(Offset(spineX, 6), Offset(spineX, size.height - 6), spinePaint);
  }

  @override
  bool shouldRepaint(covariant _SpatialPagePainter oldDelegate) =>
      oldDelegate.highlightRatio != highlightRatio || oldDelegate.isRightPage != isRightPage;
}

/// Interactive Visual Diagram of the 5 Major Articulation Points (مخارج الحروف الخمسة) & Madd Scale!
class TajweedMakhaarijVisualChart extends StatelessWidget {
  const TajweedMakhaarijVisualChart({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const zones = [
      (
        title: '١. الجوف',
        letters: 'ا ، و ، ي (حروف المد الثلاثة)',
        desc: 'الفراغ الممتد في الحلق والفم — تخرج منه حروف المد الهوائية.',
        color: Color(0xFFD97706),
        icon: Icons.air_rounded,
      ),
      (
        title: '٢. الحلق',
        letters: 'ء هـ • ع ح • غ خ',
        desc: 'أقصى الحلق (ء هـ)، وسطه (ع ح)، أدناه (غ خ) — حروف الإظهار.',
        color: Color(0xFF0284C7),
        icon: Icons.record_voice_over_rounded,
      ),
      (
        title: '٣. اللسان',
        letters: '١٨ حرفاً (منها قطب جد للقلقلة)',
        desc: 'أكبر المخارج: أقصى اللسان (ق ك)، وسطه (ج ش ي)، حافته (ض ل)، طرفه (ن ر ط د ت ص ز س ظ ذ ث).',
        color: Color(0xFF059669),
        icon: Icons.graphic_eq_rounded,
      ),
      (
        title: '٤. الشفتان',
        letters: 'ف • ب • م • و',
        desc: 'تخرج منها الفاء من بطن الشفة السفلى، والباء والميم والواو من الشفتين.',
        color: Color(0xFF7E22CE),
        icon: Icons.spatial_audio_rounded,
      ),
      (
        title: '٥. الخيشوم',
        letters: 'صوت الغنة (النون والميم)',
        desc: 'أعلى الأنف من الداخل — مخرج صوت الغنة بمقدار حركتين في المشدد والإدغام والإخفاء والإقلاب.',
        color: Color(0xFF0F766E),
        icon: Icons.waves_rounded,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Madd duration visual ruler (2, 4-5, 6 harakat)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF152621) : const Color(0xFFFFFBF0),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFC89B3C).withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'الميزان البصري لمقادير المدود (بالحركات)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 10),
              _maddBar('المد الطبيعي والغنة', '٢ حركتان', 0.33, const Color(0xFF059669)),
              const SizedBox(height: 8),
              _maddBar('المد المتصل والمنفصل', '٤ – ٥ حركات', 0.75, const Color(0xFFDC2626)),
              const SizedBox(height: 8),
              _maddBar('المد اللازم', '٦ حركات لزوماً', 1.0, const Color(0xFF991B1B)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...zones.map(
          (z) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: z.color.withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: z.color.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: z.color.withValues(alpha: 0.2),
                  child: Icon(z.icon, color: z.color, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(z.title, style: TextStyle(fontWeight: FontWeight.w800, color: z.color)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              z.letters,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(z.desc, style: const TextStyle(fontSize: 12.5, height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _maddBar(String label, String harakat, double frac, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            Text(harakat, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 8,
            backgroundColor: color.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
