import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_database.dart';
import '../data/backend_api.dart';
import '../data/backup_service.dart';
import '../data/export_service.dart';
import '../data/secure_store.dart';
import '../data/sqlite_repositories.dart';
import '../domain/entities.dart';
import '../domain/errors.dart';
import '../domain/report.dart';
import '../domain/repositories.dart';
import '../domain/usecases.dart';

// ---------- инфраструктура ----------

final secureStoreProvider = Provider<SecureStore>((_) => SecureStore());

final appDatabaseProvider =
    Provider<AppDatabase>((ref) => AppDatabase(ref.watch(secureStoreProvider)));

final machineRepoProvider = Provider<MachineRepository>(
    (ref) => SqliteMachineRepository(ref.watch(appDatabaseProvider)));

final categoryRepoProvider = Provider<CategoryRepository>(
    (ref) => SqliteCategoryRepository(ref.watch(appDatabaseProvider)));

final operationRepoProvider = Provider<OperationRepository>(
    (ref) => SqliteOperationRepository(ref.watch(appDatabaseProvider)));

final backendApiProvider =
    Provider<BackendApi>((ref) => BackendApi(ref.watch(secureStoreProvider)));

final backupServiceProvider = Provider<BackupService>(
    (ref) => BackupService(ref.watch(appDatabaseProvider)));

final exportServiceProvider = Provider<ExportService>((_) => ExportService());

// ---------- use cases ----------

final saveExpenseProvider =
    Provider((ref) => SaveExpense(ref.watch(operationRepoProvider)));
final deleteOperationProvider =
    Provider((ref) => DeleteOperation(ref.watch(operationRepoProvider)));
final saveMachineProvider =
    Provider((ref) => SaveMachine(ref.watch(machineRepoProvider)));
final setMachineActiveProvider =
    Provider((ref) => SetMachineActive(ref.watch(machineRepoProvider)));
final manageCategoriesProvider =
    Provider((ref) => ManageCategories(ref.watch(categoryRepoProvider)));
final buildMachineReportProvider =
    Provider((ref) => BuildMachineReport(ref.watch(operationRepoProvider)));
final buildSummaryReportProvider = Provider((ref) => BuildSummaryReport(
      ref.watch(operationRepoProvider),
      ref.watch(machineRepoProvider),
      ref.watch(categoryRepoProvider),
    ));
final syncUseCaseProvider = Provider((ref) => SyncBankOperations(
      ref.watch(machineRepoProvider),
      ref.watch(operationRepoProvider),
      ref.watch(backendApiProvider),
    ));

// ---------- данные ----------

/// Увеличивается после любой записи в БД — все списки перечитываются.
final dataVersionProvider = StateProvider<int>((_) => 0);

void bumpData(WidgetRef ref) =>
    ref.read(dataVersionProvider.notifier).state++;

final machinesProvider = FutureProvider<List<Machine>>((ref) {
  ref.watch(dataVersionProvider);
  return ref.watch(machineRepoProvider).all();
});

final categoriesProvider = FutureProvider<List<Category>>((ref) {
  ref.watch(dataVersionProvider);
  return ref.watch(categoryRepoProvider).all();
});

final operationFilterProvider =
    StateProvider<OperationFilter>((_) => const OperationFilter());

final operationsProvider = FutureProvider<List<Operation>>((ref) {
  ref.watch(dataVersionProvider);
  final filter = ref.watch(operationFilterProvider);
  return ref.watch(operationRepoProvider).list(filter);
});

/// Операции текущего месяца (для сводки на главном экране).
final monthOperationsProvider = FutureProvider<List<Operation>>((ref) {
  ref.watch(dataVersionProvider);
  final period = Period.currentMonth(DateTime.now());
  return ref
      .watch(operationRepoProvider)
      .list(OperationFilter(period: period));
});

// ---------- отчёты ----------

final reportPeriodProvider =
    StateProvider<Period>((_) => Period.currentMonth(DateTime.now()));

final summaryReportProvider = FutureProvider<SummaryReport>((ref) {
  ref.watch(dataVersionProvider);
  final period = ref.watch(reportPeriodProvider);
  return ref.watch(buildSummaryReportProvider)(period);
});

final machineReportProvider =
    FutureProvider.family<MachineReport, int>((ref, machineId) async {
  ref.watch(dataVersionProvider);
  final period = ref.watch(reportPeriodProvider);
  final machine = await ref.watch(machineRepoProvider).byId(machineId);
  if (machine == null) throw ValidationException('Аппарат не найден');
  return ref.watch(buildMachineReportProvider)(machine, period);
});

// ---------- черновик расхода (NFR-06) ----------

class ExpenseDraft {
  final int? categoryId;
  final int machineId; // 0 — без привязки
  final String amount;
  final DateTime? date;
  final String note;
  const ExpenseDraft({
    this.categoryId,
    this.machineId = 0,
    this.amount = '',
    this.date,
    this.note = '',
  });

  ExpenseDraft copyWith({
    int? categoryId,
    int? machineId,
    String? amount,
    DateTime? date,
    String? note,
  }) =>
      ExpenseDraft(
        categoryId: categoryId ?? this.categoryId,
        machineId: machineId ?? this.machineId,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        note: note ?? this.note,
      );
}

/// Живёт, пока работает приложение: введённые, но не сохранённые данные
/// не теряются при сворачивании или уходе с экрана.
final expenseDraftProvider =
    StateProvider<ExpenseDraft>((_) => const ExpenseDraft());

// ---------- синхронизация с банком ----------

class SyncState {
  final bool running;
  final bool connected;
  final DateTime? lastSync;
  final String? error;
  final bool offline;
  final String? info;
  const SyncState({
    this.running = false,
    this.connected = false,
    this.lastSync,
    this.error,
    this.offline = false,
    this.info,
  });

  SyncState copyWith({
    bool? running,
    bool? connected,
    DateTime? lastSync,
    String? error,
    bool clearError = false,
    bool? offline,
    String? info,
    bool clearInfo = false,
  }) =>
      SyncState(
        running: running ?? this.running,
        connected: connected ?? this.connected,
        lastSync: lastSync ?? this.lastSync,
        error: clearError ? null : (error ?? this.error),
        offline: offline ?? this.offline,
        info: clearInfo ? null : (info ?? this.info),
      );
}

final syncProvider = StateNotifierProvider<SyncController, SyncState>(
    (ref) => SyncController(ref));

class SyncController extends StateNotifier<SyncState> {
  SyncController(this._ref) : super(const SyncState()) {
    _ready = _init();
  }

  final Ref _ref;
  late final Future<void> _ready;

  SecureStore get _store => _ref.read(secureStoreProvider);

  Future<void> _init() async {
    final last = await _store.lastSync();
    final connected = await _store.bankConnected();
    if (!mounted) return;
    state = state.copyWith(lastSync: last, connected: connected);
  }

  Future<void> setConnected(bool value) async {
    await _ready;
    await _store.setBankConnected(value);
    if (mounted) state = state.copyWith(connected: value);
  }

  /// Автосинхронизация при запуске: если прошло более 15 минут (FEAT-06-04).
  Future<void> syncIfStale() async {
    await _ready;
    if (!state.connected) return;
    final last = state.lastSync;
    if (last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 15)) {
      await sync();
    }
  }

  Future<void> sync() async {
    await _ready;
    if (state.running || !mounted) return;
    if (!state.connected) {
      state = state.copyWith(
          error: 'Банк не подключён. Подключите его в настройках.',
          clearInfo: true);
      return;
    }
    state = state.copyWith(running: true, clearError: true, clearInfo: true);
    try {
      final result = await _ref.read(syncUseCaseProvider)();
      final now = DateTime.now();
      await _store.write(SecureStore.kLastSync, now.toIso8601String());
      if (!mounted) return;
      state = state.copyWith(
        running: false,
        lastSync: now,
        offline: false,
        info: result.inserted == 0
            ? 'Новых операций нет'
            : 'Добавлено операций: ${result.inserted}',
      );
      _ref.read(dataVersionProvider.notifier).state++;
    } on SyncException catch (e) {
      if (!mounted) return;
      state =
          state.copyWith(running: false, error: e.message, offline: e.offline);
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
          running: false, error: 'Не удалось выполнить синхронизацию');
    }
  }

  /// Отключение банка: отзыв токена на backend (FEAT-06-02).
  Future<void> disconnect() async {
    await _ref.read(backendApiProvider).disconnectBank();
    await setConnected(false);
  }
}

// ---------- блокировка / первичная настройка ----------

enum GateStage { loading, setupPin, setupBank, locked, unlocked }

final gateProvider = StateNotifierProvider<GateController, GateStage>(
    (ref) => GateController(ref.watch(secureStoreProvider)));

class GateController extends StateNotifier<GateStage> {
  GateController(this._store) : super(GateStage.loading) {
    _init();
  }
  final SecureStore _store;

  Future<void> _init() async {
    final has = await _store.hasPin();
    if (mounted) state = has ? GateStage.locked : GateStage.setupPin;
  }

  Future<void> createPin(String pin) async {
    await _store.setPin(pin);
    if (mounted) state = GateStage.setupBank;
  }

  void finishSetup() => state = GateStage.unlocked;

  Future<bool> unlockWithPin(String pin) async {
    final ok = await _store.verifyPin(pin);
    if (ok && mounted) state = GateStage.unlocked;
    return ok;
  }

  void unlockByBiometrics() => state = GateStage.unlocked;
}
