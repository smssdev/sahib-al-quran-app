import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/app_state.dart';
import 'screens/home_dashboard_screen.dart';
import 'screens/plan_center_screen.dart';
import 'screens/practice_lab_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/visual_mushaf_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..initialize(),
      child: const SahibAlQuranApp(),
    ),
  );
}

class SahibAlQuranApp extends StatelessWidget {
  const SahibAlQuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'صاحب القرآن',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.buildTheme(dark: false),
      darkTheme: AppTheme.buildTheme(dark: true),
      themeMode: state.appDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: const _AppBootstrapShell(),
    );
  }
}

class _AppBootstrapShell extends StatelessWidget {
  const _AppBootstrapShell();

  static const List<Widget> _screens = [
    HomeDashboardScreen(),
    VisualMushafScreen(),
    PracticeLabScreen(),
    PlanCenterScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('حدث خطأ أثناء تحميل بيانات المصحف:\n${state.initError}'),
          ),
        ),
      );
    }

    if (!state.initialized) {
      return Scaffold(
        backgroundColor: const Color(0xFF023E2E),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset('assets/images/app_icon.png', width: 112, height: 112),
              ),
              const SizedBox(height: 18),
              const Text(
                'صاحب القرآن',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFDE68A),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'جارٍ تجهيز المصحف البصري الكامل (٦٠٤ صفحة) وأحكام التجويد...',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 20),
              const SizedBox(
                width: 180,
                child: LinearProgressIndicator(
                  backgroundColor: Colors.white24,
                  color: Color(0xFFFBBF24),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: state.selectedNavIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: state.selectedNavIndex,
        onDestinationSelected: state.setNavIndex,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'ورد اليوم',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'المصحف البصري',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology_rounded),
            label: 'التحفيظ والتثبيت',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'الخطة والتعاهد',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}
