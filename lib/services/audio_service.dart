import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/quran_models.dart';

enum AudioRepeatMode {
  normal,           // تلاوة متصلة عادية
  ayahRepeat,       // تكرار كل آية N مرة + سكتة للترديد
  rangeLoop,        // تكرار المقطع كاملاً M مرة
  cumulativeChain,  // التثبيت التراكمي (آية ١ ثم ٢ ثم ١+٢ ثم ٣ ثم ١+٢+٣ — منهج الشيماء الجندي ومكين)
}

/// Multi-reciter Quran Audio & Memorization Chaining Engine.
/// Supports ALL 5 user reciters (Hassan Saleh, Yasser Al-Dosari, Haitham Al-Dukhin,
/// Khalifa Al-Tunaiji, Nasser Al-Qatami) + Ayman Suwaid & Husary Muallim,
/// with exact millisecond ayah timing from mp3quran.net, EveryAyah fallback,
/// local offline caching, echo-pause silence, and cumulative chaining!
class QuranAudioService extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  final Map<String, Map<int, AyahTiming>> _timingMemoryCache = {};

  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isDownloading = false;
  double _downloadProgress = 0;
  String? _statusMessage;
  int? _currentSurah;
  int? _currentAyah;
  double _speed = 1.0;
  int _ayahRepeatCount = 1;
  int _passageRepeatCount = 1;
  int _echoPauseSeconds = 0;
  AudioRepeatMode _repeatMode = AudioRepeatMode.normal;
  int _playbackSessionToken = 0;

  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String? get statusMessage => _statusMessage;
  int? get currentSurah => _currentSurah;
  int? get currentAyah => _currentAyah;
  double get speed => _speed;
  int get ayahRepeatCount => _ayahRepeatCount;
  int get passageRepeatCount => _passageRepeatCount;
  int get echoPauseSeconds => _echoPauseSeconds;
  AudioRepeatMode get repeatMode => _repeatMode;

  Future<Directory> _cacheDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'quran_audio_cache'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _surahFile(ReciterInfo reciter, int surah) async {
    final dir = await _cacheDir();
    final s = surah.toString().padLeft(3, '0');
    return File(p.join(dir.path, '${reciter.id}_s$s.mp3'));
  }

  Future<File> _timingFile(ReciterInfo reciter, int surah) async {
    final dir = await _cacheDir();
    return File(p.join(dir.path, '${reciter.id}_timing_s$surah.json'));
  }

  Future<bool> isSurahCached(ReciterInfo reciter, int surah) async {
    final f = await _surahFile(reciter, surah);
    return await f.exists() && await f.length() > 10000;
  }

  void setSpeed(double s) {
    _speed = s.clamp(0.65, 1.5);
    _player.setSpeed(_speed);
    notifyListeners();
  }

  void setAyahRepeatCount(int count) {
    _ayahRepeatCount = count.clamp(1, 20);
    notifyListeners();
  }

  void setPassageRepeatCount(int count) {
    _passageRepeatCount = count.clamp(1, 20);
    notifyListeners();
  }

  void setEchoPauseSeconds(int sec) {
    _echoPauseSeconds = sec.clamp(0, 12);
    notifyListeners();
  }

  void setAudioRepeatMode(AudioRepeatMode mode) {
    _repeatMode = mode;
    notifyListeners();
  }

  /// Fetches and caches exact millisecond ayah timings for a surah from mp3quran.net.
  Future<Map<int, AyahTiming>> getSurahTimings(ReciterInfo reciter, int surah) async {
    final cacheKey = '${reciter.id}_$surah';
    if (_timingMemoryCache.containsKey(cacheKey)) {
      return _timingMemoryCache[cacheKey]!;
    }

    final file = await _timingFile(reciter, surah);
    if (await file.exists()) {
      try {
        final raw = json.decode(await file.readAsString()) as List<dynamic>;
        final map = <int, AyahTiming>{};
        for (final item in raw) {
          final t = AyahTiming.fromJson(item as Map<String, dynamic>);
          map[t.ayahNumber] = t;
        }
        if (map.isNotEmpty) {
          _timingMemoryCache[cacheKey] = map;
          return map;
        }
      } catch (_) {}
    }

    try {
      final uri = Uri.parse(
        'https://www.mp3quran.net/api/v3/ayat_timing?surah=$surah&read=${reciter.mp3QuranReadId}',
      );
      final resp = await http.get(uri, headers: {'User-Agent': 'SahibAlQuran/1.0'}).timeout(
        const Duration(seconds: 12),
      );
      if (resp.statusCode == 200) {
        final list = json.decode(resp.body) as List<dynamic>;
        final map = <int, AyahTiming>{};
        for (final item in list) {
          final t = AyahTiming.fromJson(item as Map<String, dynamic>);
          map[t.ayahNumber] = t;
        }
        if (map.isNotEmpty) {
          await file.writeAsString(resp.body);
          _timingMemoryCache[cacheKey] = map;
          return map;
        }
      }
    } catch (_) {}
    return const {};
  }

  /// Downloads entire surah MP3 + timing JSON locally for 100% offline listening!
  Future<bool> downloadSurahOffline(ReciterInfo reciter, int surah) async {
    _isDownloading = true;
    _downloadProgress = 0.05;
    _statusMessage = 'جارٍ تحميل السورة للاستماع بدون إنترنت...';
    notifyListeners();

    try {
      await getSurahTimings(reciter, surah);
      final file = await _surahFile(reciter, surah);
      final req = http.Request('GET', Uri.parse(reciter.surahMp3Url(surah)));
      req.headers['User-Agent'] = 'SahibAlQuran/1.0';
      final streamed = await req.send().timeout(const Duration(seconds: 45));
      if (streamed.statusCode != 200) {
        throw Exception('HTTP ${streamed.statusCode}');
      }
      final total = streamed.contentLength ?? 0;
      int received = 0;
      final sink = file.openWrite();
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          _downloadProgress = (received / total).clamp(0.05, 0.99);
          notifyListeners();
        }
      }
      await sink.close();
      _downloadProgress = 1.0;
      _statusMessage = 'تم حفظ السورة على جهازك بنجاح';
      _isDownloading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _statusMessage = 'تعذّر التحميل (تأكد من الاتصال بالإنترنت)';
      _isDownloading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> stop() async {
    _playbackSessionToken++;
    _isPlaying = false;
    _isLoading = false;
    _statusMessage = null;
    try {
      await _player.stop();
    } catch (_) {}
    notifyListeners();
  }

  /// Plays a single ayah (or repeats it) using exact timing clip or EveryAyah direct MP3!
  Future<void> playAyah(ReciterInfo reciter, Ayah ayah, {int? repeats}) async {
    await playAyahRange(
      reciter: reciter,
      ayahs: [ayah],
      ayahRepeats: repeats ?? _ayahRepeatCount,
      passageRepeats: 1,
      mode: AudioRepeatMode.ayahRepeat,
    );
  }

  /// Plays a list of ayahs with full smart repetition, echo pause, or cumulative chaining!
  Future<void> playAyahRange({
    required ReciterInfo reciter,
    required List<Ayah> ayahs,
    int? ayahRepeats,
    int? passageRepeats,
    AudioRepeatMode? mode,
    int? echoPauseSec,
  }) async {
    if (ayahs.isEmpty) return;
    final token = ++_playbackSessionToken;
    final aRep = ayahRepeats ?? _ayahRepeatCount;
    final pRep = passageRepeats ?? _passageRepeatCount;
    final activeMode = mode ?? _repeatMode;
    final echoSec = echoPauseSec ?? _echoPauseSeconds;

    _isLoading = true;
    _isPlaying = true;
    _statusMessage = 'جارٍ تجهيز تلاوة ${reciter.arabicName}...';
    notifyListeners();

    try {
      // Build exact execution schedule of ayahs according to chosen memorization mode!
      final sequence = <Ayah>[];
      if (activeMode == AudioRepeatMode.cumulativeChain) {
        // التثبيت التراكمي: لكل آية كررها aRep ثم اربط من بداية المقطع حتى هذه الآية!
        for (int i = 0; i < ayahs.length; i++) {
          for (int r = 0; r < aRep; r++) {
            sequence.add(ayahs[i]);
          }
          if (i > 0) {
            for (int k = 0; k <= i; k++) {
              sequence.add(ayahs[k]);
            }
          }
        }
        // Final full passage linkage repetitions
        for (int pIdx = 1; pIdx < pRep; pIdx++) {
          sequence.addAll(ayahs);
        }
      } else {
        for (int pIdx = 0; pIdx < pRep; pIdx++) {
          for (final a in ayahs) {
            final reps = activeMode == AudioRepeatMode.normal ? 1 : aRep;
            for (int r = 0; r < reps; r++) {
              sequence.add(a);
            }
          }
        }
      }

      // Preload timings per involved surah
      final timingsBySurah = <int, Map<int, AyahTiming>>{};
      for (final s in ayahs.map((e) => e.surahNumber).toSet()) {
        timingsBySurah[s] = await getSurahTimings(reciter, s);
      }

      for (int idx = 0; idx < sequence.length; idx++) {
        if (token != _playbackSessionToken) return;
        final ayah = sequence[idx];
        _currentSurah = ayah.surahNumber;
        _currentAyah = ayah.numberInSurah;
        _isLoading = true;
        _statusMessage = 'تلاوة ${reciter.arabicName} • آية ${ayah.numberInSurah} (${idx + 1}/${sequence.length})';
        notifyListeners();

        final played = await _playSingleClip(
          reciter: reciter,
          ayah: ayah,
          timing: timingsBySurah[ayah.surahNumber]?[ayah.numberInSurah],
          token: token,
        );
        if (!played || token != _playbackSessionToken) break;

        if (echoSec > 0 && idx < sequence.length - 1) {
          _statusMessage = 'سكتة الترديد ($echoSec ث) — ردّد الآية الآن بصوتك';
          notifyListeners();
          await Future.delayed(Duration(seconds: echoSec));
          if (token != _playbackSessionToken) return;
        }
      }
    } catch (e) {
      _statusMessage = 'تعذّر تشغيل الصوت — تأكد من الاتصال أو حمّل السورة أوفلاين';
    } finally {
      if (token == _playbackSessionToken) {
        _isPlaying = false;
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> _playSingleClip({
    required ReciterInfo reciter,
    required Ayah ayah,
    required AyahTiming? timing,
    required int token,
  }) async {
    try {
      AudioSource source;
      final cachedSurah = await _surahFile(reciter, ayah.surahNumber);
      final hasCachedSurah = await cachedSurah.exists() && await cachedSurah.length() > 10000;

      if (timing != null && timing.endMs > timing.startMs) {
        final baseSource = hasCachedSurah
            ? AudioSource.file(cachedSurah.path)
            : AudioSource.uri(Uri.parse(reciter.surahMp3Url(ayah.surahNumber)));
        source = ClippingAudioSource(
          child: baseSource,
          start: Duration(milliseconds: timing.startMs),
          end: Duration(milliseconds: timing.endMs + 250),
        );
      } else if (reciter.everyAyahFolder != null) {
        final url = reciter.everyAyahUrl(ayah.surahNumber, ayah.numberInSurah)!;
        source = AudioSource.uri(Uri.parse(url));
      } else {
        source = hasCachedSurah
            ? AudioSource.file(cachedSurah.path)
            : AudioSource.uri(Uri.parse(reciter.surahMp3Url(ayah.surahNumber)));
      }

      if (token != _playbackSessionToken) return false;
      await _player.setAudioSource(source);
      await _player.setSpeed(_speed);
      _isLoading = false;
      notifyListeners();

      final completer = Completer<void>();
      late StreamSubscription<PlayerState> sub;
      sub = _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          if (!completer.isCompleted) completer.complete();
        }
      });

      await _player.play();

      // Poll/race completion against session cancellation
      while (!completer.isCompleted) {
        if (token != _playbackSessionToken) {
          await sub.cancel();
          return false;
        }
        await Future.delayed(const Duration(milliseconds: 120));
      }
      await sub.cancel();
      return token == _playbackSessionToken;
    } catch (_) {
      // Fallback to EveryAyah if available
      if (reciter.everyAyahFolder != null && token == _playbackSessionToken) {
        try {
          final url = reciter.everyAyahUrl(ayah.surahNumber, ayah.numberInSurah)!;
          await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
          await _player.setSpeed(_speed);
          _isLoading = false;
          notifyListeners();
          final done = _player.playerStateStream
              .firstWhere((s) => s.processingState == ProcessingState.completed);
          await _player.play();
          await done;
          return token == _playbackSessionToken;
        } catch (_) {}
      }
      return false;
    }
  }

  /// Play a locally recorded file (for "Record & Compare with Sheikh" — محفظ الوحيين!).
  Future<void> playLocalRecording(String filePath) async {
    _playbackSessionToken++;
    _isPlaying = true;
    _statusMessage = 'تشغيل تسجيلك الصوتي للمقارنة...';
    notifyListeners();
    try {
      await _player.setAudioSource(AudioSource.file(filePath));
      await _player.setSpeed(1.0);
      final done = _player.playerStateStream
          .firstWhere((s) => s.processingState == ProcessingState.completed);
      await _player.play();
      await done;
    } catch (_) {}
    _isPlaying = false;
    _statusMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}
