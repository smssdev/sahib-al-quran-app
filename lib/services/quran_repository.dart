import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../models/quran_models.dart';
import 'arabic_matcher.dart';

/// Fast 100% offline repository for all 114 surahs, 6,236 ayahs, 604 Madani pages,
/// Tajweed annotations, Tafsir Muyassar, Mutashabihat index, and Visual Memory Link helpers.
class QuranRepository {
  bool _loaded = false;
  final List<SurahInfo> surahs = [];
  final List<Ayah> allAyahs = [];
  final Map<int, Ayah> ayahByGlobalId = {};
  final Map<int, List<Ayah>> ayahsByPage = {};
  final Map<int, List<Ayah>> ayahsBySurah = {};
  final Map<int, List<Ayah>> ayahsByJuz = {};
  final Map<int, List<MutashabihaMatch>> mutashabihat = {};

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() async {
    if (_loaded) return;

    final quranGz = await rootBundle.load('assets/data/quran_bundle.json.gz');
    final quranJsonStr = utf8.decode(gzip.decode(quranGz.buffer.asUint8List()));
    final quranMap = json.decode(quranJsonStr) as Map<String, dynamic>;

    surahs.clear();
    for (final s in quranMap['surahs'] as List<dynamic>) {
      surahs.add(SurahInfo.fromJson(s as Map<String, dynamic>));
    }

    allAyahs.clear();
    ayahByGlobalId.clear();
    ayahsByPage.clear();
    ayahsBySurah.clear();
    ayahsByJuz.clear();

    for (final a in quranMap['ayahs'] as List<dynamic>) {
      final ayah = Ayah.fromJson(a as Map<String, dynamic>);
      allAyahs.add(ayah);
      ayahByGlobalId[ayah.globalId] = ayah;
      (ayahsByPage[ayah.page] ??= []).add(ayah);
      (ayahsBySurah[ayah.surahNumber] ??= []).add(ayah);
      (ayahsByJuz[ayah.juz] ??= []).add(ayah);
    }

    // Load precomputed Mutashabihat index
    final mutGz = await rootBundle.load('assets/data/mutashabihat.json.gz');
    final mutJsonStr = utf8.decode(gzip.decode(mutGz.buffer.asUint8List()));
    final mutMap = json.decode(mutJsonStr) as Map<String, dynamic>;
    mutashabihat.clear();
    mutMap.forEach((key, value) {
      final gid = int.parse(key);
      final matches = <MutashabihaMatch>[];
      for (final item in value as List<dynamic>) {
        final pair = item as List<dynamic>;
        matches.add(MutashabihaMatch(
          targetGlobalId: (pair[0] as num).toInt(),
          similarity: (pair[1] as num).toDouble(),
        ));
      }
      mutashabihat[gid] = matches;
    });

    _loaded = true;
  }

  SurahInfo getSurah(int number) => surahs[(number - 1).clamp(0, surahs.length - 1)];

  List<Ayah> getPageAyahs(int page) => ayahsByPage[page.clamp(1, 604)] ?? const [];

  List<Ayah> getSurahAyahs(int surahNumber) => ayahsBySurah[surahNumber.clamp(1, 114)] ?? const [];

  Ayah? getNextAyah(Ayah ayah) => ayahByGlobalId[ayah.globalId + 1];

  Ayah? getPreviousAyah(Ayah ayah) => ayahByGlobalId[ayah.globalId - 1];

  List<MutashabihaMatch> getMutashabihat(int globalId) => mutashabihat[globalId] ?? const [];

  /// Returns the first ayah of the next page (عفاف مرعي — جسر الربط بين الصفحات).
  Ayah? getNextPageBridgeAyah(int page) {
    if (page >= 604) return null;
    final nextAyahs = getPageAyahs(page + 1);
    return nextAyahs.isNotEmpty ? nextAyahs.first : null;
  }

  /// Finds meaningful words repeated 2+ times within the same page (Visual Verbal Links — أمل ثابت / عفاف مرعي).
  Set<String> repeatedNormalizedWordsOnPage(int page) {
    const stopWords = {
      'في', 'من', 'الي', 'علي', 'عن', 'ان', 'لا', 'ما', 'وما', 'ولا', 'هو',
      'هم', 'لهم', 'بما', 'له', 'به', 'لكم', 'انتم', 'الذي', 'الذين', 'التي',
      'كان', 'كانوا', 'قال', 'قالوا', 'انهم', 'عليهم', 'فيها', 'منهم', 'عند',
      'او', 'ثم', 'بل', 'قد', 'لم', 'لن', 'اذا', 'اذ', 'كل', 'حتي', 'فان',
      'وان', 'فلا', 'يا', 'ايها', 'ذلك', 'تلك', 'هذا', 'هذه', 'انه', 'اني',
      'انا', 'نحن', 'لك', 'بك', 'منك', 'فيك', 'عليك', 'اليك', 'بين', 'غير',
    };
    final counts = <String, int>{};
    for (final ayah in getPageAyahs(page)) {
      final seenInAyah = <String>{};
      for (final w in ayah.normalizedWords) {
        if (w.length < 3 || stopWords.contains(w)) continue;
        seenInAyah.add(w);
      }
      for (final w in seenInAyah) {
        counts[w] = (counts[w] ?? 0) + 1;
      }
    }
    return counts.entries.where((e) => e.value >= 2).map((e) => e.key).toSet();
  }

  /// Auto-divides a page into visual semantic chunks (3-4 ayahs per chunk or at Surah/Hizb boundaries)
  /// inspired by أميرة يسري & أمل ثابت visual page mapping.
  List<List<Ayah>> getPageVisualChunks(int page) {
    final ayahs = getPageAyahs(page);
    if (ayahs.isEmpty) return const [];
    final chunks = <List<Ayah>>[];
    var current = <Ayah>[];

    for (final ayah in ayahs) {
      final shouldBreak = current.isNotEmpty &&
          (current.last.surahNumber != ayah.surahNumber ||
              current.last.hizbQuarter != ayah.hizbQuarter ||
              current.length >= 4 ||
              (current.fold<int>(0, (s, a) => s + a.uthmaniWords.length) >= 42));
      if (shouldBreak) {
        chunks.add(current);
        current = [];
      }
      current.add(ayah);
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  /// Page summary header string (e.g. "سورة البقرة — الجزء ١").
  String pageHeaderTitle(int page) {
    final ayahs = getPageAyahs(page);
    if (ayahs.isEmpty) return 'صفحة $page';
    final surahNums = ayahs.map((a) => a.surahNumber).toSet().toList();
    if (surahNums.length == 1) {
      return getSurah(surahNums.first).arabicName;
    }
    return '${getSurah(surahNums.first).cleanName} • ${getSurah(surahNums.last).cleanName}';
  }

  int pageJuz(int page) {
    final ayahs = getPageAyahs(page);
    return ayahs.isNotEmpty ? ayahs.first.juz : 1;
  }

  int pageHizb(int page) {
    final ayahs = getPageAyahs(page);
    if (ayahs.isEmpty) return 1;
    return ((ayahs.first.hizbQuarter - 1) ~/ 4) + 1;
  }

  /// Instant offline Arabic search across all 6,236 ayahs and 114 surah names.
  List<Ayah> searchAyahs(String query, {int limit = 50}) {
    final q = ArabicMatcher.normalize(query);
    if (q.length < 2) return const [];
    final results = <Ayah>[];
    for (final ayah in allAyahs) {
      if (ayah.textNormalized.contains(q)) {
        results.add(ayah);
        if (results.length >= limit) break;
      }
    }
    return results;
  }
}
