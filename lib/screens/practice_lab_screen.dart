import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/arabic_matcher.dart';
import 'practice/auditory_chaining_tab.dart';
import 'practice/misbar_burhan_exam_tab.dart';
import 'practice/tactile_games_tab.dart';
import 'practice/visual_word_cumulative_tab.dart';
import 'practice/voice_ai_tasmee_tab.dart';
import 'practice/written_hifz_tab.dart';

/// «منظومة التحفيظ والتثبيت الهجينة الشاملة»
/// Unifies ALL 6 mastery modalities for ANY of the 604 pages of the entire Holy Quran:
/// 0. بصري + تخيلي + سماعي (كلمة بكلمة بالتراكم)
/// 1. التسميع الصوتي المباشر + معلم التجويد AI
/// 2. الحفظ باللمس التفاعلي (ترتيب / فراغات / ربط)
/// 3. الحفظ الكتابي ولوح الكتابة باليد
/// 4. التلقين السماعي والتراكمي (حسن صالح / الدوسري / القطامي...)
/// 5. اختبارات مسبار وبرهان الإتقان (عادل الجندي)
class PracticeLabScreen extends StatefulWidget {
  const PracticeLabScreen({super.key});

  @override
  State<PracticeLabScreen> createState() => _PracticeLabScreenState();
}

class _PracticeLabScreenState extends State<PracticeLabScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  int _lastSyncedTab = 0;
  int _selectedPage = 1;
  int _lastAppTargetPage = 1;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppState>();
    _selectedPage = st.practiceTargetPage;
    _lastAppTargetPage = _selectedPage;
    _lastSyncedTab = st.practiceInitialTab;
    _tabCtrl = TabController(length: 6, vsync: this, initialIndex: _lastSyncedTab.clamp(0, 5));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final st = context.watch<AppState>();
    if (st.practiceTargetPage != _lastAppTargetPage) {
      _lastAppTargetPage = st.practiceTargetPage;
      _selectedPage = st.practiceTargetPage;
    }
    if (st.practiceInitialTab != _lastSyncedTab) {
      _lastSyncedTab = st.practiceInitialTab;
      _tabCtrl.animateTo(_lastSyncedTab.clamp(0, 5));
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final header = state.quran.pageHeaderTitle(_selectedPage);

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => _showPageOrSurahPicker(context, state),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                children: [
                  const Text('منظومة التحفيظ والتثبيت', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(
                    '$header • ص ${ArabicMatcher.toArabicDigits(_selectedPage)} (انقر لتغيير الصفحة/السورة)',
                    style: const TextStyle(fontSize: 11, color: Color(0xFFFDE68A)),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_drop_down_rounded),
            ],
          ),
        ),
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: const Color(0xFFFBBF24),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_alt_rounded, size: 18), text: 'بصري+تخيلي'),
            Tab(icon: Icon(Icons.mic_rounded, size: 18), text: 'تسميع وتجويد AI'),
            Tab(icon: Icon(Icons.touch_app_rounded, size: 18), text: 'لمسي وتفاعلي'),
            Tab(icon: Icon(Icons.draw_rounded, size: 18), text: 'كتابي ولوح'),
            Tab(icon: Icon(Icons.headphones_rounded, size: 18), text: 'سماعي وتراكمي'),
            Tab(icon: Icon(Icons.workspace_premium_rounded, size: 18), text: 'برهان ومسبار'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          VisualWordCumulativeTab(page: _selectedPage),
          VoiceAiTasmeeTab(page: _selectedPage),
          TactileGamesTab(page: _selectedPage),
          WrittenHifzTab(page: _selectedPage),
          AuditoryChainingTab(page: _selectedPage),
          MisbarBurhanExamTab(page: _selectedPage),
        ],
      ),
    );
  }

  void _showPageOrSurahPicker(BuildContext context, AppState state) {
    final pageCtrl = TextEditingController(text: '$_selectedPage');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('اختر أي سورة أو صفحة من المصحف الكامل (٦٠٤ صفحة)', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: pageCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'رقم الصفحة (١ – ٦٠٤)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final p = int.tryParse(pageCtrl.text.trim());
                      if (p != null && p >= 1 && p <= 604) {
                        setState(() => _selectedPage = p);
                        Navigator.pop(ctx);
                      }
                    },
                    child: const Text('انتقال'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  itemCount: state.quran.surahs.length,
                  itemBuilder: (_, i) {
                    final s = state.quran.surahs[i];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(radius: 15, child: Text('${s.number}', style: const TextStyle(fontSize: 11))),
                      title: Text(s.arabicName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('ص ${s.startPage}–${s.endPage} • ${s.ayahCount} آية'),
                      onTap: () {
                        setState(() => _selectedPage = s.startPage);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
