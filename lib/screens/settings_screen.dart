import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/quran_models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/visual_imagery_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _geminiKeyCtrl;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _geminiKeyCtrl = TextEditingController(text: context.read<AppState>().geminiApiKey);
  }

  @override
  void dispose() {
    _geminiKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات والقراء والذكاء الاصطناعي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // 1. Reciters Selection & Offline Surah Download Manager (All 114 Surahs!)
          const Text('١. القرّاء المفضّلون (كامل المصحف ١١٤ سورة):', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ...ReciterInfo.catalog.map((r) {
                  final selected = state.selectedReciter.id == r.id;
                  return ListTile(
                    leading: Icon(
                      selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: selected ? const Color(0xFF059669) : Colors.grey,
                    ),
                    title: Text(r.arabicName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    subtitle: Text(r.subtitle, style: const TextStyle(fontSize: 11.5)),
                    trailing: r.isFeaturedUserPick
                        ? const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 20)
                        : null,
                    onTap: () => state.setReciter(r.id),
                  );
                }),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_for_offline_rounded, color: Color(0xFF065F46)),
                  title: Text('مدير تحميل السور أوفلاين (${state.selectedReciter.arabicName})',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: const Text('حمّل أي سورة من السور الـ ١١٤ لتعمل بالتلقين والتكرار بدون إنترنت'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => _showOfflineSurahDownloader(context, state),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Gemini AI Tajweed & Visual Links Setup
          const Text('٢. الذكاء الاصطناعي الصوتي للتجويد والروابط (Gemini AI):', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'كل ميزات المصحف البصري، التجويد الملون، الخطط، الألعاب، التسميع الكتابي والصوتي المباشر تعمل أوفلاين ومجاناً. وللحصول على تقييم صوتي عميق لأحكام التجويد والحركات وتوليد خرائط الروابط بالذكاء الاصطناعي، أضف مفتاح Google AI Studio المجاني هنا:',
                    style: TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _geminiKeyCtrl,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'مفتاح Gemini API (من aistudio.google.com)',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureKey ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                        onPressed: () => setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () async {
                      await state.setGeminiApiKey(_geminiKeyCtrl.text);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم حفظ مفتاح Gemini AI بنجاح')),
                        );
                      }
                    },
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('حفظ المفتاح'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Visual Mushaf Appearance
          const Text('٣. مظهر المصحف البصري والتطبيق:', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: MushafVisualTheme.values.map((t) {
                      return ChoiceChip(
                        selected: state.mushafTheme == t,
                        label: Text(MushafPalette.themeLabel(t)),
                        onSelected: (_) => state.setMushafTheme(t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Text('حجم الخط القرآني العثماني: ${state.mushafFontSize.round()}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Slider(
                    value: state.mushafFontSize,
                    min: 18,
                    max: 34,
                    divisions: 16,
                    onChanged: state.setMushafFontSize,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Backup & Restore Progress (Export/Import JSON)
          const Text('٤. النسخ الاحتياطي والاستعادة (حماية إنجازك):', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_rounded, color: Color(0xFF065F46)),
                  title: const Text('تصدير ومشاركة نسخة احتياطية كاملة (JSON)'),
                  subtitle: const Text('تحفظ خطتك، مساراتك، إتقان الـ ٦٠٤ صفحة، روابطك الشخصية، وبنك الأخطاء'),
                  onTap: () async {
                    final jsonStr = await state.exportBackup();
                    await Share.share(jsonStr, subject: 'نسخة احتياطية — تطبيق صاحب القرآن');
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded, color: Color(0xFF0284C7)),
                  title: const Text('استعادة نسخة احتياطية (لصق JSON)'),
                  onTap: () => _showImportDialog(context, state),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. Visual Makhaarij Reference Quick Access
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.graphic_eq_rounded, color: Color(0xFFB45309)),
              title: const Text('الدليل البصري لمخارج الحروف والمدود', style: TextStyle(fontWeight: FontWeight.w800)),
              childrenPadding: const EdgeInsets.all(14),
              children: const [TajweedMakhaarijVisualChart()],
            ),
          ),
          const SizedBox(height: 16),

          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/images/app_icon.png', width: 52, height: 52),
                ),
                const SizedBox(height: 6),
                const Text('صاحب القرآن — الإصدار ١.٠', style: TextStyle(fontWeight: FontWeight.w800)),
                const Text(
                  'مصحف بصري متكامل • خطط مرنة متعددة المسارات • تحفيظ سماعي وبصري وتخيلي وكتابي ولمسي وذكاء اصطناعي',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOfflineSurahDownloader(BuildContext context, AppState state) {
    final reciter = state.selectedReciter;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'تحميل السور أوفلاين — ${reciter.arabicName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: state.quran.surahs.length,
                itemBuilder: (_, i) {
                  final s = state.quran.surahs[i];
                  return FutureBuilder<bool>(
                    future: state.audio.isSurahCached(reciter, s.number),
                    builder: (_, snap) {
                      final cached = snap.data ?? false;
                      return ListTile(
                        leading: CircleAvatar(radius: 16, child: Text('${s.number}', style: const TextStyle(fontSize: 11))),
                        title: Text(s.arabicName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${s.ayahCount} آية • ص ${s.startPage}–${s.endPage}'),
                        trailing: cached
                            ? const Icon(Icons.check_circle_rounded, color: Color(0xFF059669))
                            : IconButton(
                                icon: const Icon(Icons.download_rounded),
                                onPressed: () async {
                                  final ok = await state.audio.downloadSurahOffline(reciter, s.number);
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(content: Text(ok ? 'تم تحميل ${s.arabicName} بنجاح' : 'تعذر التحميل')),
                                    );
                                  }
                                },
                              ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showImportDialog(BuildContext context, AppState state) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة النسخة الاحتياطية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'الصق نص النسخة الاحتياطية (JSON) هنا...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data?.text != null) ctrl.text = data!.text!;
              },
              icon: const Icon(Icons.paste_rounded, size: 17),
              label: const Text('لصق من الحافظة'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              try {
                await state.importBackup(ctrl.text);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('تمت استعادة بياناتك وخطتك بنجاح!')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('تنسيق النسخة الاحتياطية غير صحيح')),
                  );
                }
              }
            },
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
  }
}
