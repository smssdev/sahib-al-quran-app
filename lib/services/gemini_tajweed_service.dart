import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/quran_models.dart';
import 'tajweed_engine.dart';

class GeminiTajweedReport {
  final int overallScore; // 0..100
  final String hifzVerdict;
  final List<String> harakatNotes;
  final List<String> tajweedNotes;
  final String sheikhAdvice;
  final String rawText;

  const GeminiTajweedReport({
    required this.overallScore,
    required this.hifzVerdict,
    required this.harakatNotes,
    required this.tajweedNotes,
    required this.sheikhAdvice,
    required this.rawText,
  });
}

/// Gemini 2.5 Flash Multimodal Audio Tajweed Evaluator & Visual Mind-Map Link Assistant.
/// Uses the user's own free Google AI Studio API key configured inside App Settings.
class GeminiTajweedService {
  static const String _model = 'gemini-2.5-flash';

  static Future<GeminiTajweedReport> evaluateRecitationAudio({
    required String apiKey,
    required String audioFilePath,
    required List<Ayah> expectedAyahs,
    required String surahName,
    bool evaluateTajweed = true,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw Exception('يرجى إضافة مفتاح Google AI Studio المجاني في الإعدادات لتفعيل التقييم الصوتي بالذكاء الاصطناعي.');
    }

    final file = File(audioFilePath);
    if (!await file.exists()) {
      throw Exception('ملف التسجيل الصوتي غير موجود.');
    }
    final bytes = await file.readAsBytes();
    final audioBase64 = base64Encode(bytes);
    final mimeType = audioFilePath.endsWith('.wav') ? 'audio/wav' : 'audio/mp4';

    final expectedText = expectedAyahs
        .map((a) => '(${a.numberInSurah}) ${a.textUthmani}')
        .join(' ');
    final rulesSummary = expectedAyahs
        .map((a) => 'آية ${a.numberInSurah}: ${TajweedEngine.summarizeRulesForPrompt(a.textTajweed)}')
        .join('\n');

    final modeInstructions = evaluateTajweed
        ? '''
وضع التقييم المختار: **تسميع كامل مع تصحيح أحكام التجويد (برواية حفص عن عاصم)**.
أحكام التجويد البارزة في هذه الآيات:
$rulesSummary
دقّق في: (١) دقة الحفظ وترتيب الكلمات، (٢) التشكيل والحركات واللحن الجلي برواية حفص عن عاصم، (٣) تطبيق أحكام التجويد (مقادير المدود ٢/٤/٥/٦، الغنة، القلقلة، الإخفاء، الإدغام، الإقلاب، التفخيم والترقيق).'''
        : '''
وضع التقييم المختار: **تسميع حفظ وحركات فقط (بدون تشديد على أحكام التجويد — برواية حفص عن عاصم)**.
ركّز فقط على: (١) دقة الحفظ واستظهار الكلمات بدون نقص أو زيادة أو إبدال، (٢) صحة الحركات والتشكيل واللحن الجلي برواية حفص عن عاصم. لا تخفض الدرجة بسبب طول المدود أو الغنن، واترك مصفوفة tajweed_notes فارغة أو لملاحظة اختيارية لطيفة فقط.''';

    final prompt = '''
أنت معلم قرآن كريم متقن (برواية حفص عن عاصم)، رفيق ومشجّع ودقيق.
استمع بعناية للتسجيل الصوتي المرفق وقارنه بالآيات المطلوبة من $surahName:

النص القرآني المطلوب:
$expectedText

$modeInstructions

أجب حصراً بكائن JSON صالح بدون أي نص خارجه وبدون علامات markdown، وفق الصيغة التالية:
{
  "overall_score": 88,
  "hifz_verdict": "تقييم موجز ودقيق للحفظ برواية حفص عن عاصم: هل توجد كلمات ناقصة أو مبدّلة أو تردد؟",
  "harakat_notes": ["ملاحظة 1 حول التشكيل والحركات واللحن الجلي إن وجدت"],
  "tajweed_notes": ["ملاحظة 1 حول المدود والغنة والقلقلة والإخفاء والإدغام والتفخيم والترقيق"],
  "sheikh_advice": "نصيحة عملية موجزة ومشجعة لتحسين التلاوة والإتقان"
}
تنبيه: إذا كان التسجيل صامتاً أو غير واضح أو لا يطابق الآيات فاذكر ذلك بوضوح مع درجة منخفضة ولا تختلق تقييماً غير حقيقي.
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$trimmedKey',
    );

    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'contents': [
              {
                'parts': [
                  {'text': prompt},
                  {
                    'inline_data': {
                      'mime_type': mimeType,
                      'data': audioBase64,
                    }
                  },
                ]
              }
            ],
            'generationConfig': {
              'temperature': 0.2,
              'responseMimeType': 'application/json',
            },
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw Exception('خطأ من خادم Gemini (${response.statusCode}): تأكد من صحة مفتاح API والإنترنت.');
    }

    final body = json.decode(response.body) as Map<String, dynamic>;
    final candidates = body['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) {
      throw Exception('لم يتم استلام رد من النموذج.');
    }
    final text = ((candidates.first as Map)['content']['parts'] as List).first['text'] as String;
    final cleanJson = text.replaceAll('```json', '').replaceAll('```', '').trim();

    try {
      final parsed = json.decode(cleanJson) as Map<String, dynamic>;
      return GeminiTajweedReport(
        overallScore: (parsed['overall_score'] as num? ?? 75).toInt().clamp(0, 100),
        hifzVerdict: parsed['hifz_verdict'] as String? ?? 'تم تحليل التلاوة.',
        harakatNotes: (parsed['harakat_notes'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
        tajweedNotes: (parsed['tajweed_notes'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList(),
        sheikhAdvice: parsed['sheikh_advice'] as String? ?? 'واصل المراجعة والتلقين بصوت الشيخ المتقن.',
        rawText: text,
      );
    } catch (_) {
      return GeminiTajweedReport(
        overallScore: 80,
        hifzVerdict: text,
        harakatNotes: const [],
        tajweedNotes: const [],
        sheikhAdvice: 'واصل التمرين والاستماع.',
        rawText: text,
      );
    }
  }

  /// Generates visual page links, thematic map, and verbal bridges in the style of
  /// أمل ثابت + أميرة يسري + عفاف مرعي for ANY of the 604 pages!
  static Future<String> generateVisualLinksForPage({
    required String apiKey,
    required int page,
    required String surahHeader,
    required List<Ayah> ayahs,
    Ayah? nextPageFirstAyah,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw Exception('يرجى إضافة مفتاح Google AI Studio في الإعدادات لتوليد الروابط البصرية الذكية.');
    }

    final pageText = ayahs.map((a) => '(${a.numberInSurah}) ${a.textUthmani}').join('\n');
    final nextHint = nextPageFirstAyah != null
        ? '\nبداية الصفحة التالية (${page + 1}): ${nextPageFirstAyah.textUthmani}'
        : '';

    final prompt = '''
أنت متخصص في تقنيات حفظ القرآن بالذاكرة البصرية والروابط الذهنية (بأسلوب أمل ثابت وأميرة يسري وم. عفاف مرعي).
لصفحة رقم $page ($surahHeader):
$pageText
$nextHint

قدّم ملخصاً مركّزاً ومنظّماً بالعربية يسهّل حفظ هذه الصفحة بلا نسيان في 4 نقاط قصيرة:
1. خريطة محاور الصفحة (قسّمها لمقطعين أو ثلاثة بعناوين قصيرة واضحة).
2. الروابط اللفظية والبصرية بين الآيات (كيف تسلم نهاية كل آية لبداية التالية).
3. ضبط الخواتيم والمتشابهات الدقيقة في الصفحة.
4. جسر الربط بأول آية في الصفحة التالية.
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$trimmedKey',
    );
    final resp = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ],
            'generationConfig': {'temperature': 0.4},
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (resp.statusCode != 200) {
      throw Exception('تعذّر الاتصال بـ Gemini (${resp.statusCode}).');
    }
    final body = json.decode(resp.body) as Map<String, dynamic>;
    final candidates = body['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) throw Exception('لم يردّ النموذج.');
    return ((candidates.first as Map)['content']['parts'] as List).first['text'] as String;
  }
}
