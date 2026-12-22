import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../core/intent.dart';
import '../core/intent_parser.dart';
import '../core/permission_gate.dart';
import '../core/time_parser.dart';
import '../data/database.dart';
import '../data/secure_store.dart';
import '../services/media_search.dart';
import '../services/platform_bridge.dart';
import '../services/reminders.dart';

/// One line in the chat.
class ChatMessage {
  final bool fromBot;
  final String text;
  final DateTime time;

  /// Small gray line under a bot message: what the gate decided.
  final String? note;

  ChatMessage(this.fromBot, this.text, {DateTime? time, this.note})
      : time = time ?? DateTime.now();
}

/// A new message from one of the watched apps.
class IncomingMessage {
  final String sender;
  final String text;
  final String app;

  const IncomingMessage(this.sender, this.text, this.app);
}

/// An action the assistant waits to run until the user says yes.
class PendingConfirm {
  final ParsedIntent intent;
  final String question;

  const PendingConfirm(this.intent, this.question);
}

/// Runs the loop: parse, ask the gate, act, log, reply.
class BotController extends ChangeNotifier {
  final CompanionDb db;
  final SecureStore store;
  final ReminderService reminderService;
  final PlatformBridge bridge;
  final IntentParser _parser;

  BotController({
    required this.db,
    required this.store,
    required this.reminderService,
    required this.bridge,
    IntentParser? parser,
  }) : _parser = parser ?? IntentParser();

  /// Lets the parser know the words the user picked.
  void _syncParserWords() {
    _parser.hidePhrases = splitWords(hideWord);
    _parser.showPhrases = List<String>.from(showWords);
  }

  bool cloudAiEnabled = false;
  bool appLockEnabled = false;
  bool unlocked = false;
  bool overlayEnabled = false;
  bool wakeWordEnabled = false;

  /// Name the user gave the companion.
  String companionName = 'Buffy';

  /// Words the user says to call the mascot, and to hide it.
  List<String> showWords = List<String>.from(SecureStore.defaultShowWords);
  String hideWord = 'boom';

  /// First call word, for short labels.
  String get showWord => showWords.isEmpty ? 'buffy' : showWords.first;

  /// Body colour of the mascot as 0xAARRGGBB.
  int bodyColor = 0xFF9B7BD4;

  /// True when contacts and phone permission are already granted.
  bool contactsGranted = false;

  /// True while a command is being parsed and run.
  bool isWorking = false;

  /// Text a screen wants to put in the Chat box, without sending it.
  String? draftCommand;

  /// True while the wake word asked "What do you want?" and Buffy waits.
  bool askingInApp = false;

  /// False after the hide word, until the call word brings her back.
  bool mascotVisible = true;

  /// A short reaction bubble shown inside the app, like "Okay, bye!".
  String? reaction;
  Timer? _reactionTimer;

  /// The last new message from WhatsApp or Instagram.
  IncomingMessage? incoming;

  /// Contacts whose messages Buffy may read.
  List<String> watchedContacts = const [];

  /// True when the phone allows Buffy to read notifications.
  bool notificationAccess = false;

  /// A short line for the settings sheet (for example a missing permission).
  String? settingsNotice;
  bool _pendingOverlayEnable = false;

  final List<ChatMessage> messages = [];
  List<Task> tasks = const [];
  List<Task> doneTasks = const [];
  List<Reminder> reminderList = const [];
  List<ActionLog> logs = const [];
  PendingConfirm? pending;
  String? _waitingReminderTitle;

  /// Set when a reminder was saved without exact alarms.
  bool lastReminderInexact = false;

  Future<void> load() async {
    cloudAiEnabled = await store.cloudAiEnabled();
    appLockEnabled = await store.appLockEnabled();
    overlayEnabled = await store.overlayEnabled();
    wakeWordEnabled = await store.wakeWordEnabled();
    companionName = await store.companionName();
    showWords = await store.showWords();
    hideWord = await store.hideWord();
    bodyColor = await store.bodyColor();
    contactsGranted = await bridge.hasContactsPermission();
    watchedContacts = await store.watchedContacts();
    notificationAccess = await bridge.hasNotificationAccess();
    await bridge.setWatchedContacts(watchedContacts);
    final pendingMessage = await bridge.consumeMessage();
    if (pendingMessage != null) {
      incoming = IncomingMessage(
        pendingMessage['sender'] ?? '',
        pendingMessage['text'] ?? '',
        pendingMessage['app'] ?? 'WhatsApp',
      );
    }
    unlocked = !appLockEnabled;
    _syncParserWords();
    await _pushMascotSettings();
    await refreshLists();
    if (messages.isEmpty) {
      messages.add(ChatMessage(
        true,
        'Hi, I am $companionName. Say "remind me to call mom at 8 pm", '
        '"add milk to my list", "call Anna", "message Anna saying I am late", '
        '"set an alarm for 10 am", or "play despacito". '
        'Say "${showWords.isEmpty ? 'hey buffy' : showWords.first}" or tap me '
        'on your screen to talk.',
        note: 'Private mode: everything runs on this phone.',
      ));
    }
    notifyListeners();
  }

  /// Runs when the app comes back to the front.
  Future<void> onAppResumed() async {
    if (_pendingOverlayEnable && await bridge.hasOverlayPermission()) {
      _pendingOverlayEnable = false;
      settingsNotice = null;
      await _applyOverlay(true);
    }
    contactsGranted = await bridge.hasContactsPermission();
    notificationAccess = await bridge.hasNotificationAccess();
    final waiting = await bridge.consumeMessage();
    if (waiting != null) {
      incoming = IncomingMessage(
        waiting['sender'] ?? '',
        waiting['text'] ?? '',
        waiting['app'] ?? 'WhatsApp',
      );
    }
    notifyListeners();
    await bridge.applyAssistantFlags(
      overlay: overlayEnabled,
      wake: wakeWordEnabled,
    );
    await _pushMascotSettings();
    final pendingText = await bridge.consumePendingCommand();
    if (pendingText != null) {
      await submitFromVoice(pendingText);
    }
  }

  /// A command that came from the wake word or the walking mascot.
  Future<void> submitFromVoice(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    if (appLockEnabled && !unlocked) {
      await bridge.showBubble('Unlock Buffy first, then ask again.');
      return;
    }
    await submit(text);
  }

  Future<void> refreshLists() async {
    tasks = await db.openTasks();
    doneTasks = await db.completedTasks();
    reminderList = await db.dueReminders();
    logs = await db.recentLog();
    notifyListeners();
  }

  // ---------------------------------------------------------------- input

  Future<void> submit(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    messages.add(ChatMessage(false, text));
    isWorking = true;
    notifyListeners();
    try {
      await _handle(text);
    } finally {
      isWorking = false;
      notifyListeners();
    }
  }

  Future<void> _handle(String text) async {
    // The bot asked "when?" for a reminder and now waits for a time.
    final waitingTitle = _waitingReminderTitle;
    if (waitingTitle != null) {
      final time = parseTime(text, DateTime.now());
      if (time == null) {
        _say('I need a time for that, like "8 pm" or "in 20 minutes".');
        return;
      }
      _waitingReminderTitle = null;
      await _createReminder(waitingTitle, time.when);
      return;
    }

    final intent = _parser.parse(text);
    final gate = PermissionGate(cloudAiEnabled: cloudAiEnabled);
    final verdict = gate.evaluate(intent);
    await _log(intent, verdict);

    switch (verdict.decision) {
      case GateDecision.refuse:
        _say(verdict.reason, note: 'Refused: ${verdict.reason}');
      case GateDecision.askFirst:
        pending = PendingConfirm(intent, _questionFor(intent));
        notifyListeners();
      case GateDecision.run:
        await _execute(intent);
    }
  }

  /// Puts a phrase in the Chat box without sending it.
  void setDraft(String text) {
    draftCommand = text;
    notifyListeners();
  }

  void clearDraft() {
    draftCommand = null;
  }

  /// Makes sure contacts and phone can be used. The system asks once; when
  /// the user allows it, the command that needed it continues at once.
  Future<bool> ensureContactsAccess() async {
    if (await bridge.hasContactsPermission()) {
      if (!contactsGranted) {
        contactsGranted = true;
        notifyListeners();
      }
      return true;
    }
    final granted = await bridge.requestContactsPermissions();
    contactsGranted = granted;
    notifyListeners();
    return granted;
  }

  String _questionFor(ParsedIntent intent) {
    switch (intent.kind) {
      case IntentKind.deleteTask:
        return 'Delete "${intent.target}" from your list?';
      case IntentKind.callContact:
        return 'Call ${intent.target} now?';
      case IntentKind.sendMessage:
        return 'Open ${intent.app == 'sms' ? 'messages' : intent.app} and '
            'prepare a message to ${intent.target}? You still press send.';
      default:
        return 'This needs cloud AI. Send your words to the cloud AI provider?';
    }
  }

  Future<void> confirmYes() async {
    final p = pending;
    pending = null;
    if (p == null) return;
    final gate = const PermissionGate();
    final verdict = const GateVerdict(GateDecision.run, 'You said yes.');
    await _log(p.intent, verdict, detail: 'confirmed: ${p.intent.target}');
    await _execute(p.intent, gate: gate);
  }

  Future<void> confirmNo() async {
    final p = pending;
    pending = null;
    if (p == null) return;
    await _log(p.intent, const GateVerdict(GateDecision.refuse, 'You said no.'),
        detail: 'cancelled: ${p.intent.target}');
    _say('Okay, I did not do it.');
  }

  // --------------------------------------------------------------- execute

  Future<void> _execute(ParsedIntent intent, {PermissionGate? gate}) async {
    switch (intent.kind) {
      case IntentKind.addTask:
        final title = intent.target ?? '';
        if (title.isEmpty) {
          _say('What should I add to your list?');
          return;
        }
        await db.addTask(title);
        await refreshLists();
        _say('Added to your list: "$title".');

      case IntentKind.addReminder:
        final title = intent.target ?? '';
        if (title.isEmpty) {
          _say('What should I remind you about?');
          return;
        }
        if (intent.missingTime || intent.when == null) {
          _waitingReminderTitle = title;
          _say('When should I remind you to $title?');
          return;
        }
        await _createReminder(title, intent.when!);

      case IntentKind.setAlarm:
        if (intent.missingTime || intent.when == null) {
          _say('For what time should I set the alarm?');
          return;
        }
        final when = intent.when!;
        final clock = formatClock(when).replaceFirst(RegExp(r'^\d+/\d+ '), '');
        final result = await bridge.setAlarm(when.hour, when.minute);
        if (result.ok && result.needsConfirm) {
          _say('I opened your clock for $clock. Tap Save to set the alarm.',
              note: 'Your clock app asked for the last step.');
        } else if (result.ok) {
          _say('Alarm set for $clock.', note: 'Set in your clock app.');
        } else {
          _say('I could not set the alarm. Open your clock app and set it '
              'there, or check that the clock app is installed.');
        }

      case IntentKind.listTasks:
        await refreshLists();
        _say(_describeList());

      case IntentKind.completeTask:
        final query = intent.target ?? '';
        final match = _findTask(query);
        if (match == null) {
          _say('I could not find "$query" on your list.');
          return;
        }
        await (db.update(db.tasks)..where((t) => t.id.equals(match.id)))
            .write(TasksCompanion(
          done: const Value(true),
          doneAt: Value(DateTime.now()),
        ));
        await refreshLists();
        _say('Done: "${match.title}".');

      case IntentKind.deleteTask:
        final query = intent.target ?? '';
        final match = _findTask(query);
        if (match == null) {
          _say('I could not find "$query" on your list.');
          return;
        }
        await (db.delete(db.tasks)..where((t) => t.id.equals(match.id))).go();
        await refreshLists();
        _say('Deleted "${match.title}" from your list.');

      case IntentKind.searchMedia:
        final query = intent.target ?? '';
        if (query.isEmpty) {
          _say('What should I search for?');
          return;
        }
        final out = await bridge.searchInApp(query, intent.app);
        if (!out.ok) {
          _say('I could not search for "$query".');
        } else if (out.appOnly) {
          _say('${out.label ?? 'That app'} does not take a search from me. '
              'I opened it.');
        } else {
          _say('Searching ${out.label ?? 'the web'} for "$query".');
        }

      case IntentKind.playMedia:
        final query = intent.target ?? '';
        if (query.isEmpty) {
          _say('What should I play?');
          return;
        }
        final app = (intent.app ?? 'youtube').toLowerCase();
        if (app.contains('spotify')) {
          final out = await bridge.searchInApp(query, 'spotify');
          _say(out.ok
              ? 'Searching Spotify for "$query".'
              : 'I could not open Spotify for "$query".');
          return;
        }
        if (app.contains('youtube')) {
          // Find the first video and play it directly.
          final id = await firstYouTubeVideoId(query);
          if (id != null) {
            final opened = await bridge.playYouTube(id);
            if (opened) {
              _say('Playing "$query" on YouTube.');
              return;
            }
          }
          final out = await bridge.searchInApp(query, 'youtube');
          if (out.ok && !out.appOnly) {
            _say('I could not start the video. Searching YouTube for "$query".');
          } else {
            _say('I could not open YouTube for "$query".');
          }
          return;
        }
        final out = await bridge.searchInApp(query, app);
        _say(out.ok
            ? 'Searching ${out.label ?? app} for "$query".'
            : 'I could not search for "$query".');

      case IntentKind.openApp:
        final name = intent.target ?? '';
        final result = await bridge.openApp(name);
        if (result.found) {
          _say('Opening ${result.label ?? name}.');
        } else {
          _say('I could not find an app called "$name" on this phone.');
        }

      case IntentKind.callContact:
        final name = intent.target ?? '';
        if (!await ensureContactsAccess()) {
          _say('I need contacts and phone permission to call. Allow it, '
              'then try again.');
          return;
        }
        final who = await bridge.callContact(name, app: intent.app);
        if (who == null) {
          _say('I could not find "$name" in your contacts. Say the full '
              'name, or check the contacts permission.');
        } else {
          _say('Calling $who.', note: 'The phone shows the call screen.');
        }

      case IntentKind.sendMessage:
        final name = intent.target ?? '';
        final body = intent.message ?? '';
        if (!await ensureContactsAccess()) {
          _say('I need contacts permission to find $name. Allow it, then '
              'try again.');
          return;
        }
        // WhatsApp and Instagram replies go straight from the message
        // notification. The app asks for your yes before this runs.
        final appKey = (intent.app ?? '').toLowerCase();
        if ((appKey.contains('whats') || appKey.contains('insta')) &&
            await bridge.sendAppReply(name, body, appKey)) {
          incoming = null;
          _say('Replied to $name on ${appKey.contains('insta') ? 'Instagram' : 'WhatsApp'}.',
              note: 'Sent with the message notification.');
          return;
        }
        final who = await bridge.sendMessage(name, body, app: intent.app);
        if (who == null) {
          _say('I could not find "$name" on this phone, so I did not '
              'write the message. For Instagram, open the chat once and '
              'keep the message notification on.');
        } else {
          _say('Message to $who is ready. Press send in the app.',
              note: 'Nothing was sent for you.');
        }

      case IntentKind.hideMascot:
        await bridge.setMascotHidden(true);
        _say('Okay, I am hiding. Say "${showWord}" when you need me.');

      case IntentKind.unknown:
        _say('Cloud AI is not connected yet (Phase 4). '
            'I can set reminders, keep your list and open apps.');
    }
  }

  bool _askedNotificationPermission = false;

  Future<void> _createReminder(String title, DateTime when) async {
    final id = await db.addReminder(title, when);
    String note = 'On this phone only.';
    if (reminderService.isReady) {
      // Ask only when a reminder is first used.
      if (!_askedNotificationPermission) {
        _askedNotificationPermission = true;
        await reminderService.requestPermissions();
      }
      try {
        final mode = await reminderService.schedule(id, title, when);
        lastReminderInexact = mode == 'inexact';
        note = mode == 'exact'
            ? 'Exact alarm set on this phone.'
            : 'Exact alarms are off, so it may arrive a few minutes late.';
      } catch (_) {
        note = 'Saved, but the notification could not be scheduled.';
      }
    } else {
      note = 'Saved. Notifications are not ready on this device.';
    }
    await refreshLists();
    _say('Reminder set for ${formatClock(when)}: "$title".', note: note);
  }

  Task? _findTask(String query) {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return null;
    for (final t in tasks) {
      if (t.title.toLowerCase() == q) return t;
    }
    for (final t in tasks) {
      final title = t.title.toLowerCase();
      if (title.contains(q) || q.contains(title)) return t;
    }
    return null;
  }

  String _describeList() {
    final open = tasks.where((t) => !t.done).toList();
    final upcoming = reminderList.where((r) => !r.fired).toList();
    if (open.isEmpty && upcoming.isEmpty) {
      return 'Your list is empty.';
    }
    final lines = <String>[];
    if (open.isNotEmpty) {
      lines.add('On your list:');
      for (final t in open) {
        lines.add('• ${t.title}');
      }
    }
    if (upcoming.isNotEmpty) {
      lines.add('Reminders:');
      for (final r in upcoming) {
        lines.add('• ${formatClock(r.fireAt)} — ${r.title}');
      }
    }
    return lines.join('\n');
  }

  Future<void> _log(ParsedIntent intent, GateVerdict verdict,
      {String? detail}) async {
    await db.into(db.actionLogs).insert(ActionLogsCompanion.insert(
          time: DateTime.now(),
          action: intent.kind.name,
          decision: verdict.decision.name,
          detail: detail ?? (intent.target ?? verdict.reason),
        ));
  }

  void _say(String text, {String? note}) {
    messages.add(ChatMessage(true, text, note: note));
    notifyListeners();
    // Show the reply next to the floating mascot when it is on screen.
    bridge.showBubble(text);
    // Keep the log fresh for the Log tab.
    db.recentLog().then((v) {
      logs = v;
      notifyListeners();
    });
  }

  // --------------------------------------------------------- manual edits

  Future<void> addTaskManually(String title) async {
    await db.addTask(title);
    await refreshLists();
  }

  Future<void> completeTaskManually(Task task) async {
    await (db.update(db.tasks)..where((t) => t.id.equals(task.id)))
        .write(TasksCompanion(
      done: const Value(true),
      doneAt: Value(DateTime.now()),
    ));
    await refreshLists();
  }

  Future<void> deleteTaskManually(Task task) async {
    await (db.delete(db.tasks)..where((t) => t.id.equals(task.id))).go();
    await refreshLists();
  }

  Future<void> deleteReminder(Reminder reminder) async {
    await (db.delete(db.reminders)..where((r) => r.id.equals(reminder.id)))
        .go();
    await reminderService.cancel(reminder.id);
    await refreshLists();
  }

  /// Puts a deleted task back. Used by the Undo action in List.
  Future<void> restoreTask(String title) async {
    await addTaskManually(title);
  }

  /// Puts a deleted reminder back and schedules it again.
  Future<void> restoreReminder(String title, DateTime when) async {
    final id = await db.addReminder(title, when);
    if (reminderService.isReady && when.isAfter(DateTime.now())) {
      try {
        await reminderService.schedule(id, title, when);
      } catch (_) {}
    }
    await refreshLists();
  }

  // -------------------------------------------------------------- settings

  Future<void> setAppLock(bool on) async {
    appLockEnabled = on;
    await store.setAppLock(on);
    if (!on) unlocked = true;
    notifyListeners();
  }

  Future<void> setCloudAi(bool on) async {
    cloudAiEnabled = on;
    await store.setCloudAi(on);
    notifyListeners();
  }

  /// Turns the walking mascot on the home screen on or off.
  Future<void> setOverlay(bool on) async {
    settingsNotice = null;
    if (on) {
      final allowed = await bridge.hasOverlayPermission();
      if (!allowed) {
        _pendingOverlayEnable = true;
        settingsNotice =
            'Allow "Display over other apps" for Buffy, then come back.';
        notifyListeners();
        await bridge.openOverlaySettings();
        return;
      }
    }
    await _applyOverlay(on);
  }

  Future<void> _applyOverlay(bool on) async {
    overlayEnabled = on;
    await store.setOverlay(on);
    await bridge.applyAssistantFlags(
      overlay: overlayEnabled,
      wake: wakeWordEnabled,
    );
    notifyListeners();
  }

  Future<void> _pushMascotSettings() async {
    await bridge.setMascotSettings(
      showWords: showWords,
      hideWord: hideWord,
      color: bodyColor,
      name: companionName,
    );
  }

  /// Saves the words the user says to call the mascot (comma separated).
  Future<void> setShowWords(String words) async {
    final list = splitWords(words);
    if (list.isEmpty) return;
    showWords = list;
    await store.setShowWords(list);
    _syncParserWords();
    await _pushMascotSettings();
    notifyListeners();
  }

  /// Adds one call word to the list.
  Future<void> addShowWord(String word) async {
    final clean = word.trim().toLowerCase();
    if (clean.isEmpty || showWords.contains(clean)) return;
    await setShowWords([...showWords, clean].join(', '));
  }

  Future<void> removeShowWord(String word) async {
    final list = showWords.where((w) => w != word).toList();
    if (list.isEmpty) {
      settingsNotice = 'Keep at least one call word.';
      notifyListeners();
      return;
    }
    showWords = list;
    await store.setShowWords(list);
    _syncParserWords();
    await _pushMascotSettings();
    notifyListeners();
  }

  /// Words the user says to hide the mascot.
  List<String> get hideWords => splitWords(hideWord);

  Future<void> addHideWord(String word) async {
    final clean = word.trim().toLowerCase();
    if (clean.isEmpty || hideWords.contains(clean)) return;
    await setHideWords([...hideWords, clean].join(', '));
  }

  Future<void> removeHideWord(String word) async {
    final list = hideWords.where((w) => w != word).toList();
    if (list.isEmpty) {
      settingsNotice = 'Keep at least one hide word.';
      notifyListeners();
      return;
    }
    await setHideWords(list.join(', '));
  }

  /// Saves the word the user says to hide the mascot (comma separated).
  Future<void> setHideWords(String word) async {
    final clean = word.trim();
    if (clean.isEmpty) return;
    hideWord = clean;
    await store.setHideWord(clean);
    _syncParserWords();
    await _pushMascotSettings();
    notifyListeners();
  }

  /// Saves the name the user gave the companion.
  Future<void> setCompanionName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    companionName = clean;
    await store.setCompanionName(clean);
    await _pushMascotSettings();
    notifyListeners();
  }

  /// Saves the body colour the user picked for Buffy.
  Future<void> setBodyColor(int color) async {
    bodyColor = color;
    await store.setBodyColor(color);
    await _pushMascotSettings();
    notifyListeners();
  }

  /// Turns the "Hey Buffy" wake word on or off. Returns false without mic.
  Future<bool> setWakeWord(bool on) async {
    settingsNotice = null;
    if (on) {
      final mic = await bridge.requestMicPermission();
      if (!mic) {
        settingsNotice = 'Microphone permission is needed for "Hey Buffy".';
        notifyListeners();
        return false;
      }
    }
    wakeWordEnabled = on;
    await store.setWakeWord(on);
    await bridge.applyAssistantFlags(
      overlay: overlayEnabled,
      wake: wakeWordEnabled,
    );
    notifyListeners();
    return true;
  }

  /// Marks the app as unlocked after a successful fingerprint or PIN check.
  void markUnlocked() {
    unlocked = true;
    notifyListeners();
  }

  // ------------------------------------------------- in-app wake reactions

  /// The wake word was heard while the app is open.
  void onWakeAsk() {
    mascotVisible = true;
    askingInApp = true;
    notifyListeners();
  }

  /// The question is over, or the command was heard.
  void onWakeAskDone() {
    if (!askingInApp) return;
    askingInApp = false;
    notifyListeners();
  }

  /// A new message notification came in.
  void onIncomingMessage(String sender, String text, String app) {
    incoming = IncomingMessage(sender, text, app);
    notifyListeners();
  }

  void dismissIncoming() {
    incoming = null;
    notifyListeners();
  }

  /// Puts a reply phrase in the Chat box, ready to finish by voice or text.
  void replyToIncoming() {
    final msg = incoming;
    if (msg == null) return;
    final app = msg.app.toLowerCase().contains('insta')
        ? 'instagram'
        : 'whatsapp';
    setDraft('reply to ${msg.sender} on $app saying ');
  }

  Future<void> setWatchedContacts(List<String> names) async {
    final clean = <String>[];
    for (final n in names) {
      final t = n.trim().toLowerCase();
      if (t.isNotEmpty && !clean.contains(t)) clean.add(t);
    }
    watchedContacts = clean;
    await store.setWatchedContacts(clean);
    await bridge.setWatchedContacts(clean);
    notifyListeners();
  }

  Future<void> addWatchedContact(String name) async {
    final clean = name.trim().toLowerCase();
    if (clean.isEmpty || watchedContacts.contains(clean)) return;
    await setWatchedContacts([...watchedContacts, clean]);
  }

  Future<void> removeWatchedContact(String name) async {
    await setWatchedContacts(watchedContacts.where((n) => n != name).toList());
  }

  /// Asks for notification access. The phone shows its own settings screen.
  Future<void> allowNotifications() async {
    settingsNotice = null;
    await bridge.openNotificationAccess();
    notifyListeners();
  }

  /// The hide word was heard while the app is open.
  void onWakeHide() {
    mascotVisible = false;
    askingInApp = false;
    _setReaction('Okay, bye!');
  }

  /// Closes the in-app question without a command.
  Future<void> dismissAsk() async {
    if (!askingInApp) return;
    askingInApp = false;
    notifyListeners();
    await bridge.cancelAsk();
  }

  void _setReaction(String text) {
    reaction = text;
    _reactionTimer?.cancel();
    _reactionTimer = Timer(const Duration(milliseconds: 2400), () {
      reaction = null;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _reactionTimer?.cancel();
    super.dispose();
  }
}

/// "8:00 PM" style clock text, English, no extra package.
String formatClock(DateTime when) {
  final hour = when.hour % 12 == 0 ? 12 : when.hour % 12;
  final minute = when.minute.toString().padLeft(2, '0');
  final suffix = when.hour < 12 ? 'AM' : 'PM';
  final now = DateTime.now();
  final dayDiff = DateTime(when.year, when.month, when.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
  final day = dayDiff == 0
      ? ''
      : dayDiff == 1
          ? 'tomorrow '
          : dayDiff == -1
              ? 'yesterday '
              : '${when.day}/${when.month} ';
  return '$day$hour:$minute $suffix';
}
