import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/quran_models.dart';
import '../../providers/app_state.dart';
import '../../services/audio_service.dart';
import '../../widgets/tajweed_text.dart';

/// Tab 4: «التلقين السماعي والتثبيت التراكمي»
/// Full auditory memorization engine across all 604 pages with:
/// - Sheikh Hassan Saleh, Yasser Al-Dosari, Nasser Al-Qatami (+ Haitham Al-Dukhin, Khalifa Al-Tunaiji, etc.)
/// - 3 Preset Drills: New Hifz Echo, Golden Cumulative Chaining (1 -> 2 -> 1+2 -> 3 -> 1+2+3), Fast Near/Far Revision
/// - Custom ayah range, repeat counts, echo silence pause, speed, offline surah download, and Sard Counter!
class AuditoryChainingTab extends StatefulWidget {
  final int page;
  const AuditoryChainingTab({super.key, required this.page});

  @override
  State<AuditoryChainingTab> createState() => _AuditoryChainingTabState();
}

class _AuditoryChainingTabState extends State<AuditoryChainingTab> {
  int _startIdx = 0;
  int _endIdx = 4;
  int _sardCounter = 0;

  @override
  void didUpdateWidget(covariant AuditoryChainingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _startIdx = 0;
      _endIdx = 4;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pageAyahs = state.quran.getPageAyahs(widget.page);
    if (pageAyahs.isEmpty) return const Center(child: Text('لا توجد آيات'));

    final sIdx = _startIdx.clamp(0, pageAyahs.length - 1);
    final eIdx = _endIdx.clamp(sIdx, pageAyahs.length - 1);
    final selectedAyahs = pageAyahs.sublist(sIdx, eIdx + 1);
    final primarySurah = selectedAyahs.first.surahNumber;
    final reciter = state.selectedReciter;

    return AnimatedBuilder(
      animation: state.audio,
      builder: (context, _) {
        final audio = state.audio;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            // Reciter Selector Strip (Hassan Saleh, Yasser Al-Dosari, Nasser Al-Qatami first!)
            const Text('اختر القارئ للتلقين:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: ReciterInfo.catalog.map((r) {
                  final sel = reciter.id == r.id;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      selected: sel,
                      label: Text(r.arabicName),
                      onSelected: (_) => state.setReciter(r.id),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            // 3 Ready Auditory Mastery Presets!
            const Text('أوضاع التحفيظ السماعي الجاهزة:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 8),
            _presetCard(
              title: 'الربط التراكمي الذهبي (١ ← ٢ ← ١+٢ ← ٣ ← ١+٢+٣)',
              subtitle: 'يكرر كل آية ٣ مرات مع سكتة ٣ ثوانٍ للترديد ثم يربطها تراكمياً بما قبلها (الشيماء الجندي ومكين)',
              icon: Icons.layers_rounded,
              color: const Color(0xFF065F46),
              onRun: () {
                audio.setAudioRepeatMode(AudioRepeatMode.cumulativeChain);
                audio.setAyahRepeatCount(3);
                audio.setPassageRepeatCount(2);
                audio.setEchoPauseSeconds(3);
                audio.setSpeed(0.95);
                audio.playAyahRange(reciter: reciter, ayahs: selectedAyahs);
              },
            ),
            _presetCard(
              title: 'التلقين البطيء بالصدى (للحفظ الجديد وإتقان التجويد)',
              subtitle: 'سرعة ٠.٨٥× • تكرار كل آية ٥ مرات • سكتة ٥ ثوانٍ لترديدك خلف الشيخ',
              icon: Icons.record_voice_over_rounded,
              color: const Color(0xFFB45309),
              onRun: () {
                audio.setAudioRepeatMode(AudioRepeatMode.ayahRepeat);
                audio.setAyahRepeatCount(5);
                audio.setPassageRepeatCount(2);
                audio.setEchoPauseSeconds(5);
                audio.setSpeed(0.85);
                audio.playAyahRange(reciter: reciter, ayahs: selectedAyahs);
              },
            ),
            _presetCard(
              title: 'استماع المراجعة والربط السريع (للقريب والبعيد)',
              subtitle: 'سرد متصل للمقطع كاملاً ٣ مرات بسرعة ١.١٥× بدون سكتات لتثبيت النسق',
              icon: Icons.speed_rounded,
              color: const Color(0xFF0284C7),
              onRun: () {
                audio.setAudioRepeatMode(AudioRepeatMode.rangeLoop);
                audio.setAyahRepeatCount(1);
                audio.setPassageRepeatCount(3);
                audio.setEchoPauseSeconds(0);
                audio.setSpeed(1.15);
                audio.playAyahRange(reciter: reciter, ayahs: selectedAyahs);
              },
            ),
            const SizedBox(height: 10),

            // Custom Range + Playback Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: sIdx,
                            decoration: const InputDecoration(labelText: 'من آية', border: OutlineInputBorder(), isDense: true),
                            items: List.generate(
                              pageAyahs.length,
                              (i) => DropdownMenuItem(value: i, child: Text('آية ${pageAyahs[i].numberInSurah}')),
                            ),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _startIdx = v;
                                  if (_endIdx < v) _endIdx = v;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: eIdx,
                            decoration: const InputDecoration(labelText: 'إلى آية', border: OutlineInputBorder(), isDense: true),
                            items: List.generate(
                              pageAyahs.length - sIdx,
                              (off) {
                                final idx = sIdx + off;
                                return DropdownMenuItem(value: idx, child: Text('آية ${pageAyahs[idx].numberInSurah}'));
                              },
                            ),
                            onChanged: (v) {
                              if (v != null) setState(() => _endIdx = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (audio.statusMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF065F46).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(audio.statusMessage!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: audio.isPlaying ? Colors.red : const Color(0xFF065F46),
                            ),
                            onPressed: () {
                              if (audio.isPlaying) {
                                audio.stop();
                              } else {
                                audio.playAyahRange(reciter: reciter, ayahs: selectedAyahs);
                              }
                            },
                            icon: Icon(audio.isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded),
                            label: Text(audio.isPlaying ? 'إيقاف التلقين' : 'تشغيل المقطع المختار'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: audio.isDownloading
                              ? null
                              : () async {
                                  final ok = await audio.downloadSurahOffline(reciter, primarySurah);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(ok ? 'تم تحميل السورة أوفلاين بنجاح' : 'تعذر التحميل')),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('أوفلاين'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Live Ayah Follow-Along Text
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('الآيات المختارة مع التلوين التجويدي:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                    const SizedBox(height: 8),
                    ...selectedAyahs.map((a) {
                      final active = audio.isPlaying &&
                          audio.currentSurah == a.surahNumber &&
                          audio.currentAyah == a.numberInSurah;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: active ? const Color(0xFF059669).withValues(alpha: 0.14) : null,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active ? const Color(0xFF059669) : Colors.grey.withValues(alpha: 0.2),
                          ),
                        ),
                        child: SimpleTajweedRichText(tajweedText: a.textTajweed, fontSize: 22),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Big Tap Sard Counter
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFC89B3C).withValues(alpha: 0.2),
                  child: Text('$_sardCounter', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF92400E))),
                ),
                title: const Text('عدّاد الترديد والسرد السماعي', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('اضغط بعد كل دورة استماع وترديد لحفظ إنجازك'),
                trailing: FilledButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() => _sardCounter++);
                    if (_sardCounter % 3 == 0) {
                      state.recordPageEvaluation(page: widget.page, rating: 3, addedSard: 1);
                    }
                  },
                  child: const Text('+١ دورة'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _presetCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onRun,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11.5)),
        trailing: IconButton.filledTonal(
          onPressed: onRun,
          icon: Icon(Icons.play_arrow_rounded, color: color),
        ),
      ),
    );
  }
}
