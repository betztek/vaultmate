// Port of the parts of rrule.js 2.8.1 that Obsidian Tasks uses: options,
// option defaulting (parseoptions.js) and `RRule.after()`. Works on naive UTC
// date-times, as rrule does. See ../NOTICE.md.
// ignore_for_file: constant_identifier_names
library;

enum Frequency { YEARLY, MONTHLY, WEEKLY, DAILY, HOURLY, MINUTELY, SECONDLY }

/// rrule's Weekday: 0 = Monday ... 6 = Sunday, with an optional nth (n).
class Weekday {
  final int weekday;
  final int? n;
  const Weekday(this.weekday, [this.n]);

  static const names = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
  static const MO = Weekday(0);
  static const TU = Weekday(1);
  static const WE = Weekday(2);
  static const TH = Weekday(3);
  static const FR = Weekday(4);
  static const SA = Weekday(5);
  static const SU = Weekday(6);

  static Weekday fromKey(String key) => Weekday(names.indexOf(key));

  Weekday nth(int n) => this.n == n ? this : Weekday(weekday, n);

  /// JS weekday: 0 = Sunday.
  int get jsWeekday => weekday == 6 ? 0 : weekday + 1;

  @override
  String toString() {
    var s = names[weekday];
    if (n != null && n != 0) s = '${n! > 0 ? '+' : ''}$n$s';
    return s;
  }
}

/// The options a parsed rule text produces (rrule's `origOptions`).
/// Only keys that were set are non-null, which matters for toText.
class RRuleOptions {
  Frequency? freq;
  int? interval;
  List<Weekday>? byweekday;
  List<int>? bymonthday;
  List<int>? bymonth;
  List<int>? byweekno;
  List<int>? byhour;
  int? count;
  DateTime? until;
  DateTime? dtstart;

  /// Keys in the order they were first set, like JS object key order.
  final List<String> keyOrder = [];

  void touch(String key) {
    if (!keyOrder.contains(key)) keyOrder.add(key);
  }

  RRuleOptions copy() {
    final c = RRuleOptions()
      ..freq = freq
      ..interval = interval
      ..byweekday = byweekday == null ? null : List.of(byweekday!)
      ..bymonthday = bymonthday == null ? null : List.of(bymonthday!)
      ..bymonth = bymonth == null ? null : List.of(bymonth!)
      ..byweekno = byweekno == null ? null : List.of(byweekno!)
      ..byhour = byhour == null ? null : List.of(byhour!)
      ..count = count
      ..until = until
      ..dtstart = dtstart;
    c.keyOrder.addAll(keyOrder);
    return c;
  }
}

/// rrule's parsed options (`options`), after defaulting from dtstart.
class ParsedOptions {
  final Frequency freq;
  final DateTime dtstart;
  final int interval;
  final int wkst = 0;
  final int? count;
  final DateTime? until;
  final List<int> bymonth;
  final List<int> byweekno;
  final List<int> bymonthday;
  final List<int> bynmonthday;
  final List<int>? byweekday;
  final List<List<int>>? bynweekday;
  final List<int>? byhour;
  final List<int>? byminute;
  final List<int>? bysecond;

  ParsedOptions._(
      {required this.freq,
      required this.dtstart,
      required this.interval,
      required this.count,
      required this.until,
      required this.bymonth,
      required this.byweekno,
      required this.bymonthday,
      required this.bynmonthday,
      required this.byweekday,
      required this.bynweekday,
      required this.byhour,
      required this.byminute,
      required this.bysecond});

  factory ParsedOptions.from(RRuleOptions o) {
    final freq = o.freq;
    if (freq == null) throw ArgumentError('Invalid frequency');
    final dtstart = o.dtstart ?? DateTime.now().toUtc();
    List<int>? bymonth = o.bymonth == null ? null : List.of(o.bymonth!);
    List<int>? bymonthdayIn =
        o.bymonthday == null ? null : List.of(o.bymonthday!);
    List<Weekday>? byweekdayIn =
        o.byweekday == null ? null : List.of(o.byweekday!);
    final byweekno = o.byweekno ?? const <int>[];

    final hasBy = byweekno.isNotEmpty ||
        (bymonthdayIn != null && bymonthdayIn.isNotEmpty) ||
        byweekdayIn != null;
    if (!hasBy) {
      switch (freq) {
        case Frequency.YEARLY:
          bymonth ??= [dtstart.month];
          bymonthdayIn = [dtstart.day];
          break;
        case Frequency.MONTHLY:
          bymonthdayIn = [dtstart.day];
          break;
        case Frequency.WEEKLY:
          byweekdayIn = [Weekday(dtstart.weekday - 1)];
          break;
        default:
          break;
      }
    }

    final bymonthday = <int>[];
    final bynmonthday = <int>[];
    for (final v in bymonthdayIn ?? const <int>[]) {
      if (v > 0) {
        bymonthday.add(v);
      } else if (v < 0) {
        bynmonthday.add(v);
      }
    }

    List<int>? byweekday;
    List<List<int>>? bynweekday;
    if (byweekdayIn != null) {
      final plain = <int>[];
      final nth = <List<int>>[];
      for (final w in byweekdayIn) {
        if (w.n == null || w.n == 0 || freq.index > Frequency.MONTHLY.index) {
          plain.add(w.weekday);
        } else {
          nth.add([w.weekday, w.n!]);
        }
      }
      byweekday = plain.isNotEmpty ? plain : null;
      bynweekday = nth.isNotEmpty ? nth : null;
    }

    final byhour = o.byhour ??
        (freq.index < Frequency.HOURLY.index ? [dtstart.hour] : null);
    final byminute =
        freq.index < Frequency.MINUTELY.index ? [dtstart.minute] : null;
    final bysecond =
        freq.index < Frequency.SECONDLY.index ? [dtstart.second] : null;

    return ParsedOptions._(
      freq: freq,
      dtstart: dtstart,
      interval: o.interval ?? 1,
      count: o.count,
      until: o.until,
      bymonth: bymonth ?? const [],
      byweekno: byweekno,
      bymonthday: bymonthday,
      bynmonthday: bynmonthday,
      byweekday: byweekday,
      bynweekday: bynweekday,
      byhour: byhour,
      byminute: byminute,
      bysecond: bysecond,
    );
  }
}

class RRule {
  final RRuleOptions origOptions;
  final ParsedOptions options;

  RRule(RRuleOptions o)
      : origOptions = o.copy(),
        options = ParsedOptions.from(o);

  static const int maxYear = 9999;

  /// The first occurrence strictly after [dt], or null (rrule `after(dt)`).
  DateTime? after(DateTime dt) {
    for (final occ in _occurrences()) {
      if (occ.isAfter(dt)) return occ;
    }
    return null;
  }

  Iterable<DateTime> _occurrences() sync* {
    final o = options;
    var count = o.count;
    if (count == 0 || o.interval == 0) return;
    final dtstart = o.dtstart;

    switch (o.freq) {
      case Frequency.YEARLY:
      case Frequency.MONTHLY:
      case Frequency.WEEKLY:
      case Frequency.DAILY:
        final times = _timeset();
        var period = _Period.first(o);
        while (period.year <= maxYear) {
          for (final day in period.days(o)) {
            if (_isFiltered(day, period, o)) continue;
            for (final t in times) {
              final res =
                  DateTime.utc(day.year, day.month, day.day, t[0], t[1], t[2]);
              if (o.until != null && res.isAfter(o.until!)) return;
              if (!res.isBefore(dtstart)) {
                yield res;
                if (count != null) {
                  count--;
                  if (count == 0) return;
                }
              }
            }
          }
          period = period.next(o);
        }
        return;
      case Frequency.HOURLY:
      case Frequency.MINUTELY:
      case Frequency.SECONDLY:
        final step = Duration(
            hours: o.freq == Frequency.HOURLY ? o.interval : 0,
            minutes: o.freq == Frequency.MINUTELY ? o.interval : 0,
            seconds: o.freq == Frequency.SECONDLY ? o.interval : 0);
        var t = dtstart;
        while (t.year <= maxYear) {
          final day = DateTime.utc(t.year, t.month, t.day);
          final period = _Period(o.freq, t.year, t.month, day);
          final hourOk = o.byhour == null || o.byhour!.contains(t.hour);
          final minuteOk = o.byminute == null || o.byminute!.contains(t.minute);
          final secondOk = o.bysecond == null || o.bysecond!.contains(t.second);
          if (!_isFiltered(day, period, o) && hourOk && minuteOk && secondOk) {
            if (o.until != null && t.isAfter(o.until!)) return;
            yield t;
            if (count != null) {
              count--;
              if (count == 0) return;
            }
          }
          t = t.add(step);
        }
        return;
    }
  }

  List<List<int>> _timeset() {
    final o = options;
    final out = <List<int>>[];
    for (final h in o.byhour ?? [o.dtstart.hour]) {
      for (final m in o.byminute ?? [o.dtstart.minute]) {
        for (final s in o.bysecond ?? [o.dtstart.second]) {
          out.add([h, m, s]);
        }
      }
    }
    return out;
  }

  static bool _isFiltered(DateTime day, _Period period, ParsedOptions o) {
    if (o.bymonth.isNotEmpty && !o.bymonth.contains(day.month)) return true;
    if (o.byweekno.isNotEmpty && !_inWeekNo(day, period.year, o)) return true;
    if (o.byweekday != null &&
        o.byweekday!.isNotEmpty &&
        !o.byweekday!.contains(day.weekday - 1)) {
      return true;
    }
    if (o.bynweekday != null && !_inNthWeekday(day, period, o)) return true;
    if (o.bymonthday.isNotEmpty || o.bynmonthday.isNotEmpty) {
      final dim = DateTime.utc(day.year, day.month + 1, 0).day;
      final neg = day.day - dim - 1;
      if (!o.bymonthday.contains(day.day) && !o.bynmonthday.contains(neg)) {
        return true;
      }
    }
    return false;
  }

  /// rrule monthinfo.js: nth weekday relative to the month (MONTHLY, or YEARLY
  /// with bymonth) or to the year (YEARLY without bymonth).
  static bool _inNthWeekday(DateTime day, _Period period, ParsedOptions o) {
    final ranges = <List<DateTime>>[];
    if (o.freq == Frequency.YEARLY) {
      if (o.bymonth.isEmpty) {
        ranges.add([
          DateTime.utc(period.year, 1, 1),
          DateTime.utc(period.year, 12, 31)
        ]);
      } else {
        for (final m in o.bymonth) {
          ranges.add([
            DateTime.utc(period.year, m, 1),
            DateTime.utc(period.year, m + 1, 0)
          ]);
        }
      }
    } else if (o.freq == Frequency.MONTHLY) {
      ranges.add([
        DateTime.utc(period.year, period.month, 1),
        DateTime.utc(period.year, period.month + 1, 0)
      ]);
    } else {
      // rrule leaves nwdaymask empty for other frequencies: no filtering.
      return true;
    }
    for (final r in ranges) {
      final first = r[0];
      final last = r[1];
      for (final wn in o.bynweekday!) {
        final wday = wn[0];
        final n = wn[1];
        DateTime d;
        if (n < 0) {
          d = DateTime.utc(last.year, last.month, last.day + (n + 1) * 7);
          d = DateTime.utc(
              d.year, d.month, d.day - _pymod(d.weekday - 1 - wday, 7));
        } else {
          d = DateTime.utc(first.year, first.month, first.day + (n - 1) * 7);
          d = DateTime.utc(
              d.year, d.month, d.day + _pymod(7 - (d.weekday - 1) + wday, 7));
        }
        if (!d.isBefore(first) && !d.isAfter(last) && d == day) return true;
      }
    }
    return false;
  }

  /// rrule yearinfo.js week numbers (wkst = Monday), for the period's year.
  static bool _inWeekNo(DateTime day, int year, ParsedOptions o) {
    final firstyday = DateTime.utc(year, 1, 1);
    final yearlen = DateTime.utc(year + 1, 1, 1).difference(firstyday).inDays;
    final yearweekday = firstyday.weekday - 1;
    final i0 = day.difference(firstyday).inDays;
    var firstwkst = _pymod(7 - yearweekday + o.wkst, 7);
    var no1wkst = firstwkst;
    int wyearlen;
    if (no1wkst >= 4) {
      no1wkst = 0;
      wyearlen = yearlen + _pymod(yearweekday - o.wkst, 7);
    } else {
      wyearlen = yearlen - no1wkst;
    }
    final div = wyearlen ~/ 7;
    final mod = _pymod(wyearlen, 7);
    final numweeks = (div + mod / 4).floor();
    int wdayOf(int idx) => _pymod(yearweekday + idx, 7);
    final mask = <int>{};
    for (var n in o.byweekno) {
      if (n < 0) n += numweeks + 1;
      if (!(n > 0 && n <= numweeks)) continue;
      int i;
      if (n > 1) {
        i = no1wkst + (n - 1) * 7;
        if (no1wkst != firstwkst) i -= 7 - firstwkst;
      } else {
        i = no1wkst;
      }
      for (var k = 0; k < 7; k++) {
        mask.add(i);
        i++;
        if (wdayOf(i) == o.wkst) break;
      }
    }
    if (o.byweekno.contains(1)) {
      var i = no1wkst + numweeks * 7;
      if (no1wkst != firstwkst) i -= 7 - firstwkst;
      if (i < yearlen) {
        for (var j = 0; j < 7; j++) {
          mask.add(i);
          i++;
          if (wdayOf(i) == o.wkst) break;
        }
      }
    }
    if (no1wkst != 0) {
      int lnumweeks;
      if (!o.byweekno.contains(-1)) {
        final lyearweekday = DateTime.utc(year - 1, 1, 1).weekday - 1;
        var lno1wkst = _pymod(7 - lyearweekday + o.wkst, 7);
        final lyearlen = DateTime.utc(year, 1, 1)
            .difference(DateTime.utc(year - 1, 1, 1))
            .inDays;
        int weekst;
        if (lno1wkst >= 4) {
          lno1wkst = 0;
          weekst = lyearlen + _pymod(lyearweekday - o.wkst, 7);
        } else {
          weekst = yearlen - no1wkst;
        }
        lnumweeks = (52 + _pymod(weekst, 7) / 4).floor();
      } else {
        lnumweeks = -1;
      }
      if (o.byweekno.contains(lnumweeks)) {
        for (var i = 0; i < no1wkst; i++) {
          mask.add(i);
        }
      }
    }
    return mask.contains(i0);
  }
}

int _pymod(int a, int b) {
  final r = a % b;
  return r < 0 ? r + b : r;
}

/// One iteration period of rrule's main loop (a year, month, week or day).
class _Period {
  final Frequency freq;
  final int year;
  final int month;

  /// First day of the period that rrule iterates (for WEEKLY: the counter day).
  final DateTime start;

  _Period(this.freq, this.year, this.month, this.start);

  factory _Period.first(ParsedOptions o) {
    final d = DateTime.utc(o.dtstart.year, o.dtstart.month, o.dtstart.day);
    return _Period(o.freq, d.year, d.month, d);
  }

  Iterable<DateTime> days(ParsedOptions o) sync* {
    switch (freq) {
      case Frequency.YEARLY:
        for (var d = DateTime.utc(year, 1, 1);
            d.year == year;
            d = DateTime.utc(d.year, d.month, d.day + 1)) {
          yield d;
        }
        break;
      case Frequency.MONTHLY:
        for (var d = DateTime.utc(year, month, 1);
            d.month == month;
            d = DateTime.utc(d.year, d.month, d.day + 1)) {
          yield d;
        }
        break;
      case Frequency.WEEKLY:
        var d = start;
        for (var j = 0; j < 7; j++) {
          yield d;
          d = DateTime.utc(d.year, d.month, d.day + 1);
          if (d.weekday - 1 == o.wkst) break;
        }
        break;
      default:
        yield start;
    }
  }

  _Period next(ParsedOptions o) {
    switch (freq) {
      case Frequency.YEARLY:
        final y = year + o.interval;
        return _Period(freq, y, 1, DateTime.utc(y, 1, 1));
      case Frequency.MONTHLY:
        final m = DateTime.utc(year, month + o.interval, 1);
        return _Period(freq, m.year, m.month, m);
      case Frequency.WEEKLY:
        final wd = start.weekday - 1;
        final back = o.wkst > wd ? wd + 1 + (6 - o.wkst) : wd - o.wkst;
        final d = DateTime.utc(
            start.year, start.month, start.day - back + o.interval * 7);
        return _Period(freq, d.year, d.month, d);
      default:
        final d = DateTime.utc(start.year, start.month, start.day + o.interval);
        return _Period(freq, d.year, d.month, d);
    }
  }
}
