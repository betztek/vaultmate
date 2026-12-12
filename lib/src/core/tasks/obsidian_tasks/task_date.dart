/// A calendar date as Tasks (moment.js) handles it: year, month, day, no time
/// and no zone. Can be invalid, like a moment parsed from `2026-02-30`, which
/// Tasks writes back as `Invalid date`.
class TaskDate implements Comparable<TaskDate> {
  final int year;
  final int month;
  final int day;
  final bool isValid;

  const TaskDate._(this.year, this.month, this.day, this.isValid);

  /// A valid date. Out-of-range parts are normalised like DateTime does.
  factory TaskDate(int year, int month, int day) {
    final d = DateTime.utc(year, month, day);
    return TaskDate._(d.year, d.month, d.day, true);
  }

  static const TaskDate invalid = TaskDate._(0, 0, 0, false);

  static final RegExp _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Parses `YYYY-MM-DD` the way `moment(text, 'YYYY-MM-DD')` does for the
  /// strings Tasks' date regexes can capture: an impossible month or day gives
  /// an invalid date.
  static TaskDate parse(String text) {
    final m = _iso.firstMatch(text);
    if (m == null) return invalid;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > daysInMonth(y, mo)) return invalid;
    return TaskDate._(y, mo, d, true);
  }

  /// Like [parse] but returns null for null input.
  static TaskDate? tryParse(String? text) => text == null ? null : parse(text);

  factory TaskDate.fromDateTime(DateTime dt) =>
      TaskDate(dt.year, dt.month, dt.day);

  static bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  static int daysInMonth(int y, int m) {
    const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return m == 2 && isLeapYear(y) ? 29 : days[m - 1];
  }

  /// Midnight UTC of this date. Only valid dates.
  DateTime toUtc() => DateTime.utc(year, month, day);

  /// Midnight local time of this date, for code outside the port.
  DateTime toLocal() => DateTime(year, month, day);

  TaskDate addDays(int days) {
    if (!isValid) return this;
    final d = DateTime.utc(year, month, day + days);
    return TaskDate._(d.year, d.month, d.day, true);
  }

  /// Whole days from [other] to this (this - other).
  int differenceInDays(TaskDate other) =>
      toUtc().difference(other.toUtc()).inDays;

  /// Monday = 0 ... Sunday = 6 (rrule's numbering).
  int get weekdayIndex => toUtc().weekday - 1;

  /// `YYYY-MM-DD`, or `Invalid date` like moment.
  String format() {
    if (!isValid) return 'Invalid date';
    String pad(int n, int w) => n.toString().padLeft(w, '0');
    return '${pad(year, 4)}-${pad(month, 2)}-${pad(day, 2)}';
  }

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) =>
      other is TaskDate &&
      other.isValid == isValid &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day, isValid);

  @override
  int compareTo(TaskDate other) {
    if (!isValid || !other.isValid) {
      return (isValid ? 1 : 0).compareTo(other.isValid ? 1 : 0);
    }
    return toUtc().compareTo(other.toUtc());
  }
}
