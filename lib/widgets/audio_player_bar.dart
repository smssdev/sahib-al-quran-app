import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../services/audio_service.dart';

/// Reusable Smart Auditory Memorization Bar:
/// - Switch between the 5 user reciters (Hassan Saleh, Yasser Al-Dosari, Haitham Al-Dukhin,
///   Khalifa Al-Tunaiji, Nasser Al-Qatami) + Ayman Suwaid & Husary Muallim
/// - Toggle Normal / Ayah Repeat / Passage Loop / Cumulative Chaining (التثبيت التراكمي)
/// - Configure ayah repeats, echo pause seconds, playback speed, and 1-tap Offline Surah Download!
class SmartAudioPlayerBar extends StatelessWidget {
  final List<Ayah> targetAyahs;
  final int primarySurah;

  const SmartAudioPlayerBar({
    super.key,
    required this.targetAyahs,
    required this.primarySurah,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final reciter = state.selectedReciter;

    return AnimatedBuilder(
      animation: state.audio,
      builder: (context, _) {
        final audio = state.audio;
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF12231E) : const Color(0xFF043F2F),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (audio.statusMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      audio.statusMessage!,
                      style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (audio.isDownloading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: LinearProgressIndicator(
                      value: audio.downloadProgress,
                      backgroundColor: Colors.white24,
                      color: const Color(0xFFFBBF24),
                    ),
                  ),
                Row(
                  children: [
                    // Play / Stop Button
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: audio.isPlaying
                            ? const Color(0xFFDC2626)
                            : const Color(0xFFC89B3C),
                        foregroundColor: audio.isPlaying ? Colors.white : const Color(0xFF052E22),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: const Size(0, 38),
                      ),
                      onPressed: () {
                        if (audio.isPlaying) {
                          audio.stop();
                        } else {
                          audio.playAyahRange(reciter: reciter, ayahs: targetAyahs);
                        }
                      },
                      icon: audio.isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(audio.isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
                      label: Text(
                        audio.isPlaying ? 'إيقاف' : 'تلقين',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Reciter quick-picker pill
                    Expanded(
                      child: InkWell(
                        onTap: () => _showReciterAndRepeatSheet(context, state),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.headphones_rounded, color: Color(0xFFFDE68A), size: 17),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reciter.arabicName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${_modeShortLabel(audio.repeatMode)} • تكرار ×${audio.ayahRepeatCount} • ${audio.speed.toStringAsFixed(2)}x',
                                      style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.tune_rounded, color: Colors.white70, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Offline Surah Download button
                    IconButton(
                      tooltip: 'تحميل السورة للاستماع أوفلاين',
                      onPressed: audio.isDownloading
                          ? null
                          : () async {
                              final ok = await audio.downloadSurahOffline(reciter, primarySurah);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'تم تحميل السورة بصوت ${reciter.arabicName} للاستماع بدون إنترنت'
                                        : 'تعذّر التحميل — تحقق من اتصال الإنترنت'),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.download_for_offline_outlined, color: Color(0xFFFDE68A)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _modeShortLabel(AudioRepeatMode mode) {
    switch (mode) {
      case AudioRepeatMode.normal:
        return 'متصل';
      case AudioRepeatMode.ayahRepeat:
        return 'تكرار آية';
      case AudioRepeatMode.rangeLoop:
        return 'تكرار مقطع';
      case AudioRepeatMode.cumulativeChain:
        return 'ربط تراكمي';
    }
  }

  void _showReciterAndRepeatSheet(BuildContext context, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final audio = state.audio;
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'إعدادات التلقين الصوتي والتكرار التراكمي',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    const Text('اختر القارئ:', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ReciterInfo.catalog.map((r) {
                        final selected = state.selectedReciter.id == r.id;
                        return ChoiceChip(
                          selected: selected,
                          label: Text(r.arabicName),
                          avatar: r.isFeaturedUserPick
                              ? const Icon(Icons.star_rounded, size: 16, color: Color(0xFFD97706))
                              : null,
                          onSelected: (_) async {
                            await state.setReciter(r.id);
                            setModalState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    const Text('أسلوب التلقين السماعي:', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _modeChip(audio, AudioRepeatMode.normal, 'تلاوة متصلة', setModalState),
                        _modeChip(audio, AudioRepeatMode.ayahRepeat, 'تكرار كل آية', setModalState),
                        _modeChip(audio, AudioRepeatMode.rangeLoop, 'تكرار المقطع كاملاً', setModalState),
                        _modeChip(audio, AudioRepeatMode.cumulativeChain, 'الربط التراكمي (١ ← ٢ ← ١+٢)', setModalState),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _sliderRow(
                      label: 'تكرار كل آية: ${audio.ayahRepeatCount} مرات',
                      value: audio.ayahRepeatCount.toDouble(),
                      min: 1,
                      max: 10,
                      divisions: 9,
                      onChanged: (v) {
                        audio.setAyahRepeatCount(v.round());
                        setModalState(() {});
                      },
                    ),
                    _sliderRow(
                      label: 'تكرار المقطع كاملاً: ${audio.passageRepeatCount} مرات',
                      value: audio.passageRepeatCount.toDouble(),
                      min: 1,
                      max: 10,
                      divisions: 9,
                      onChanged: (v) {
                        audio.setPassageRepeatCount(v.round());
                        setModalState(() {});
                      },
                    ),
                    _sliderRow(
                      label: 'سكتة الترديد خلف الشيخ: ${audio.echoPauseSeconds} ثوانٍ',
                      value: audio.echoPauseSeconds.toDouble(),
                      min: 0,
                      max: 10,
                      divisions: 10,
                      onChanged: (v) {
                        audio.setEchoPauseSeconds(v.round());
                        setModalState(() {});
                      },
                    ),
                    _sliderRow(
                      label: 'سرعة التلاوة: ${audio.speed.toStringAsFixed(2)}x',
                      value: audio.speed,
                      min: 0.75,
                      max: 1.5,
                      divisions: 6,
                      onChanged: (v) {
                        audio.setSpeed(v);
                        setModalState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        audio.playAyahRange(reciter: state.selectedReciter, ayahs: targetAyahs);
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('بدء التلقين الصوتي الآن'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _modeChip(
    QuranAudioService audio,
    AudioRepeatMode mode,
    String label,
    void Function(void Function()) setModalState,
  ) {
    return ChoiceChip(
      selected: audio.repeatMode == mode,
      label: Text(label),
      onSelected: (_) {
        audio.setAudioRepeatMode(mode);
        setModalState(() {});
      },
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Slider(value: value, min: min, max: max, divisions: divisions, onChanged: onChanged),
      ],
    );
  }
}
