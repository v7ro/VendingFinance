/// Нарушение бизнес-правил (валидация).
class ValidationException implements Exception {
  final String message;
  ValidationException(this.message);
  @override
  String toString() => message;
}

/// TID уже привязан к другому аппарату (FEAT-01-07).
class DuplicateTerminalException implements Exception {
  final String terminalId;
  final String? machineName;
  DuplicateTerminalException(this.terminalId, [this.machineName]);
  @override
  String toString() => machineName == null
      ? 'Терминал $terminalId уже привязан к другому аппарату'
      : 'Терминал $terminalId уже привязан к аппарату «$machineName»';
}

class CategoryInUseException implements Exception {
  @override
  String toString() => 'Нельзя удалить категорию: есть связанные операции';
}

/// Попытка изменить или удалить доход из банка (FEAT-02-05, 02-06).
class ReadOnlyOperationException implements Exception {
  @override
  String toString() => 'Доходы из банка нельзя изменять или удалять';
}

class SyncException implements Exception {
  final String message;
  final bool offline;
  SyncException(this.message, {this.offline = false});
  @override
  String toString() => message;
}
