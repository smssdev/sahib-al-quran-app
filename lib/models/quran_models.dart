import 'package:flutter/material.dart';

class SurahInfo {
  final int number;
  final String arabicName;
  final String englishName;
  final bool isMeccan;
  final int ayahCount;
  final int startPage;
  final int endPage;

  const SurahInfo({
    required this.number,
    required this.arabicName,
    required this.englishName,
    required this.isMeccan,
    required this.ayahCount,
    required this.startPage,
    required this.endPage,
  });

  factory SurahInfo.fromJson(Map<String, dynamic> j) => SurahInfo(
        number: j['n'] as int,
        arabicName: j['ar'] as String,
        englishName: j['en'] as String,
        isMeccan: (j['t'] as int) == 1,
        ayahCount: j['c'] as int,
        startPage: j['sp'] as int,
        endPage: j['ep'] as int,
      );

  String get cleanName => arabicName
      .replaceFirst('سُورَةُ ', '')
      .replaceFirst('سورة ', '')
      .trim();

  String get revelationArabic => isMeccan ? 'مكية' : 'مدنية';
}

class Ayah {
  final int globalId; // 1..6236
  final int surahNumber;
  final int numberInSurah;
  final int page; // 1..604
  final int juz; // 1..30
  final int hizbQuarter; // 1..240
  final String textUthmani;
  final String textTajweed;
  final String textSimple;
  final String textNormalized;
  final String tafsirMuyassar;
  final bool hasSajda;

  List<String>? _uthmaniWords;
  List<String>? _normalizedWords;

  Ayah({
    required this.globalId,
    required this.surahNumber,
    required this.numberInSurah,
    required this.page,
    required this.juz,
    required this.hizbQuarter,
    required this.textUthmani,
    required this.textTajweed,
    required this.textSimple,
    required this.textNormalized,
    required this.tafsirMuyassar,
    required this.hasSajda,
  });

  factory Ayah.fromJson(Map<String, dynamic> j) => Ayah(
        globalId: j['g'] as int,
        surahNumber: j['s'] as int,
        numberInSurah: j['a'] as int,
        page: j['p'] as int,
        juz: j['j'] as int,
        hizbQuarter: j['h'] as int,
        textUthmani: j['u'] as String,
        textTajweed: j['tj'] as String,
        textSimple: j['sm'] as String,
        textNormalized: j['nm'] as String,
        tafsirMuyassar: j['tf'] as String,
        hasSajda: (j['sj'] as int? ?? 0) == 1,
      );

  String get key => '$surahNumber:$numberInSurah';

  List<String> get uthmaniWords =>
      _uthmaniWords ??= textUthmani.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  List<String> get normalizedWords =>
      _normalizedWords ??= textNormalized.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
}

class MutashabihaMatch {
  final int targetGlobalId;
  final double similarity;

  const MutashabihaMatch({
    required this.targetGlobalId,
    required this.similarity,
  });
}

class ReciterInfo {
  final String id;
  final String arabicName;
  final String subtitle;
  final int mp3QuranReadId;
  final String mp3QuranBaseUrl; // e.g., https://cdn.mp3quran.net/audio/hassan-saleh/r1/
  final String? everyAyahFolder; // Optional verse-by-verse fallback
  final bool isFeaturedUserPick;

  const ReciterInfo({
    required this.id,
    required this.arabicName,
    required this.subtitle,
    required this.mp3QuranReadId,
    required this.mp3QuranBaseUrl,
    this.everyAyahFolder,
    this.isFeaturedUserPick = false,
  });

  String surahMp3Url(int surahNumber) {
    final s = surahNumber.toString().padLeft(3, '0');
    return '$mp3QuranBaseUrl$s.mp3';
  }

  String? everyAyahUrl(int surahNumber, int ayahNumber) {
    if (everyAyahFolder == null) return null;
    final s = surahNumber.toString().padLeft(3, '0');
    final a = ayahNumber.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$everyAyahFolder/$s$a.mp3';
  }

  static const List<ReciterInfo> catalog = [
    ReciterInfo(
      id: 'hassan_saleh',
      arabicName: 'الشيخ حسن صالح',
      subtitle: 'حفص عن عاصم — تلاوة خاشعة ندية (١١٤ سورة)',
      mp3QuranReadId: 299,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/hassan-saleh/r1/',
      isFeaturedUserPick: true,
    ),
    ReciterInfo(
      id: 'yasser_dosari',
      arabicName: 'الشيخ ياسر الدوسري',
      subtitle: 'حفص عن عاصم — مرتل كامل (١١٤ سورة)',
      mp3QuranReadId: 92,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-dosari/r1/',
      everyAyahFolder: 'Yasser_Ad-Dussary_128kbps',
      isFeaturedUserPick: true,
    ),
    ReciterInfo(
      id: 'nasser_qatami',
      arabicName: 'الشيخ ناصر القطامي',
      subtitle: 'حفص عن عاصم — مرتل كامل (١١٤ سورة)',
      mp3QuranReadId: 86,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/nasser-qatami/r1/',
      everyAyahFolder: 'Nasser_Alqatami_128kbps',
      isFeaturedUserPick: true,
    ),
    ReciterInfo(
      id: 'haitham_dukhain',
      arabicName: 'الشيخ هيثم الدخين',
      subtitle: 'حفص عن عاصم — تلاوة مميزة متقنة (١١٤ سورة)',
      mp3QuranReadId: 273,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/haitham-dukhain/r1/',
      isFeaturedUserPick: true,
    ),
    ReciterInfo(
      id: 'khalifa_tunaiji',
      arabicName: 'الشيخ خليفة الطنيجي',
      subtitle: 'حفص عن عاصم — مرتل متقن للتعليم (١١٤ سورة)',
      mp3QuranReadId: 24,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/khalifa-tunaiji/r1/',
      everyAyahFolder: 'khalefa_al_tunaiji_64kbps',
      isFeaturedUserPick: true,
    ),
    ReciterInfo(
      id: 'ayman_suwaid',
      arabicName: 'الشيخ أيمن رشدي سويد',
      subtitle: 'حفص عن عاصم — مرجع إتقان التجويد والمخارج',
      mp3QuranReadId: 10925,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/ayman-rushdi-swaid/r1/',
      everyAyahFolder: 'Ayman_Sowaid_64kbps',
      isFeaturedUserPick: false,
    ),
    ReciterInfo(
      id: 'husary_muallim',
      arabicName: 'الشيخ محمود خليل الحصري (المعلم)',
      subtitle: 'حفص عن عاصم — التلقين والتعليم',
      mp3QuranReadId: 118,
      mp3QuranBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      everyAyahFolder: 'Husary_Muallim_128kbps',
      isFeaturedUserPick: false,
    ),
  ];

  static ReciterInfo byId(String id) =>
      catalog.firstWhere((r) => r.id == id, orElse: () => catalog.first);
}

class AyahTiming {
  final int ayahNumber;
  final int startMs;
  final int endMs;

  const AyahTiming({
    required this.ayahNumber,
    required this.startMs,
    required this.endMs,
  });

  factory AyahTiming.fromJson(Map<String, dynamic> j) => AyahTiming(
        ayahNumber: (j['ayah'] as num).toInt(),
        startMs: (j['start_time'] as num).toInt(),
        endMs: (j['end_time'] as num).toInt(),
      );
}

class TajweedRuleInfo {
  final String code;
  final String arabicName;
  final String category;
  final String harakat;
  final String description;
  final Color lightColor;
  final Color darkColor;

  const TajweedRuleInfo({
    required this.code,
    required this.arabicName,
    required this.category,
    required this.harakat,
    required this.description,
    required this.lightColor,
    required this.darkColor,
  });
}

class TajweedSegment {
  final String text;
  final String? ruleCode;

  const TajweedSegment(this.text, this.ruleCode);
}
