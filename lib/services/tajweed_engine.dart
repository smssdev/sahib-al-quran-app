import 'package:flutter/material.dart';
import '../models/quran_models.dart';

/// Offline 17-rule Uthmani Tajweed parser & educational reference engine.
class TajweedEngine {
  static const Map<String, TajweedRuleInfo> rules = {
    'g': TajweedRuleInfo(
      code: 'g',
      arabicName: 'غنة مشددة (نون أو ميم مشددة)',
      category: 'الغنة',
      harakat: 'حركتان',
      description: 'صوت رخيم يخرج من الخيشوم بمقدار حركتين عند النون أو الميم المشددتين.',
      lightColor: Color(0xFF047857),
      darkColor: Color(0xFF34D399),
    ),
    'a': TajweedRuleInfo(
      code: 'a',
      arabicName: 'إدغام بغنة',
      category: 'أحكام النون الساكنة والتنوين',
      harakat: 'حركتان',
      description: 'إدخال النون الساكنة أو التنوين في حروف (ينمو) مع غنة ظاهرة بمقدار حركتين.',
      lightColor: Color(0xFF0F766E),
      darkColor: Color(0xFF2DD4BF),
    ),
    'u': TajweedRuleInfo(
      code: 'u',
      arabicName: 'إدغام بغير غنة',
      category: 'أحكام النون الساكنة والتنوين',
      harakat: 'بلا غنة',
      description: 'إدخال النون الساكنة أو التنوين إدخالاً كاملاً في اللام أو الراء دون غنة.',
      lightColor: Color(0xFF64748B),
      darkColor: Color(0xFF94A3B8),
    ),
    'w': TajweedRuleInfo(
      code: 'w',
      arabicName: 'إدغام شفوي (مثلين صغير)',
      category: 'أحكام الميم الساكنة',
      harakat: 'حركتان',
      description: 'إدغام الميم الساكنة في الميم المتحركة بعدها لتصيرا ميماً واحدة مشددة بغنة.',
      lightColor: Color(0xFF059669),
      darkColor: Color(0xFF6EE7B7),
    ),
    'f': TajweedRuleInfo(
      code: 'f',
      arabicName: 'إخفاء حقيقي',
      category: 'أحكام النون الساكنة والتنوين',
      harakat: 'حركتان',
      description: 'النطق بالنون الساكنة أو التنوين بصفة بين الإظهار والإدغام مع غنة حركتين (تُفخّم قبل حروف الاستعلاء وتُرقّق قبل غيرها).',
      lightColor: Color(0xFF7E22CE),
      darkColor: Color(0xFFC084FC),
    ),
    'c': TajweedRuleInfo(
      code: 'c',
      arabicName: 'إخفاء شفوي',
      category: 'أحكام الميم الساكنة',
      harakat: 'حركتان',
      description: 'إخفاء الميم الساكنة عند ملاقاتها حرف الباء مع بقاء الغنة حركتين وإطباق خفيف للشفتين.',
      lightColor: Color(0xFFA21CAF),
      darkColor: Color(0xFFE879F9),
    ),
    'i': TajweedRuleInfo(
      code: 'i',
      arabicName: 'إقلاب',
      category: 'أحكام النون الساكنة والتنوين',
      harakat: 'حركتان',
      description: 'قلب النون الساكنة أو التنوين ميماً مخفاة بغنة حركتين عند ملاقاتها حرف الباء.',
      lightColor: Color(0xFF0284C7),
      darkColor: Color(0xFF38BDF8),
    ),
    'q': TajweedRuleInfo(
      code: 'q',
      arabicName: 'قلقلة',
      category: 'صفات الحروف',
      harakat: 'اضطراب الصوت عند السكون',
      description: 'اهتزاز مخرج الحرف الساكن من حروف (قطب جد) حتى يُسمع له نبرة قوية واضحة.',
      lightColor: Color(0xFF1D4ED8),
      darkColor: Color(0xFF60A5FA),
    ),
    'n': TajweedRuleInfo(
      code: 'n',
      arabicName: 'مد طبيعي / صلة صغرى',
      category: 'أحكام المدود',
      harakat: 'حركتان',
      description: 'مد الصوت بحرف المد (ا، و، ي) أو الألف الخنجرية بمقدار حركتين طبيعيتين بلا زيادة ولا نقصان.',
      lightColor: Color(0xFFB45309),
      darkColor: Color(0xFFFBBF24),
    ),
    'p': TajweedRuleInfo(
      code: 'p',
      arabicName: 'مد عارض للسكون / مد لين',
      category: 'أحكام المدود',
      harakat: '٢ أو ٤ أو ٦ حركات (عند الوقف)',
      description: 'مد يقع قبل الحرف الأخير الموقوف عليه بالسكون؛ يجوز مده حركتين أو أربعاً أو ستاً مع الالتزام بنسق واحد.',
      lightColor: Color(0xFFD97706),
      darkColor: Color(0xFFF59E0B),
    ),
    'o': TajweedRuleInfo(
      code: 'o',
      arabicName: 'مد واجب متصل / جائز منفصل',
      category: 'أحكام المدود',
      harakat: '٤ أو ٥ حركات',
      description: 'مد يقع لوجود همزة بعد حرف المد في الكلمة نفسها (متصل) أو في بداية الكلمة التالية (منفصل)؛ يُمد ٤ أو ٥ حركات بالتوسط.',
      lightColor: Color(0xFFDC2626),
      darkColor: Color(0xFFF87171),
    ),
    'm': TajweedRuleInfo(
      code: 'm',
      arabicName: 'مد لازم',
      category: 'أحكام المدود',
      harakat: '٦ حركات لزوماً',
      description: 'أقوى أنواع المدود؛ يأتي بعد حرف المد سكون أصلي أو حرف مشدد، ويُلزم مده ٦ حركات كاملة.',
      lightColor: Color(0xFF991B1B),
      darkColor: Color(0xFFEF4444),
    ),
    'b': TajweedRuleInfo(
      code: 'b',
      arabicName: 'إدغام متقاربين',
      category: 'الإدغامات',
      harakat: 'إدغام كامل',
      description: 'إدغام حرفين تقاربا مخرجاً وصفة مثل اللام الساكنة في الراء (بل رفعه).',
      lightColor: Color(0xFF4338CA),
      darkColor: Color(0xFF818CF8),
    ),
    'd': TajweedRuleInfo(
      code: 'd',
      arabicName: 'إدغام متجانسين',
      category: 'الإدغامات',
      harakat: 'إدغام كامل/ناقص',
      description: 'إدغام حرفين اتحدا مخرجاً واختلفا صفة مثل الدال في التاء أو التاء في الطاء.',
      lightColor: Color(0xFF4F46E5),
      darkColor: Color(0xFFA5B4FC),
    ),
    'h': TajweedRuleInfo(
      code: 'h',
      arabicName: 'همزة وصل',
      category: 'الحروف غير المنطوقة وصلاً',
      harakat: 'تسقط في درج الكلام',
      description: 'تُثبت عند الابتداء بها فقط، وتسقط لفظاً عند وصلها بما قبلها.',
      lightColor: Color(0xFF94A3B8),
      darkColor: Color(0xFF64748B),
    ),
    'l': TajweedRuleInfo(
      code: 'l',
      arabicName: 'لام شمسية مدغمة',
      category: 'أحكام اللامات',
      harakat: 'تُكتب ولا تُنطق',
      description: 'تُدغم اللام الشمسية في الحرف الشمسي المشدد بعدها فلا يُسمع لها صوت.',
      lightColor: Color(0xFF94A3B8),
      darkColor: Color(0xFF64748B),
    ),
    's': TajweedRuleInfo(
      code: 's',
      arabicName: 'حرف صامت (زائد رسماً)',
      category: 'الرسم العثماني',
      harakat: 'يُكتب ولا يُنطق',
      description: 'حرف مرسوم بالرسم العثماني (مثل الواو في أُولَئِكَ أو الألف الفارقة) لا يُلفظ عند التلاوة.',
      lightColor: Color(0xFF94A3B8),
      darkColor: Color(0xFF64748B),
    ),
  };

  static final RegExp _tagRegex = RegExp(r'\[([a-zA-Z]+)(?::\d+)?\[([^\]]*)\]');

  /// Normalize minor rendering quirks from tajweed markup so AmiriQuran renders cleanly.
  static String _cleanGlyphs(String s) {
    // Replace U+0672 (wavy hamza alif) used in AlQuran.cloud tajweed with U+0670 (standard dagger alif)
    return s.replaceAll('\u0672', '\u0670');
  }

  /// Parse raw AlQuran.cloud tajweed-annotated ayah text into colorizable segments.
  static List<TajweedSegment> parse(String tajweedText) {
    final cleaned = _cleanGlyphs(tajweedText);
    final segments = <TajweedSegment>[];
    int cursor = 0;

    for (final match in _tagRegex.allMatches(cleaned)) {
      if (match.start > cursor) {
        segments.add(TajweedSegment(cleaned.substring(cursor, match.start), null));
      }
      final code = match.group(1)!.toLowerCase();
      final inner = match.group(2) ?? '';
      if (inner.isNotEmpty) {
        segments.add(TajweedSegment(inner, code));
      }
      cursor = match.end;
    }

    if (cursor < cleaned.length) {
      segments.add(TajweedSegment(cleaned.substring(cursor), null));
    }

    return segments;
  }

  /// Extract distinct active Tajweed rules present in an ayah (ordered by pedagogical importance).
  static List<({TajweedRuleInfo rule, String sampleText})> extractRulesInAyah(String tajweedText) {
    final segs = parse(tajweedText);
    final seen = <String>{};
    final result = <({TajweedRuleInfo rule, String sampleText})>[];

    // Priority order: major phonetic rules first, silent/wasl last
    const priority = ['m', 'o', 'g', 'a', 'f', 'i', 'c', 'w', 'q', 'b', 'd', 'u', 'p', 'n', 'l', 'h', 's'];

    final foundMap = <String, String>{};
    for (final seg in segs) {
      final code = seg.ruleCode;
      if (code != null && rules.containsKey(code) && !foundMap.containsKey(code)) {
        foundMap[code] = seg.text.trim();
      }
    }

    for (final code in priority) {
      if (foundMap.containsKey(code) && !seen.contains(code)) {
        seen.add(code);
        result.add((rule: rules[code]!, sampleText: foundMap[code]!));
      }
    }
    return result;
  }

  /// Builds a concise Arabic summary string of all key Tajweed rules in an ayah (for Gemini prompt!).
  static String summarizeRulesForPrompt(String tajweedText) {
    final list = extractRulesInAyah(tajweedText)
        .where((e) => !const {'h', 'l', 's'}.contains(e.rule.code))
        .toList();
    if (list.isEmpty) return 'أحكام التلاوة الأساسية والمخارج والحركات';
    return list.map((e) => '${e.rule.arabicName} (${e.rule.harakat}) عند «${e.sampleText}»').join('؛ ');
  }

  static Color? colorForCode(String? code, {required bool isDark}) {
    if (code == null) return null;
    final info = rules[code];
    if (info == null) return null;
    return isDark ? info.darkColor : info.lightColor;
  }
}
