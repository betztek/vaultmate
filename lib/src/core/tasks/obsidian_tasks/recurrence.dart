// Port of Tasks' src/Task/Recurrence.ts and src/Task/Occurrence.ts.
// Dates are calendar dates; rrule runs on naive UTC like in Tasks.
import 'rrule/parse_text.dart';
import 'rrule/rrule.dart';
import 'rrule/to_text.dart' as rrule_text;
import 'task_date.dart';

/// Start, scheduled and due dates of one instance of a recurring task.
class Occurrence {
  final TaskDate? startDate;
  final TaskDate? scheduledDate;
  final TaskDate? dueDate;

  const Occurrence({this.startDate, this.scheduledDate, this.dueDate});

  /// Due, else scheduled, else start; with [removeScheduledDateOnRecurrence]:
  /// due, else start, else scheduled.
  TaskDate? referenceDate({required bool removeScheduledDateOnRecurrence}) {
    final order = removeScheduledDateOnRecurrence
        ? [dueDate, startDate, scheduledDate]
        : [dueDate, scheduledDate, startDate];
    for (final d in order) {
      if (d != null) return d;
    }
    return null;
  }

  bool isIdenticalTo(Occurrence other) =>
      startDate == other.startDate &&
      scheduledDate == other.scheduledDate &&
      dueDate == other.dueDate;

  Occurrence next(TaskDate nextReferenceDate,
      {required bool removeScheduledDateOnRecurrence}) {
    final ref = referenceDate(
        removeScheduledDateOnRecurrence: removeScheduledDateOnRecurrence);
    if (ref == null) return const Occurrence();
    final canRemoveScheduled = startDate != null || dueDate != null;
    final removeScheduled =
        removeScheduledDateOnRecurrence && canRemoveScheduled;
    TaskDate? shift(TaskDate? current) {
      if (current == null) return null;
      if (!current.isValid || !ref.isValid || !nextReferenceDate.isValid) {
        return TaskDate.invalid;
      }
      return nextReferenceDate.addDays(current.differenceInDays(ref));
    }

    return Occurrence(
      startDate: shift(startDate),
      scheduledDate: removeScheduled ? null : shift(scheduledDate),
      dueDate: shift(dueDate),
    );
  }
}

class Recurrence {
  final RRule rrule;
  final bool baseOnToday;
  final Occurrence occurrence;

  Recurrence._(this.rrule, this.baseOnToday, this.occurrence);

  static final RegExp _ruleRegex =
      RegExp(r'^([a-zA-Z0-9, !]+?)( when done)?$', caseSensitive: false);

  /// Recurrence.fromText. [today] is used as dtstart when the rule is
  /// "when done" or the task has no reference date.
  static Recurrence? fromText({
    required String recurrenceRuleText,
    required Occurrence occurrence,
    required TaskDate today,
    required bool removeScheduledDateOnRecurrence,
  }) {
    try {
      final match = _ruleRegex.firstMatch(recurrenceRuleText);
      if (match == null) return null;
      final isolated = match.group(1)!.trim();
      final baseOnToday = match.group(2) != null;
      final options = parseText(isolated);
      if (options == null) return null;
      final ref = occurrence.referenceDate(
          removeScheduledDateOnRecurrence: removeScheduledDateOnRecurrence);
      if (!baseOnToday && ref != null) {
        options.dtstart = ref.isValid ? ref.toUtc() : null;
        if (!ref.isValid) return null; // new RRule throws on an invalid dtstart
      } else {
        options.dtstart = today.toUtc();
      }
      options.touch('dtstart');
      return Recurrence._(RRule(options), baseOnToday, occurrence);
    } catch (_) {
      return null;
    }
  }

  String toText() {
    var text = rrule_text.toText(rrule);
    if (baseOnToday) text += ' when done';
    return text;
  }

  /// The dates of the next occurrence, completing on [today].
  Occurrence? next(TaskDate today,
      {required bool removeScheduledDateOnRecurrence}) {
    final nextRef = baseOnToday
        ? _nextAfter(_endOfDay(today),
            RRule(rrule.origOptions.copy()..dtstart = today.toUtc()))
        : _nextAfter(
            _endOfDay(occurrence.referenceDate(
                    removeScheduledDateOnRecurrence:
                        removeScheduledDateOnRecurrence) ??
                today),
            rrule);
    return occurrence.next(nextRef,
        removeScheduledDateOnRecurrence: removeScheduledDateOnRecurrence);
  }

  bool identicalTo(Recurrence other,
      {required bool removeScheduledDateOnRecurrence}) {
    if (baseOnToday != other.baseOnToday) return false;
    if (!occurrence.isIdenticalTo(other.occurrence)) return false;
    return toText() == other.toText();
  }

  static DateTime _endOfDay(TaskDate d) =>
      DateTime.utc(d.year, d.month, d.day, 23, 59, 59, 999);

  /// Recurrence.nextAfter, with Tasks' month-end and year-end corrections.
  TaskDate _nextAfter(DateTime after, RRule rule) {
    var next = rule.after(after);
    final asText = toText();
    final monthMatch =
        RegExp(r'every( \d+)? month(s)?(.*)?').firstMatch(asText);
    if (monthMatch != null && !asText.contains(' on ')) {
      next = _nextAfterPeriods(after, next, rule, monthMatch.group(1),
          months: true);
    }
    final yearMatch = RegExp(r'every( \d+)? year(s)?(.*)?').firstMatch(asText);
    if (yearMatch != null) {
      next = _nextAfterPeriods(after, next, rule, yearMatch.group(1),
          months: false);
    }
    if (next == null) return TaskDate.invalid;
    return TaskDate(next.year, next.month, next.day);
  }

  DateTime? _nextAfterPeriods(
      DateTime after, DateTime? next, RRule rule, String? skipping,
      {required bool months}) {
    final n = skipping == null ? 1 : int.parse(skipping.trim());
    var a = after;
    var options = rule.origOptions;
    bool tooMany(DateTime a, DateTime? next) {
      if (next == null) return false; // NaN comparisons in JS are false
      if (months) {
        final diff = next.month - a.month + (next.year - a.year) * 12;
        return diff > n;
      }
      return next.year - a.year > n;
    }

    while (tooMany(a, next)) {
      // Recurrence.fromOneDayEarlier: `after` moves one day back and ends at
      // the start of that day; the rule restarts there (mutating origOptions).
      a = DateTime.utc(a.year, a.month, a.day - 1);
      options = options.copy()..dtstart = a;
      next = RRule(options).after(a);
    }
    return next;
  }
}
