// ignore_for_file: constant_identifier_names
/// Port of Tasks' src/Statuses (Status, StatusConfiguration, StatusRegistry).
library;

enum StatusType { TODO, DONE, IN_PROGRESS, ON_HOLD, CANCELLED, NON_TASK, EMPTY }

StatusType statusTypeFromName(String name) => StatusType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => StatusType.TODO,
    );

class Status {
  final String symbol;
  final String name;
  final String nextStatusSymbol;
  final bool availableAsCommand;
  final StatusType type;

  const Status(this.symbol, this.name, this.nextStatusSymbol,
      this.availableAsCommand, this.type);

  static const Status TODO = Status(' ', 'Todo', 'x', true, StatusType.TODO);
  static const Status DONE = Status('x', 'Done', ' ', true, StatusType.DONE);
  static const Status IN_PROGRESS =
      Status('/', 'In Progress', 'x', true, StatusType.IN_PROGRESS);
  static const Status CANCELLED =
      Status('-', 'Cancelled', ' ', true, StatusType.CANCELLED);
  static const Status EMPTY = Status('', 'EMPTY', '', true, StatusType.EMPTY);

  static Status createUnknownStatus(String symbol) =>
      Status(symbol, 'Unknown', 'x', false, StatusType.TODO);

  bool isCompleted() => type == StatusType.DONE;
  bool isCancelled() => type == StatusType.CANCELLED;

  bool identicalTo(Status other) =>
      symbol == other.symbol &&
      name == other.name &&
      nextStatusSymbol == other.nextStatusSymbol &&
      availableAsCommand == other.availableAsCommand &&
      type == other.type;

  @override
  String toString() => '[$symbol] $name ($type, next "$nextStatusSymbol")';
}

/// The statuses Tasks knows, in registration order.
class StatusRegistry {
  final List<Status> _statuses = [];

  /// The registry as the plugin builds it at load with default settings:
  /// core statuses (Todo, Done), then In Progress and Cancelled, then [custom].
  StatusRegistry({List<Status> custom = const []}) {
    for (final s in [
      Status.TODO,
      Status.DONE,
      Status.IN_PROGRESS,
      Status.CANCELLED,
      ...custom
    ]) {
      add(s);
    }
  }

  /// The registry as StatusSettings.applyToStatusRegistry builds it from the
  /// plugin's settings: exactly [statuses], in order, duplicates ignored.
  StatusRegistry.fromStatuses(List<Status> statuses) {
    for (final s in statuses) {
      add(s);
    }
  }

  List<Status> get registeredStatuses => List.unmodifiable(_statuses);

  /// Mirrors StatusRegistry.add: a symbol already registered is ignored.
  void add(Status status) {
    if (!hasSymbol(status.symbol)) _statuses.add(status);
  }

  bool hasSymbol(String symbol) => _statuses.any((s) => s.symbol == symbol);

  Status bySymbol(String symbol) => _statuses
      .firstWhere((s) => s.symbol == symbol, orElse: () => Status.EMPTY);

  Status bySymbolOrCreate(String symbol) =>
      hasSymbol(symbol) ? bySymbol(symbol) : Status.createUnknownStatus(symbol);

  Status getNextStatus(Status status) {
    if (status.nextStatusSymbol != '') {
      return bySymbol(status.nextStatusSymbol);
    }
    return Status.EMPTY;
  }

  Status getNextStatusOrCreate(Status status) {
    final next = getNextStatus(status);
    if (next.type != StatusType.EMPTY) return next;
    return Status.createUnknownStatus(status.nextStatusSymbol);
  }

  Status getNextRecurrenceStatusOrCreate(Status newStatus) {
    final next = getNextStatusOrCreate(newStatus);
    final todo = _nextOfType(next, StatusType.TODO);
    if (todo != null) return todo;
    final inProgress = _nextOfType(next, StatusType.IN_PROGRESS);
    if (inProgress != null) return inProgress;
    return bySymbolOrCreate(' ');
  }

  Status? _nextOfType(Status next, StatusType wanted) {
    if (next.type == wanted) return next;
    var search = next;
    for (var i = 0; i < _statuses.length - 1; i++) {
      search = getNextStatusOrCreate(search);
      if (search.type == wanted) return search;
    }
    return null;
  }
}
