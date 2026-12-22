import 'intent.dart';
import 'time_parser.dart';

/// Rule-based English command parser.
///
/// It runs first for every utterance. Anything it cannot read becomes an
/// [IntentKind.unknown] intent, which is the only kind that may go to an AI.
class IntentParser {
  final DateTime Function() _clock;

  /// Words the user chose to hide the mascot (default: "boom").
  List<String> hidePhrases;

  /// Words the user chose to call the mascot (default: "buffy").
  List<String> showPhrases;

  /// The first call word, for short labels.
  String get showPhrase => showPhrases.isEmpty ? 'buffy' : showPhrases.first;

  IntentParser({
    DateTime Function()? clock,
    this.hidePhrases = const [],
    this.showPhrases = const ['hey buffy', 'buffy'],
  }) : _clock = clock ?? DateTime.now;

  ParsedIntent parse(String utterance) {
    final raw = utterance.trim();
    final text = _normalize(raw);
    if (text.isEmpty) return ParsedIntent(IntentKind.unknown, raw);
    final now = _clock();

    // 0. Hide the floating mascot: the user's word, or the default words.
    if (_isHideCommand(text)) {
      return ParsedIntent(IntentKind.hideMascot, raw);
    }

    // 1. Reminders: "remind me to <title> [at <time>]"
    final remind = RegExp(
      r'^(?:hey \w+,?\s*)?(?:please\s+)?remind me (?:to|about|that i need to)\s+(.+)$',
    ).firstMatch(text);
    if (remind != null) {
      final body = remind.group(1)!.trim();
      final time = parseTime(body, now);
      final title = _cleanTitle(stripTime(body, time?.matchedText));
      if (time == null) {
        return ParsedIntent(IntentKind.addReminder, raw,
            target: title, missingTime: true);
      }
      return ParsedIntent(IntentKind.addReminder, raw,
          target: title.isEmpty ? 'Reminder' : title, when: time.when);
    }

    // 2. List: "what's on my list", "show my tasks"
    if (RegExp(r"\b(what'?s|what is|show|read|list)\b.*\b(list|tasks?|to.?dos?)\b")
            .hasMatch(text) ||
        text == 'my list' ||
        text == 'my tasks') {
      return ParsedIntent(IntentKind.listTasks, raw);
    }

    // 3. Complete: "mark X done", "complete X", "i finished X"
    final done = RegExp(
      r'^(?:please\s+)?(?:mark\s+(.+?)\s+(?:as\s+)?(?:done|finished|complete)|'
      r'complete\s+(.+)|finish\s+(.+)|i finished\s+(.+)|i did\s+(.+)|done with\s+(.+))$',
    ).firstMatch(text);
    if (done != null) {
      final title = done
          .groups([1, 2, 3, 4, 5, 6])
          .whereType<String>()
          .first
          .trim();
      return ParsedIntent(IntentKind.completeTask, raw, target: _cleanTitle(title));
    }

    // 4. Delete: "delete X", "remove X from my list"
    final remove = RegExp(
      r'^(?:please\s+)?(?:delete|remove|cancel)\s+(.+?)(?:\s+from (?:my )?(?:list|tasks?|to.?dos?))?$',
    ).firstMatch(text);
    if (remove != null) {
      return ParsedIntent(IntentKind.deleteTask, raw,
          target: _cleanTitle(remove.group(1)!));
    }

    // 5. Alarm: "set an alarm for 10 am", "open the alarm app and set alarm
    //    for 10 am", "wake me up at 7:30". A command with no time asks for one.
    if (text == 'alarm' ||
        RegExp(r'^(?:please\s+)?(?:(?:open|launch)\s+.*?\s+and\s+)?'
                r'(?:set|put|create|add)\s+(?:an?\s+)?alarm$')
            .hasMatch(text)) {
      return ParsedIntent(IntentKind.setAlarm, raw, missingTime: true);
    }
    final alarm = RegExp(
      r'^(?:please\s+)?'
      r'(?:(?:open|launch)\s+(?:the\s+)?(?:alarm|clock|google clock)\s+'
      r'(?:app\s+)?and\s+(?:then\s+)?)?'
      r'(?:(?:set|put|create|add)\s+(?:an?\s+)?(?:alarm|wake up call)\s+'
      r'(?:for\s+|at\s+|on\s+|by\s+|to\s+)?'
      r'(.+)|wake me up\s+(?:at\s+|on\s+)?(.+))$',
    ).firstMatch(text);
    if (alarm != null) {
      final body = (alarm.group(1) ?? alarm.group(2) ?? '').trim();
      final time = body.isEmpty ? null : parseTime(body, now);
      if (time == null) {
        return ParsedIntent(IntentKind.setAlarm, raw, missingTime: true);
      }
      return ParsedIntent(IntentKind.setAlarm, raw, when: time.when);
    }

    // 6. Call: "call <name>"
    final call = RegExp(r'^(?:please\s+)?(?:call|phone|dial|ring)\s+(.+)$')
        .firstMatch(text);
    if (call != null) {
      var name = call.group(1)!.trim();
      var app = 'phone';
      final on = RegExp(r'\s+(?:on|with)\s+(whatsapp|whats app|telegram)$')
          .firstMatch(name);
      if (on != null) {
        app = 'whatsapp';
        name = name.substring(0, on.start).trim();
      }
      return ParsedIntent(IntentKind.callContact, raw,
          target: _cleanTitle(name), app: app);
    }

    // 6b. Reply: "reply I am late to Anna on WhatsApp",
    //     "reply to Anna on Instagram saying I am late"
    final replyTo = RegExp(
      r'^(?:please\s+)?reply\s+to\s+([a-z][a-z .’]*?)'
      r'(?:\s+on\s+(whatsapp|whats app|instagram|insta|ig))?\s+'
      r'(?:saying|that|with)\s+(.+)$',
    ).firstMatch(text);
    if (replyTo != null) {
      final name = _cleanTitle(replyTo.group(1)!);
      final body = _cleanTitle(replyTo.group(3)!);
      if (name.isNotEmpty && body.isNotEmpty) {
        return ParsedIntent(IntentKind.sendMessage, raw,
            target: name,
            message: body,
            app: _messageApp(replyTo.group(2)));
      }
    }
    final replyBody = RegExp(
      r'^(?:please\s+)?reply\s+(.+?)\s+to\s+([a-z][a-z .’]*?)'
      r'(?:\s+on\s+(whatsapp|whats app|instagram|insta|ig))?$',
    ).firstMatch(text);
    if (replyBody != null) {
      final body = _cleanTitle(replyBody.group(1)!);
      final name = _cleanTitle(replyBody.group(2)!);
      if (name.isNotEmpty && body.isNotEmpty) {
        return ParsedIntent(IntentKind.sendMessage, raw,
            target: name,
            message: body,
            app: _messageApp(replyBody.group(3)));
      }
    }

    // 7. Message: "open WhatsApp and message Anna saying I am late",
    //    "send a message to Anna saying I am late", "text Anna that I am late"
    final send = RegExp(
      r'^(?:please\s+)?'
      r'(?:open\s+([a-z0-9 ]+?)\s+and\s+)?'
      r'(?:send\s+(?:a\s+)?(?:message|text)\s+to|message|text|whatsapp|'
      r'whats app|telegram|sms)\s+'
      r"([a-z][a-z .’]*?)\s+"
      r'(?:saying|that|with\s+(?:the\s+)?(?:text|message)|about)\s+(.+)$',
    ).firstMatch(text);
    if (send != null) {
      var app = send.group(1)?.trim();
      final name = _cleanTitle(send.group(2)!);
      final body = _cleanTitle(send.group(3)!);
      if (app == null) {
        final first = text.split(' ').first;
        if (first == 'whatsapp' || first == 'telegram' || first == 'sms') {
          app = first;
        }
      }
      if (name.isNotEmpty && body.isNotEmpty) {
        return ParsedIntent(IntentKind.sendMessage, raw,
            target: name, message: body, app: _messageApp(app));
      }
    }

    // 8. Add a task: "add X to my list", "add a task X", "note down X"
    final add = RegExp(
      r'^(?:please\s+)?(?:add\s+(?:a\s+)?(?:task\s+|to.?do\s+)?(.+?)(?:\s+to (?:my )?(?:list|tasks?|to.?dos?))?|'
      r'note down\s+(.+)|put\s+(.+?)\s+on my list)$',
    ).firstMatch(text);
    if (add != null && !text.startsWith('add to ')) {
      final title = add.groups([1, 2, 3]).whereType<String>().first.trim();
      if (title.isNotEmpty) {
        return ParsedIntent(IntentKind.addTask, raw, target: _cleanTitle(title));
      }
    }

    // 9. Open an app and do a thing in it:
    //    "open YouTube and search for cats", "open YouTube and play lofi"
    final openAnd = RegExp(
      r'^(?:please\s+)?(?:open|launch|start)\s+(.+?)\s+and\s+(?:then\s+)?'
      r'(search(?:\s+for)?|look\s+up|find|play)\s+(.+)$',
    ).firstMatch(text);
    if (openAnd != null) {
      final app = _cleanTitle(openAnd.group(1)!);
      final verb = openAnd.group(2)!;
      var query = openAnd.group(3)!.trim();
      final tail = RegExp(r'\s+(?:on|in)\s+(?:the\s+)?([a-z][a-z ]*)$')
          .firstMatch(query);
      if (tail != null && _knownApp(tail.group(1)!) != null) {
        query = query.substring(0, tail.start).trim();
      }
      if (query.isNotEmpty) {
        if (verb.startsWith('play')) {
          return ParsedIntent(IntentKind.playMedia, raw,
              target: _cleanTitle(query), app: app);
        }
        return ParsedIntent(IntentKind.searchMedia, raw,
            target: _cleanTitle(query), app: app);
      }
    }

    // 10. Play media: "play <words> [on YouTube]", "watch <words>"
    final play =
        RegExp(r'^(?:please\s+)?(?:play|watch)\s+(.+)$').firstMatch(text);
    if (play != null) {
      var body = play.group(1)!.trim();
      String? app;
      final tail =
          RegExp(r'\s+(?:on|in)\s+(?:the\s+)?([a-z][a-z ]*)$').firstMatch(body);
      if (tail != null) {
        final known = _knownApp(tail.group(1)!);
        if (known != null) {
          app = known;
          body = body.substring(0, tail.start).trim();
        }
      }
      if (body.isNotEmpty && body != 'store') {
        return ParsedIntent(IntentKind.playMedia, raw,
            target: _cleanTitle(body), app: app ?? 'youtube');
      }
    }

    // 11a. Search in a named app: "search YouTube for cats",
    //      "search in google for news"
    final searchIn = RegExp(
      r'^(?:please\s+)?(?:search|look\s+up|find)\s+(?:in\s+|on\s+)?'
      r'(youtube|you\s+tube|spotify|google\s+maps|maps|play\s+store|google|chrome|browser)\s+'
      r'(?:for\s+)?(.+)$',
    ).firstMatch(text);
    if (searchIn != null) {
      final app = _knownApp(searchIn.group(1)!);
      final body = searchIn.group(2)!.trim();
      if (app != null && body.isNotEmpty) {
        return ParsedIntent(IntentKind.searchMedia, raw,
            target: _cleanTitle(body), app: app);
      }
    }

    // 11b. Search: "search for cats", "google news"
    final search = RegExp(
      r'^(?:please\s+)?(?:search(?:\s+for)?|look\s+up|google|find)\s+(.+)$',
    ).firstMatch(text);
    if (search != null) {
      var body = search.group(1)!.trim();
      String? app;
      final tail =
          RegExp(r'\s+(?:on|in)\s+(?:the\s+)?([a-z][a-z ]*)$').firstMatch(body);
      if (tail != null) {
        final known = _knownApp(tail.group(1)!);
        if (known != null) {
          app = known;
          body = body.substring(0, tail.start).trim();
        }
      }
      if (body.isNotEmpty) {
        if (app == null && text.startsWith('google ')) app = 'google';
        return ParsedIntent(IntentKind.searchMedia, raw,
            target: _cleanTitle(body), app: app);
      }
    }

    // 12. Open an app: "open <app>"
    final open = RegExp(
      r'^(?:please\s+)?(?:open|launch|start)\s+(?:the\s+)?(.+?)(?:\s+app)?$',
    ).firstMatch(text);
    if (open != null) {
      final app = open.group(1)!.trim();
      if (app.isNotEmpty && app != 'my list' && app != 'app') {
        return ParsedIntent(IntentKind.openApp, raw, target: _cleanTitle(app));
      }
    }

    return ParsedIntent(IntentKind.unknown, raw);
  }

  /// App names the search and play commands can target.
  static const _searchApps = {
    'youtube': 'youtube',
    'you tube': 'youtube',
    'spotify': 'spotify',
    'google maps': 'maps',
    'maps': 'maps',
    'play store': 'play store',
    'google play': 'play store',
    'google': 'google',
    'chrome': 'browser',
    'browser': 'browser',
    'internet': 'browser',
  };

  static String? _knownApp(String name) => _searchApps[name.trim()];

  /// Which app takes the message. Default is the phone's own SMS app.
  static String _messageApp(String? app) {
    final key = (app ?? '').toLowerCase().trim();
    if (key.isEmpty) return 'sms';
    if (key.contains('whats')) return 'whatsapp';
    if (key.contains('insta') || key == 'ig') return 'instagram';
    if (key.contains('telegram')) return 'telegram';
    if (key.contains('message') || key.contains('sms')) return 'sms';
    return key;
  }

  /// Words that hide the mascot. The user can add one more word.
  static const _defaultHideWords = {
    'boom',
    'hide',
    'hide yourself',
    'hide you',
    'go away',
    'disappear',
    'vanish',
    'bye',
    'bye bye',
    'goodbye',
    'good bye',
    'stop showing',
    'stop showing yourself',
  };

  bool _isHideCommand(String text) {
    if (_defaultHideWords.contains(text)) return true;
    for (final phrase in hidePhrases) {
      final clean = phrase.trim().toLowerCase();
      if (clean.isNotEmpty && clean == text) return true;
    }
    return false;
  }

  String _normalize(String text) {
    var t = text.toLowerCase().replaceAll('’', "'");
    // "whats" -> "what's"
    t = t.replaceAll(RegExp(r"\bwhats\b"), "what's");
    // Strip punctuation at the ends and collapse spaces.
    t = t.replaceAll(RegExp(r'[.!?,;]+$'), '');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    // Drop the words the user picked to call Buffy: "hey buffy please ...".
    for (final phrase in showPhrases) {
      final show = phrase.trim().toLowerCase();
      if (show.isEmpty) continue;
      final pattern =
          show.split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+');
      t = t.replaceFirst(RegExp('^$pattern[,\\s]+'), '').trim();
    }
    // Drop a leading wake word or polite filler.
    t = t.replaceFirst(
      RegExp(r'^(?:hey |ok |okay |yo )?(?:buffy|buffi|buffie)[,\s]+'), '');
    t = t.replaceFirst(
      RegExp(r'^(?:please\s+)?(?:can|could|would|will) you (?:please\s+)?'), '');
    t = t.replaceFirst(RegExp(r'^(?:please|now)\s+'), '');
    return t.trim();
  }

  static String _cleanTitle(String text) {
    return text
        .replaceAll(RegExp(r'^(?:to |about |that )'), '')
        .replaceAll(RegExp(r'\b(?:please|for me)\b'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s\-,:;]+|[\s\-,:;]+$'), '')
        .trim();
  }
}
