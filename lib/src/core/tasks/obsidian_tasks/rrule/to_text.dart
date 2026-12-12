// Port of rrule.js 2.8.1 nlp/totext.js (English, default date formatter).
// See ../NOTICE.md.
import 'parse_text.dart' show dayNames, monthNames;
import 'rrule.dart';

const _implemented = {
  Frequency.HOURLY: _common,
  Frequency.MINUTELY: _common,
  Frequency.DAILY: ['byhour', ..._common],
  Frequency.WEEKLY: _common,
  Frequency.MONTHLY: _common,
  Frequency.YEARLY: ['byweekno', 'byyearday', ..._common],
};
const _common = [
  'count',
  'until',
  'interval',
  'byweekday',
  'bymonthday',
  'bymonth'
];

class _ByWeekday {
  List<Weekday>? allWeeks;
  List<Weekday>? someWeeks;
  bool isWeekdays = false;
  bool isEveryDay = false;
}

String toText(RRule rrule) => _ToText(rrule).toString();

class _ToText {
  final RRule rrule;
  final ParsedOptions options;
  final RRuleOptions origOptions;
  final List<String> text = [];
  List<int>? bymonthday;
  _ByWeekday? byweekday;

  _ToText(this.rrule)
      : options = rrule.options,
        origOptions = rrule.origOptions {
    if (origOptions.bymonthday != null) {
      final pos = List<int>.of(options.bymonthday)..sort();
      final neg = List<int>.of(options.bynmonthday)..sort((a, b) => b - a);
      bymonthday = [...pos, ...neg];
      if (bymonthday!.isEmpty) bymonthday = null;
    }
    if (origOptions.byweekday != null) {
      final list = origOptions.byweekday!;
      final days = list.map((w) => w.toString()).join(',');
      final bw = _ByWeekday()
        ..allWeeks = list.where((w) => w.n == null || w.n == 0).toList()
        ..someWeeks = list.where((w) => w.n != null && w.n != 0).toList()
        ..isWeekdays = days.contains('MO') &&
            days.contains('TU') &&
            days.contains('WE') &&
            days.contains('TH') &&
            days.contains('FR') &&
            !days.contains('SA') &&
            !days.contains('SU')
        ..isEveryDay = days.contains('MO') &&
            days.contains('TU') &&
            days.contains('WE') &&
            days.contains('TH') &&
            days.contains('FR') &&
            days.contains('SA') &&
            days.contains('SU');
      int byDay(Weekday a, Weekday b) => a.weekday - b.weekday;
      bw.allWeeks!.sort(byDay);
      bw.someWeeks!.sort(byDay);
      if (bw.allWeeks!.isEmpty) bw.allWeeks = null;
      if (bw.someWeeks!.isEmpty) bw.someWeeks = null;
      byweekday = bw;
    }
  }

  bool _isFullyConvertible() {
    if (!_implemented.containsKey(options.freq)) return false;
    if (origOptions.until != null && origOptions.count != null) return false;
    for (final key in origOptions.keyOrder) {
      if (['dtstart', 'tzid', 'wkst', 'freq'].contains(key)) return true;
      if (!_implemented[options.freq]!.contains(key)) return false;
    }
    return true;
  }

  @override
  String toString() {
    if (!_implemented.containsKey(options.freq)) {
      return 'RRule error: Unable to fully convert this rrule to text';
    }
    text
      ..clear()
      ..add('every');
    switch (options.freq) {
      case Frequency.HOURLY:
        _hourly();
        break;
      case Frequency.MINUTELY:
        _minutely();
        break;
      case Frequency.DAILY:
        _daily();
        break;
      case Frequency.WEEKLY:
        _weekly();
        break;
      case Frequency.MONTHLY:
        _monthly();
        break;
      case Frequency.YEARLY:
        _yearly();
        break;
      default:
        break;
    }
    if (options.until != null) {
      final u = options.until!;
      add('until');
      add('${monthNames[u.month - 1]} ${u.day}, ${u.year}');
    } else if (options.count != null && options.count != 0) {
      add('for')
          .add(options.count.toString())
          .add(plural(options.count!) ? 'times' : 'time');
    }
    if (!_isFullyConvertible()) add('(~ approximate)');
    return text.join('');
  }

  int get interval => options.interval;

  void _hourly() {
    if (interval != 1) add(interval.toString());
    add(plural(interval) ? 'hours' : 'hour');
  }

  void _minutely() {
    if (interval != 1) add(interval.toString());
    add(plural(interval) ? 'minutes' : 'minute');
  }

  void _daily() {
    if (interval != 1) add(interval.toString());
    if (byweekday != null && byweekday!.isWeekdays) {
      add(plural(interval) ? 'weekdays' : 'weekday');
    } else {
      add(plural(interval) ? 'days' : 'day');
    }
    if (origOptions.bymonth != null) {
      add('in');
      _bymonth();
    }
    if (bymonthday != null) {
      _bymonthday();
    } else if (byweekday != null) {
      _byweekday();
    } else if (origOptions.byhour != null) {
      _byhour();
    }
  }

  void _weekly() {
    if (interval != 1) {
      add(interval.toString()).add(plural(interval) ? 'weeks' : 'week');
    }
    if (byweekday != null && byweekday!.isWeekdays) {
      if (interval == 1) {
        add(plural(interval) ? 'weekdays' : 'weekday');
      } else {
        add('on').add('weekdays');
      }
    } else if (byweekday != null && byweekday!.isEveryDay) {
      add(plural(interval) ? 'days' : 'day');
    } else {
      if (interval == 1) add('week');
      if (origOptions.bymonth != null) {
        add('in');
        _bymonth();
      }
      if (bymonthday != null) {
        _bymonthday();
      } else if (byweekday != null) {
        _byweekday();
      }
      if (origOptions.byhour != null) _byhour();
    }
  }

  void _monthly() {
    if (origOptions.bymonth != null) {
      if (interval != 1) {
        add(interval.toString()).add('months');
        if (plural(interval)) add('in');
      }
      _bymonth();
    } else {
      if (interval != 1) add(interval.toString());
      add(plural(interval) ? 'months' : 'month');
    }
    if (bymonthday != null) {
      _bymonthday();
    } else if (byweekday != null && byweekday!.isWeekdays) {
      add('on').add('weekdays');
    } else if (byweekday != null) {
      _byweekday();
    }
  }

  void _yearly() {
    if (origOptions.bymonth != null) {
      if (interval != 1) {
        add(interval.toString());
        add('years');
      }
      _bymonth();
    } else {
      if (interval != 1) add(interval.toString());
      add(plural(interval) ? 'years' : 'year');
    }
    if (bymonthday != null) {
      _bymonthday();
    } else if (byweekday != null) {
      _byweekday();
    }
    if (options.byweekno.isNotEmpty || origOptions.byweekno != null) {
      final weeks = options.byweekno;
      add('in')
          .add(plural(weeks.length) ? 'weeks' : 'week')
          .add(list(weeks.map((w) => '$w').toList(), 'and'));
    }
  }

  void _bymonthday() {
    if (byweekday != null && byweekday!.allWeeks != null) {
      add('on')
          .add(list(byweekday!.allWeeks!.map(weekdaytext).toList(), 'or'))
          .add('the')
          .add(list(bymonthday!.map(nth).toList(), 'or'));
    } else {
      add('on the').add(list(bymonthday!.map(nth).toList(), 'and'));
    }
  }

  void _byweekday() {
    if (byweekday!.allWeeks != null && !byweekday!.isWeekdays) {
      add('on').add(list(byweekday!.allWeeks!.map(weekdaytext).toList()));
    }
    if (byweekday!.someWeeks != null) {
      if (byweekday!.allWeeks != null) add('and');
      add('on the')
          .add(list(byweekday!.someWeeks!.map(weekdaytext).toList(), 'and'));
    }
  }

  void _byhour() {
    add('at').add(list(origOptions.byhour!.map((h) => '$h').toList(), 'and'));
  }

  void _bymonth() {
    add(list(options.bymonth.map((m) => monthNames[m - 1]).toList(), 'and'));
  }

  String nth(int n) {
    if (n == -1) return 'last';
    final npos = n.abs();
    String s;
    switch (npos) {
      case 1:
      case 21:
      case 31:
        s = '${npos}st';
        break;
      case 2:
      case 22:
        s = '${npos}nd';
        break;
      case 3:
      case 23:
        s = '${npos}rd';
        break;
      default:
        s = '${npos}th';
    }
    return n < 0 ? '$s last' : s;
  }

  String weekdaytext(Weekday w) =>
      (w.n != null && w.n != 0 ? '${nth(w.n!)} ' : '') + dayNames[w.jsWeekday];

  bool plural(int n) => n % 100 != 1;

  _ToText add(String s) {
    text
      ..add(' ')
      ..add(s);
    return this;
  }

  String list(List<String> arr, [String? finalDelim, String delim = ',']) {
    if (finalDelim != null) {
      var out = '';
      for (var i = 0; i < arr.length; i++) {
        if (i != 0) {
          out += i == arr.length - 1 ? ' $finalDelim ' : '$delim ';
        }
        out += arr[i];
      }
      return out;
    }
    return arr.join('$delim ');
  }
}
