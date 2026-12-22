/// Parses simple English time expressions into a [DateTime].
///
/// Supported forms:
///  - "in 10 minutes", "in 2 hours", "in half an hour"
///  - "at 8", "at 8pm", "at 8:30 pm", "at 20:15", "at noon", "at midnight"
///  - "tomorrow at 7", "tonight at 9", "today at 18:00"
///
/// The result is local time. Times that already passed today roll to tomorrow.
library;

/// Words used as duration units.
const _minutes = {'minute', 'minutes', 'min', 'mins'};
const _hours = {'hour', 'hours', 'hr', 'hrs'};

class ParsedTime {
  final DateTime when;
  final String matchedText;

  const ParsedTime(this.when, this.matchedText);
}

final _inDuration = RegExp(
  r'\bin\s+(\d+|an?|one|two|three|five|ten|fifteen|twenty|thirty|half\s+an?)\s+'
  r'(minutes?|mins?|hours?|hrs?)\b',
);
final _clock = RegExp(
  r'(?:\b(at|by|around|for|on)\s+)?\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?\b',
);
final _dayWord = RegExp(r'\b(today|tonight|tomorrow|this evening|this morning)\b');

const _numberWords = {
  'a': 1,
  'an': 1,
  'one': 1,
  'two': 2,
  'three': 3,
  'five': 5,
  'ten': 10,
  'fifteen': 15,
  'twenty': 20,
  'thirty': 30,
};

/// Try to read a time from anywhere in [text].
/// Returns null when nothing usable is found.
ParsedTime? parseTime(String text, DateTime now) {
  final lower = text.toLowerCase();

  final duration = _inDuration.firstMatch(lower);
  if (duration != null) {
    final amountText = duration.group(1)!.trim();
    final unit = duration.group(2)!;
    int? amount;
    if (amountText.startsWith('half')) {
      amount = 30; // only used with minutes; "half an hour" is handled below
    } else {
      amount = int.tryParse(amountText) ?? _numberWords[amountText];
    }
    if (amount != null) {
      final isHour = _hours.contains(unit);
      final minutes = isHour
          ? (amountText.startsWith('half') ? 30 : amount * 60)
          : amount;
      return ParsedTime(now.add(Duration(minutes: minutes)), duration.group(0)!);
    }
  }

  if (lower.contains('at noon')) {
    return ParsedTime(_atClock(now, 12, 0, dayWord: _dayWordIn(lower)),
        'at noon');
  }
  if (lower.contains('at midnight')) {
    return ParsedTime(_atClock(now, 0, 0, dayWord: _dayWordIn(lower)),
        'at midnight');
  }

  for (final match in _clock.allMatches(lower)) {
    // A clock time needs a marker: "at 8", "8pm", "20:15" or a day word.
    final marker = match.group(0)!.toLowerCase();
    final hasAt = marker.contains('at ') ||
        marker.contains('by ') ||
        marker.contains('around ') ||
        marker.contains('for ') ||
        marker.contains('on ');
    final hasSuffix = match.group(4) != null;
    final hasColon = match.group(3) != null;
    final day = _dayWordIn(lower);
    if (!hasAt && !hasSuffix && !hasColon && day == null) continue;

    var hour = int.parse(match.group(2)!);
    final minute = match.group(3) == null ? 0 : int.parse(match.group(3)!);
    final suffix = match.group(4)?.replaceAll('.', '');
    if (minute > 59 || hour > 23) continue;

    if (suffix == 'pm' || suffix == 'p.m') {
      if (hour < 1 || hour > 12) continue;
      if (hour != 12) hour += 12;
    } else if (suffix == 'am' || suffix == 'a.m') {
      if (hour < 1 || hour > 12) continue;
      if (hour == 12) hour = 0;
    } else if (hour > 23) {
      continue;
    } else if (day != null &&
        (day == 'tonight' || day == 'this evening') &&
        hour >= 1 &&
        hour <= 11) {
      // "tonight at 8" means 20:00, not 08:00.
      hour += 12;
    } else if (hour >= 1 && hour <= 7) {
      // Bare "at 7" in the evening is ambiguous; if the morning time
      // already passed, move it to the evening.
      final candidate = _atClock(now, hour, minute, dayWord: day);
      if (candidate.isBefore(now) && day == null) {
        final evening = _atClock(now, hour + 12, minute);
        if (evening.isAfter(now)) {
          return ParsedTime(evening, match.group(0)!);
        }
      }
    }
    return ParsedTime(_atClock(now, hour, minute, dayWord: day),
        match.group(0)!);
  }
  return null;
}

String? _dayWordIn(String lower) {
  final m = _dayWord.firstMatch(lower);
  return m?.group(1);
}

DateTime _atClock(DateTime now, int hour, int minute, {String? dayWord}) {
  var day = DateTime(now.year, now.month, now.day, hour, minute);
  if (dayWord == 'tomorrow') {
    return day.add(const Duration(days: 1));
  }
  if ((dayWord == 'today' ||
          dayWord == 'tonight' ||
          dayWord == 'this evening' ||
          dayWord == 'this morning') &&
      day.isBefore(now)) {
    // A named day that already passed stays in the past only when the
    // caller asked for it. For voice commands, roll to tomorrow.
    return day.add(const Duration(days: 1));
  }
  if (dayWord != null) return day;
  if (!day.isAfter(now)) {
    day = day.add(const Duration(days: 1));
  }
  return day;
}

/// Removes the time expression from [text] and returns the rest.
String stripTime(String text, [String? matched]) {
  var out = text;
  if (matched != null && matched.isNotEmpty) {
    out = out.replaceFirst(RegExp(RegExp.escape(matched), caseSensitive: false), ' ');
  }
  out = out.replaceAll(_dayWord, ' ');
  out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
  return out;
}

// Keep the sets referenced so the analyzer does not flag them as unused
// when the parser is extended for "seconds".
// ignore: unused_element
bool _isMinute(String unit) => _minutes.contains(unit);
