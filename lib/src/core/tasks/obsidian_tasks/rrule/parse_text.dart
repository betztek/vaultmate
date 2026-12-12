// Port of rrule.js 2.8.1 nlp/parsetext.js and nlp/i18n.js (English).
// See ../NOTICE.md. Behaviour, including its quirks, must match rrule exactly:
// Tasks writes rule text normalised through this parser and toText().
import 'rrule.dart';

const List<String> monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const List<String> dayNames = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

RegExp _r(String s) => RegExp(s, caseSensitive: false);

/// Token rules in rrule's declaration order (ties go to the earlier rule).
final List<MapEntry<String, RegExp>> _tokens = [
  MapEntry('SKIP', RegExp(r'^[ \r\n\t]+|^\.$')),
  MapEntry('number', RegExp(r'^[1-9][0-9]*')),
  MapEntry('numberAsText', _r(r'^(one|two|three)')),
  MapEntry('every', _r(r'^every')),
  MapEntry('day(s)', _r(r'^days?')),
  MapEntry('weekday(s)', _r(r'^weekdays?')),
  MapEntry('week(s)', _r(r'^weeks?')),
  MapEntry('hour(s)', _r(r'^hours?')),
  MapEntry('minute(s)', _r(r'^minutes?')),
  MapEntry('month(s)', _r(r'^months?')),
  MapEntry('year(s)', _r(r'^years?')),
  MapEntry('on', _r(r'^(on|in)')),
  MapEntry('at', _r(r'^(at)')),
  MapEntry('the', _r(r'^the')),
  MapEntry('first', _r(r'^first')),
  MapEntry('second', _r(r'^second')),
  MapEntry('third', _r(r'^third')),
  MapEntry('nth', _r(r'^([1-9][0-9]*)(\.|th|nd|rd|st)')),
  MapEntry('last', _r(r'^last')),
  MapEntry('for', _r(r'^for')),
  MapEntry('time(s)', _r(r'^times?')),
  MapEntry('until', _r(r'^(un)?til')),
  MapEntry('monday', _r(r'^mo(n(day)?)?')),
  MapEntry('tuesday', _r(r'^tu(e(s(day)?)?)?')),
  MapEntry('wednesday', _r(r'^we(d(n(esday)?)?)?')),
  MapEntry('thursday', _r(r'^th(u(r(sday)?)?)?')),
  MapEntry('friday', _r(r'^fr(i(day)?)?')),
  MapEntry('saturday', _r(r'^sa(t(urday)?)?')),
  MapEntry('sunday', _r(r'^su(n(day)?)?')),
  MapEntry('january', _r(r'^jan(uary)?')),
  MapEntry('february', _r(r'^feb(ruary)?')),
  MapEntry('march', _r(r'^mar(ch)?')),
  MapEntry('april', _r(r'^apr(il)?')),
  MapEntry('may', _r(r'^may')),
  MapEntry('june', _r(r'^june?')),
  MapEntry('july', _r(r'^july?')),
  MapEntry('august', _r(r'^aug(ust)?')),
  MapEntry('september', _r(r'^sep(t(ember)?)?')),
  MapEntry('october', _r(r'^oct(ober)?')),
  MapEntry('november', _r(r'^nov(ember)?')),
  MapEntry('december', _r(r'^dec(ember)?')),
  MapEntry('comma', _r(r'^(,\s*|(and|or)\s*)+')),
];

class _Parser {
  String text = '';
  bool done = true;
  String? symbol;
  RegExpMatch? value;

  bool start(String t) {
    text = t;
    done = false;
    return nextSymbol();
  }

  bool isDone() => done && symbol == null;

  /// Returns true when a symbol was read; false at end or on no match.
  bool nextSymbol() {
    RegExpMatch? best;
    String? bestSymbol;
    symbol = null;
    value = null;
    do {
      if (done) return false;
      best = null;
      for (final rule in _tokens) {
        final match = rule.value.firstMatch(text);
        if (match != null) {
          if (best == null || match.group(0)!.length > best.group(0)!.length) {
            best = match;
            bestSymbol = rule.key;
          }
        }
      }
      if (best != null) {
        text = text.substring(best.group(0)!.length);
        if (text == '') done = true;
      }
      if (best == null) {
        done = true;
        symbol = null;
        value = null;
        return false;
      }
    } while (bestSymbol == 'SKIP');
    symbol = bestSymbol;
    value = best;
    return true;
  }

  RegExpMatch? accept(String name) {
    if (symbol == name) {
      final v = value;
      nextSymbol();
      return v;
    }
    return null;
  }

  RegExpMatch? acceptNumber() => accept('number');

  void expect(String name) {
    if (accept(name) != null) return;
    throw FormatException('expected $name but found $symbol');
  }
}

/// rrule `parseText`: rule text to options, or null if no token matched.
/// Throws [FormatException] where rrule throws.
RRuleOptions? parseText(String text) {
  final options = RRuleOptions();
  final ttr = _Parser();
  if (!ttr.start(text)) return null;

  void set(String key, void Function() f) {
    options.touch(key);
    f();
  }

  String? decodeWKD() {
    switch (ttr.symbol) {
      case 'monday':
      case 'tuesday':
      case 'wednesday':
      case 'thursday':
      case 'friday':
      case 'saturday':
      case 'sunday':
        return ttr.symbol!.substring(0, 2).toUpperCase();
      default:
        return null;
    }
  }

  int? decodeM() {
    const months = [
      'january', 'february', 'march', 'april', 'may', 'june', 'july', //
      'august', 'september', 'october', 'november', 'december',
    ];
    final i = months.indexOf(ttr.symbol ?? '');
    return i < 0 ? null : i + 1;
  }

  int? decodeNTH() {
    switch (ttr.symbol) {
      case 'last':
        ttr.nextSymbol();
        return -1;
      case 'first':
        ttr.nextSymbol();
        return 1;
      case 'second':
        ttr.nextSymbol();
        return ttr.accept('last') != null ? -2 : 2;
      case 'third':
        ttr.nextSymbol();
        return ttr.accept('last') != null ? -3 : 3;
      case 'nth':
        final v = int.parse(ttr.value!.group(1)!);
        if (v < -366 || v > 366) throw FormatException('Nth out of range: $v');
        ttr.nextSymbol();
        return ttr.accept('last') != null ? -v : v;
      default:
        return null;
    }
  }

  void on() {
    final onTok = ttr.accept('on');
    final the = ttr.accept('the');
    if (onTok == null && the == null) return;
    do {
      final nth = decodeNTH();
      final wkd = decodeWKD();
      final m = decodeM();
      if (nth != null) {
        if (wkd != null) {
          ttr.nextSymbol();
          set('byweekday', () {
            (options.byweekday ??= []).add(Weekday.fromKey(wkd).nth(nth));
          });
        } else {
          set('bymonthday', () => (options.bymonthday ??= []).add(nth));
          ttr.accept('day(s)');
        }
      } else if (wkd != null) {
        ttr.nextSymbol();
        set('byweekday',
            () => (options.byweekday ??= []).add(Weekday.fromKey(wkd)));
      } else if (ttr.symbol == 'weekday(s)') {
        ttr.nextSymbol();
        if (options.byweekday == null) {
          set('byweekday', () {
            options.byweekday = [
              Weekday.MO, Weekday.TU, Weekday.WE, Weekday.TH, Weekday.FR, //
            ];
          });
        }
      } else if (ttr.symbol == 'week(s)') {
        ttr.nextSymbol();
        var n = ttr.acceptNumber();
        if (n == null) {
          throw FormatException(
              'Unexpected symbol ${ttr.symbol}, expected week number');
        }
        set('byweekno', () => options.byweekno = [int.parse(n!.group(0)!)]);
        while (ttr.accept('comma') != null) {
          n = ttr.acceptNumber();
          if (n == null) {
            throw FormatException(
                'Unexpected symbol ${ttr.symbol}; expected monthday');
          }
          options.byweekno!.add(int.parse(n.group(0)!));
        }
      } else if (m != null) {
        ttr.nextSymbol();
        set('bymonth', () => (options.bymonth ??= []).add(m));
      } else {
        return;
      }
    } while (ttr.accept('comma') != null ||
        ttr.accept('the') != null ||
        ttr.accept('on') != null);
  }

  void at() {
    final a = ttr.accept('at');
    if (a == null) return;
    do {
      var n = ttr.acceptNumber();
      if (n == null) {
        throw FormatException('Unexpected symbol ${ttr.symbol}, expected hour');
      }
      set('byhour', () => options.byhour = [int.parse(n!.group(0)!)]);
      while (ttr.accept('comma') != null) {
        n = ttr.acceptNumber();
        if (n == null) {
          throw FormatException(
              'Unexpected symbol ${ttr.symbol}; expected hour');
        }
        options.byhour!.add(int.parse(n.group(0)!));
      }
    } while (ttr.accept('comma') != null || ttr.accept('at') != null);
  }

  void mdays() {
    ttr.accept('on');
    ttr.accept('the');
    var nth = decodeNTH();
    if (nth == null) return;
    set('bymonthday', () => options.bymonthday = [nth!]);
    ttr.nextSymbol();
    while (ttr.accept('comma') != null) {
      nth = decodeNTH();
      if (nth == null) {
        throw FormatException(
            'Unexpected symbol ${ttr.symbol}; expected monthday');
      }
      options.bymonthday!.add(nth);
      ttr.nextSymbol();
    }
  }

  void f() {
    if (ttr.symbol == 'until') {
      final date = parseJsDate(ttr.text);
      if (date == null) {
        throw FormatException('Cannot parse until date:${ttr.text}');
      }
      set('until', () => options.until = date);
    } else if (ttr.accept('for') != null) {
      final v = ttr.value;
      if (v == null) throw const FormatException('expected number');
      // parseInt of a non-number token gives NaN in JS; treat as no count.
      final c = int.tryParse(v.group(0)!);
      set('count', () => options.count = c);
      ttr.expect('number');
    }
  }

  // S()
  ttr.expect('every');
  final n = ttr.acceptNumber();
  if (n != null) {
    set('interval', () => options.interval = int.parse(n.group(0)!));
  }
  if (ttr.isDone()) throw const FormatException('Unexpected end');
  switch (ttr.symbol) {
    case 'day(s)':
      set('freq', () => options.freq = Frequency.DAILY);
      if (ttr.nextSymbol()) {
        at();
        f();
      }
      break;
    case 'weekday(s)':
      set('freq', () => options.freq = Frequency.WEEKLY);
      set('byweekday', () {
        options.byweekday = [
          Weekday.MO, Weekday.TU, Weekday.WE, Weekday.TH, Weekday.FR, //
        ];
      });
      ttr.nextSymbol();
      at();
      f();
      break;
    case 'week(s)':
      set('freq', () => options.freq = Frequency.WEEKLY);
      if (ttr.nextSymbol()) {
        on();
        at();
        f();
      }
      break;
    case 'hour(s)':
      set('freq', () => options.freq = Frequency.HOURLY);
      if (ttr.nextSymbol()) {
        on();
        f();
      }
      break;
    case 'minute(s)':
      set('freq', () => options.freq = Frequency.MINUTELY);
      if (ttr.nextSymbol()) {
        on();
        f();
      }
      break;
    case 'month(s)':
      set('freq', () => options.freq = Frequency.MONTHLY);
      if (ttr.nextSymbol()) {
        on();
        f();
      }
      break;
    case 'year(s)':
      set('freq', () => options.freq = Frequency.YEARLY);
      if (ttr.nextSymbol()) {
        on();
        f();
      }
      break;
    case 'monday':
    case 'tuesday':
    case 'wednesday':
    case 'thursday':
    case 'friday':
    case 'saturday':
    case 'sunday':
      set('freq', () => options.freq = Frequency.WEEKLY);
      final key = ttr.symbol!.substring(0, 2).toUpperCase();
      set('byweekday', () => options.byweekday = [Weekday.fromKey(key)]);
      if (!ttr.nextSymbol()) return options;
      while (ttr.accept('comma') != null) {
        if (ttr.isDone()) throw const FormatException('Unexpected end');
        final wkd = decodeWKD();
        if (wkd == null) {
          throw FormatException(
              'Unexpected symbol ${ttr.symbol}, expected weekday');
        }
        options.byweekday!.add(Weekday.fromKey(wkd));
        ttr.nextSymbol();
      }
      at();
      mdays();
      f();
      break;
    case 'january':
    case 'february':
    case 'march':
    case 'april':
    case 'may':
    case 'june':
    case 'july':
    case 'august':
    case 'september':
    case 'october':
    case 'november':
    case 'december':
      set('freq', () => options.freq = Frequency.YEARLY);
      set('bymonth', () => options.bymonth = [decodeM()!]);
      if (!ttr.nextSymbol()) return options;
      while (ttr.accept('comma') != null) {
        if (ttr.isDone()) throw const FormatException('Unexpected end');
        final m = decodeM();
        if (m == null) {
          throw FormatException(
              'Unexpected symbol ${ttr.symbol}, expected month');
        }
        options.bymonth!.add(m);
        ttr.nextSymbol();
      }
      on();
      f();
      break;
    default:
      throw const FormatException('Unknown symbol');
  }
  return options;
}

/// The subset of JavaScript `Date.parse` that rule text can contain (letters,
/// digits, spaces and commas): "January 5, 2027", "Jan 5 2027", "5 January 2027",
/// "January 2027", "2027". Returns midnight UTC (Tasks runs rrule on naive UTC).
/// Other forms return null, where JS might still parse them.
DateTime? parseJsDate(String input) {
  final t = input.trim().replaceAll(RegExp(r'\s+'), ' ');
  int? month(String s) {
    final l = s.toLowerCase();
    for (var i = 0; i < 12; i++) {
      final name = monthNames[i].toLowerCase();
      if (l.length >= 3 && name.startsWith(l)) return i + 1;
    }
    return null;
  }

  var m = RegExp(r'^([A-Za-z]+) (\d{1,2}),? (\d{4})$').firstMatch(t);
  if (m != null) {
    final mo = month(m.group(1)!);
    if (mo != null) {
      return DateTime.utc(int.parse(m.group(3)!), mo, int.parse(m.group(2)!));
    }
  }
  m = RegExp(r'^(\d{1,2}),? ([A-Za-z]+),? (\d{4})$').firstMatch(t);
  if (m != null) {
    final mo = month(m.group(2)!);
    if (mo != null) {
      return DateTime.utc(int.parse(m.group(3)!), mo, int.parse(m.group(1)!));
    }
  }
  m = RegExp(r'^([A-Za-z]+),? (\d{4})$').firstMatch(t);
  if (m != null) {
    final mo = month(m.group(1)!);
    if (mo != null) return DateTime.utc(int.parse(m.group(2)!), mo, 1);
  }
  m = RegExp(r'^(\d{4})$').firstMatch(t);
  if (m != null) return DateTime.utc(int.parse(m.group(1)!), 1, 1);
  return null;
}
