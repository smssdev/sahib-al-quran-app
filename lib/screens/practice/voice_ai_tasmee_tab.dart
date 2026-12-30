import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../models/hifz_models.dart';
import '../../providers/app_state.dart';
import '../../services/arabic_matcher.dart';
import '../../services/gemini_tajweed_service.dart';
import '../../services/tajweed_engine.dart';

/// Tab 1: «التسميع الصوتي المباشر + معلم التجويد الذكي AI»
/// Hybrid AI Engine:
/// 1) Live Voice Tasmee (On-device Android SpeechRecognizer + ArabicMatcher streaming alignment)
///    with hidden verses revealed word-by-word in real time (Green/Orange/Red) + Mistake Logging!
/// 2) Record & Compare with Sheikh (محفظ الوحيين) + Gemini 2.5 Flash Audio Tajweed & Harakat Grading!
class VoiceAiTasmeeTab extends StatefulWidget {
  final int page;
  const VoiceAiTasmeeTab({super.key, required this.page});

  @override
  State<VoiceAiTasmeeTab> createState() => _VoiceAiTasmeeTabState();
}

class _VoiceAiTasmeeTabState extends State<VoiceAiTasmeeTab> {
  final SpeechToText _speech = SpeechToText();
  final AudioRecorder _recorder = AudioRecorder();

  bool _speechAvailable = false;
  bool _isListeningLive = false;
  bool _isRecordingFile = false;
  bool _hideUnrecited = true;
  bool _evaluateWithTajweed = true; // مع التجويد أو بدون تجويد برواية حفص عن عاصم
  bool _evaluatingGemini = false;

  int _startAyahIdx = 0;
  int _endAyahIdx = 2;

  String _liveTranscript = '';
  RecitationEvaluation? _liveEval;
  String? _recordedFilePath;
  GeminiTajweedReport? _geminiReport;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      final avail = await _speech.initialize(
        onStatus: (status) {
          if (mounted && (status == 'done' || status == 'notListening')) {
            setState(() => _isListeningLive = false);
          }
        },
        onError: (err) {
          if (mounted) {
            setState(() {
              _isListeningLive = false;
              _errorMsg = 'تنبيه التعرف الصوتي: ${err.errorMsg}';
            });
          }
        },
      );
      if (mounted) setState(() => _speechAvailable = avail);
    } catch (_) {}
  }

  @override
  void dispose() {
    _speech.stop();
    _recorder.dispose();
    super.dispose();
  }

  Future<bool> _ensureMicPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pageAyahs = state.quran.getPageAyahs(widget.page);
    if (pageAyahs.isEmpty) return const Center(child: Text('لا توجد آيات'));

    final sIdx = _startAyahIdx.clamp(0, pageAyahs.length - 1);
    final eIdx = _endAyahIdx.clamp(sIdx, pageAyahs.length - 1);
    final targetAyahs = pageAyahs.sublist(sIdx, eIdx + 1);
    final expectedDisplayWords = targetAyahs.expand((a) => a.uthmaniWords).toList();
    final expectedNormWords = targetAyahs.expand((a) => a.normalizedWords).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Range selector + Hide toggle
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('نطاق التسميع:', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: sIdx,
                        items: List.generate(
                          pageAyahs.length,
                          (i) => DropdownMenuItem(value: i, child: Text('من آية ${pageAyahs[i].numberInSurah}')),
                        ),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _startAyahIdx = v;
                              if (_endAyahIdx < v) _endAyahIdx = v;
                              _liveEval = null;
                              _liveTranscript = '';
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: eIdx,
                        items: List.generate(
                          pageAyahs.length - sIdx,
                          (offset) {
                            final idx = sIdx + offset;
                            return DropdownMenuItem(value: idx, child: Text('إلى آية ${pageAyahs[idx].numberInSurah}'));
                          },
                        ),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _endAyahIdx = v;
                              _liveEval = null;
                              _liveTranscript = '';
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('إخفاء الكلمات وكشفها تلقائياً أثناء تسميعك (وضع مكين وترتيل)'),
                  value: _hideUnrecited,
                  onChanged: (v) => setState(() => _hideUnrecited = v),
                ),
                const SizedBox(height: 6),
                const Text(
                  'نمط التصحيح بالذكاء الاصطناعي (برواية حفص عن عاصم):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.color_lens_rounded, size: 16),
                      label: Text('مع تصحيح التجويد', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.spellcheck_rounded, size: 16),
                      label: Text('حفظ فقط (بدون تجويد)', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {_evaluateWithTajweed},
                  onSelectionChanged: (s) => setState(() => _evaluateWithTajweed = s.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Section 1: LIVE AI Voice Tasmee (Auto-Reveal)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.mic_rounded, color: Color(0xFF065F46)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '١. التسميع الصوتي المباشر (كشف فوري للكلمات)',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                    if (_liveEval != null)
                      Chip(
                        backgroundColor: _liveEval!.accuracyPercent >= 85
                            ? const Color(0xFF059669).withValues(alpha: 0.16)
                            : Colors.orange.withValues(alpha: 0.16),
                        label: Text(
                          'دقة ${_liveEval!.accuracyPercent.round()}%',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                // Live Word Display Grid
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF10201C)
                        : const Color(0xFFFAF4E4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFC89B3C).withValues(alpha: 0.45)),
                  ),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 8,
                    children: [
                      for (int i = 0; i < expectedDisplayWords.length; i++)
                        _buildLiveWordPill(
                          word: expectedDisplayWords[i],
                          eval: _liveEval != null && i < _liveEval!.words.length
                              ? _liveEval!.words[i]
                              : null,
                        ),
                    ],
                  ),
                ),
                if (_liveTranscript.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'ما سمعه التطبيق: «$_liveTranscript»',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                  ),
                ],
                if (_errorMsg != null) ...[
                  const SizedBox(height: 6),
                  Text(_errorMsg!, style: const TextStyle(fontSize: 12, color: Colors.red)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _isListeningLive ? Colors.red : const Color(0xFF065F46),
                        ),
                        onPressed: () => _toggleLiveListening(
                          expectedDisplayWords: expectedDisplayWords,
                          expectedNormWords: expectedNormWords,
                        ),
                        icon: Icon(_isListeningLive ? Icons.stop_rounded : Icons.mic_rounded),
                        label: Text(_isListeningLive ? 'إيقاف وحساب النتيجة' : 'ابدأ التسميع المباشر'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_liveEval != null)
                      OutlinedButton.icon(
                        onPressed: () => _saveLiveResultToFsrs(state, targetAyahs),
                        icon: const Icon(Icons.save_alt_rounded, size: 18),
                        label: const Text('حفظ التقييم'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Section 2: Record & Compare with Sheikh + Gemini Multimodal Audio Tajweed Grader!
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: Color(0xFFB45309)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '٢. سجّل وقارن بالشيخ + تحليل التجويد الصوتي AI',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'أحكام التجويد في المقطع: ${TajweedEngine.summarizeRulesForPrompt(targetAyahs.first.textTajweed)}',
                  style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _isRecordingFile ? Colors.red : const Color(0xFFB45309),
                        ),
                        onPressed: _toggleAudioRecording,
                        icon: Icon(_isRecordingFile ? Icons.stop_circle_rounded : Icons.fiber_manual_record_rounded),
                        label: Text(_isRecordingFile ? 'إيقاف التسجيل' : 'سجّل تلاوتك'),
                      ),
                    ),
                    if (_recordedFilePath != null) ...[
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => state.audio.playLocalRecording(_recordedFilePath!),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('صوتك'),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => state.audio.playAyahRange(
                          reciter: state.selectedReciter,
                          ayahs: targetAyahs,
                          ayahRepeats: 1,
                          passageRepeats: 1,
                        ),
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: const Text('الشيخ'),
                      ),
                    ],
                  ],
                ),
                if (_recordedFilePath != null) ...[
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _evaluatingGemini
                        ? null
                        : () => _runGeminiAudioTajweed(state, targetAyahs),
                    icon: _evaluatingGemini
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.psychology_rounded),
                    label: Text(_evaluatingGemini
                        ? 'جارٍ استماع Gemini وتحليل التجويد والحركات...'
                        : 'تحليل التجويد والحركات عبر Gemini Audio AI'),
                  ),
                ],
                if (_geminiReport != null) ...[
                  const SizedBox(height: 12),
                  _buildGeminiReportCard(_geminiReport!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveWordPill({required String word, WordEvalResult? eval}) {
    final status = eval?.status ?? WordMatchStatus.pending;
    final hidden = _hideUnrecited && status == WordMatchStatus.pending;

    Color bg;
    Color? textColor;
    switch (status) {
      case WordMatchStatus.correct:
        bg = const Color(0xFF059669).withValues(alpha: 0.18);
        textColor = const Color(0xFF047857);
        break;
      case WordMatchStatus.close:
        bg = const Color(0xFFD97706).withValues(alpha: 0.22);
        textColor = const Color(0xFFB45309);
        break;
      case WordMatchStatus.missed:
        bg = Colors.red.withValues(alpha: 0.2);
        textColor = Colors.red.shade700;
        break;
      case WordMatchStatus.pending:
        bg = hidden ? Colors.grey.withValues(alpha: 0.26) : Colors.transparent;
        textColor = hidden ? Colors.transparent : null;
        break;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        word,
        style: TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: 23,
          color: textColor,
          height: 1.75,
        ),
      ),
    );
  }

  Future<void> _toggleLiveListening({
    required List<String> expectedDisplayWords,
    required List<String> expectedNormWords,
  }) async {
    if (_isListeningLive) {
      await _speech.stop();
      setState(() {
        _isListeningLive = false;
        _liveEval = ArabicMatcher.evaluateSequence(
          expectedDisplayWords: expectedDisplayWords,
          expectedNormalizedWords: expectedNormWords,
          spokenOrTypedRaw: _liveTranscript,
          isFinal: true,
        );
      });
      return;
    }

    final ok = await _ensureMicPermission();
    if (!ok) {
      setState(() => _errorMsg = 'يرجى منح صلاحية الميكروفون للتسميع الصوتي.');
      return;
    }

    if (!_speechAvailable) {
      await _initSpeech();
    }
    if (!_speechAvailable) {
      setState(() => _errorMsg = 'محرك التعرف الصوتي غير متوفر على هذا الجهاز؛ يمكنك استخدام التسجيل وتحليل Gemini AI بالأسفل.');
      return;
    }

    setState(() {
      _errorMsg = null;
      _liveTranscript = '';
      _liveEval = null;
      _isListeningLive = true;
    });

    await _speech.listen(
      localeId: 'ar_SA',
      listenOptions: SpeechListenOptions(partialResults: true, listenMode: ListenMode.dictation),
      listenFor: const Duration(minutes: 2),
      pauseFor: const Duration(seconds: 6),
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _liveTranscript = res.recognizedWords;
          _liveEval = ArabicMatcher.evaluateSequence(
            expectedDisplayWords: expectedDisplayWords,
            expectedNormalizedWords: expectedNormWords,
            spokenOrTypedRaw: _liveTranscript,
            isFinal: res.finalResult,
          );
        });
      },
    );
  }

  Future<void> _saveLiveResultToFsrs(AppState state, List<dynamic> targetAyahs) async {
    final eval = _liveEval;
    if (eval == null) return;
    final rating = eval.accuracyPercent >= 92
        ? 4
        : eval.accuracyPercent >= 78
            ? 3
            : eval.accuracyPercent >= 55
                ? 2
                : 1;
    await state.recordPageEvaluation(
      page: widget.page,
      rating: rating,
      accuracyPercent: eval.accuracyPercent,
      addedMistakes: eval.missedCount,
      addedSard: 1,
    );
    // Log top missed words into Mistake Bank automatically!
    int wordCursor = 0;
    for (final ayah in targetAyahs) {
      for (int wi = 0; wi < ayah.uthmaniWords.length; wi++) {
        if (wordCursor < eval.words.length && eval.words[wordCursor].status == WordMatchStatus.missed) {
          await state.logWordMistake(
            ayah: ayah,
            wordIndex: wi,
            wordText: ayah.uthmaniWords[wi],
            type: MistakeType.hifzForget,
            note: 'خطأ مرصود أثناء التسميع الصوتي المباشر',
          );
        }
        wordCursor++;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ دقة التسميع (${eval.accuracyPercent.round()}%) وتحديث جدول المراجعة وبنك الأخطاء!'),
        ),
      );
    }
  }

  Future<void> _toggleAudioRecording() async {
    if (_isRecordingFile) {
      final path = await _recorder.stop();
      setState(() {
        _isRecordingFile = false;
        _recordedFilePath = path;
      });
      return;
    }

    final ok = await _ensureMicPermission();
    if (!ok) {
      setState(() => _errorMsg = 'يرجى منح صلاحية الميكروفون للتسجيل.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final outPath = p.join(dir.path, 'tasmee_${DateTime.now().millisecondsSinceEpoch}.m4a');
    if (await File(outPath).exists()) await File(outPath).delete();

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 96000, sampleRate: 16000),
      path: outPath,
    );
    setState(() {
      _errorMsg = null;
      _geminiReport = null;
      _isRecordingFile = true;
    });
  }

  Future<void> _runGeminiAudioTajweed(AppState state, List<dynamic> targetAyahs) async {
    if (_recordedFilePath == null) return;
    setState(() {
      _evaluatingGemini = true;
      _errorMsg = null;
    });
    try {
      final surah = state.quran.getSurah(targetAyahs.first.surahNumber);
      final report = await GeminiTajweedService.evaluateRecitationAudio(
        apiKey: state.geminiApiKey,
        audioFilePath: _recordedFilePath!,
        expectedAyahs: targetAyahs.cast(),
        surahName: surah.arabicName,
        evaluateTajweed: _evaluateWithTajweed,
      );
      setState(() => _geminiReport = report);
      // Sync score into FSRS!
      final rating = report.overallScore >= 90 ? 4 : report.overallScore >= 75 ? 3 : report.overallScore >= 55 ? 2 : 1;
      await state.recordPageEvaluation(
        page: widget.page,
        rating: rating,
        accuracyPercent: report.overallScore.toDouble(),
      );
    } catch (e) {
      setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _evaluatingGemini = false);
    }
  }

  Widget _buildGeminiReportCard(GeminiTajweedReport r) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF065F46).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF065F46).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF059669)),
              const SizedBox(width: 8),
              Text(
                'تقرير معلم التجويد AI — الدرجة: ${r.overallScore}/100',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF065F46)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('الحفظ والمطابقة: ${r.hifzVerdict}', style: const TextStyle(fontSize: 13, height: 1.45)),
          if (r.harakatNotes.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('ملاحظات الحركات والتشكيل:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
            ...r.harakatNotes.map((n) => Text('• $n', style: const TextStyle(fontSize: 12.5))),
          ],
          if (r.tajweedNotes.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('ملاحظات أحكام التجويد:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
            ...r.tajweedNotes.map((n) => Text('• $n', style: const TextStyle(fontSize: 12.5))),
          ],
          const SizedBox(height: 8),
          Text(
            'نصيحة المعلم: ${r.sheikhAdvice}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFFB45309)),
          ),
          const SizedBox(height: 6),
          const Text(
            'ملاحظة علمية: هذا التحليل معين ذكي يومي ولا يغني عن العرض الدوري على شيخ مجاز.',
            style: TextStyle(fontSize: 10.5, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}
