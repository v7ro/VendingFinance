import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'presentation/providers.dart';
import 'presentation/screens/home_shell.dart';
import 'presentation/screens/lock_screen.dart';
import 'presentation/screens/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru_RU');
  runApp(const ProviderScope(child: CoffeeFinanceApp()));
}

class CoffeeFinanceApp extends ConsumerStatefulWidget {
  const CoffeeFinanceApp({super.key});

  @override
  ConsumerState<CoffeeFinanceApp> createState() => _CoffeeFinanceAppState();
}

class _CoffeeFinanceAppState extends ConsumerState<CoffeeFinanceApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Автокопия при завершении сессии ввода, если были изменения
  /// (FEAT-05-03, NFR-04): приложение уходит в фон или закрывается.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _autoBackup();
    }
  }

  Future<void> _autoBackup() async {
    try {
      await ref.read(backupServiceProvider).autoBackupIfDirty();
    } catch (_) {
      // Сбой автокопии не должен мешать работе приложения.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6D4C41),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'ВендингФинанс',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF7F3EF),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: Color(0xFF3E2723),
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          margin: EdgeInsets.zero,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF6D4C41)),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF6D4C41),
          foregroundColor: Colors.white,
        ),
      ),
      home: const _GateRouter(),
    );
  }
}

/// Решает, что показать: настройку при первом запуске, блокировку или
/// основное приложение.
class _GateRouter extends ConsumerWidget {
  const _GateRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stage = ref.watch(gateProvider);
    return switch (stage) {
      GateStage.loading =>
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      GateStage.setupPin => SetupPinScreen(
          onCreated: (pin) => ref.read(gateProvider.notifier).createPin(pin),
        ),
      GateStage.setupBank => const SetupBankScreen(),
      GateStage.locked => const LockScreen(),
      GateStage.unlocked => const HomeShell(),
    };
  }
}
