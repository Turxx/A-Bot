/// Intent types the assistant can understand without an AI model.
enum IntentKind {
  addTask,
  addReminder,
  listTasks,
  completeTask,
  deleteTask,
  searchMedia,
  playMedia,
  hideMascot,
  openApp,
  callContact,
  sendMessage,
  setAlarm,
  unknown,
}

/// Result of parsing one user utterance.
class ParsedIntent {
  final IntentKind kind;

  /// The full text the user said, after trimming.
  final String rawText;

  /// Task title, app name or contact name, when it applies.
  final String? target;

  /// Time for a reminder or an alarm, when the parser could find one.
  final DateTime? when;

  /// True for reminders and alarms where the user gave no usable time.
  final bool missingTime;

  /// App to search, play or message in, when the user named one.
  final String? app;

  /// Body of a message the user wants to send.
  final String? message;

  const ParsedIntent(
    this.kind,
    this.rawText, {
    this.target,
    this.when,
    this.missingTime = false,
    this.app,
    this.message,
  });

  @override
  String toString() =>
      'ParsedIntent($kind, target: $target, app: $app, when: $when, '
      'missingTime: $missingTime, message: $message)';
}
