import 'intent.dart';

/// What the gate allows for one action.
enum GateDecision {
  /// Runs now and is written to the activity log.
  run,

  /// Needs a clear yes from the user first.
  askFirst,

  /// Does not run. The app says why.
  refuse,
}

/// The gate's answer for one intent.
class GateVerdict {
  final GateDecision decision;
  final String reason;

  const GateVerdict(this.decision, this.reason);
}

/// Text patterns for protected apps: banking, payments, codes and passwords.
/// Their content is never read and never sent to a model.
final protectedAppPattern = RegExp(
  r'\b(bank|banking|paytm|phonepe|gpay|google pay|paypal|upi|authenticator|'
  r'password|passwords|otp|wallet)\b',
  caseSensitive: false,
);

/// One line in the activity log.
class ActionLogEntry {
  final DateTime time;
  final String action;
  final GateDecision decision;
  final String detail;

  const ActionLogEntry({
    required this.time,
    required this.action,
    required this.decision,
    required this.detail,
  });
}

/// The single permission gate. Every action passes here before it runs.
///
/// Cloud AI is off by default (private mode). In that state, an utterance
/// that the local rules cannot read is refused, not sent anywhere.
class PermissionGate {
  /// True only when the user switched cloud AI on.
  final bool cloudAiEnabled;

  const PermissionGate({this.cloudAiEnabled = false});

  bool isProtectedTarget(String? target) =>
      target != null && protectedAppPattern.hasMatch(target);

  GateVerdict evaluate(ParsedIntent intent) {
    switch (intent.kind) {
      case IntentKind.listTasks:
      case IntentKind.addTask:
      case IntentKind.addReminder:
      case IntentKind.completeTask:
        return const GateVerdict(
            GateDecision.run, 'On-device change; logged with undo.');

      case IntentKind.hideMascot:
        return const GateVerdict(
            GateDecision.run, 'Hides the on-screen mascot; logged.');

      case IntentKind.setAlarm:
        return const GateVerdict(
            GateDecision.run, 'Sets an alarm with the clock app; logged.');

      case IntentKind.deleteTask:
        return const GateVerdict(
            GateDecision.askFirst, 'Deleting needs your yes.');

      case IntentKind.searchMedia:
      case IntentKind.playMedia:
        if (isProtectedTarget(intent.app)) {
          return const GateVerdict(GateDecision.refuse,
              'Protected app: never automated and never sent to a model.');
        }
        return const GateVerdict(GateDecision.run,
            'Uses the app deep link; logged.');

      case IntentKind.openApp:
        if (isProtectedTarget(intent.target)) {
          return const GateVerdict(GateDecision.refuse,
              'Protected app: never automated and never sent to a model.');
        }
        return const GateVerdict(
            GateDecision.run, 'Opens the app with the system launcher.');

      case IntentKind.callContact:
        return const GateVerdict(
            GateDecision.askFirst, 'Confirm the contact before dialling.');

      case IntentKind.sendMessage:
        return const GateVerdict(
            GateDecision.askFirst, 'No message leaves without your yes.');

      case IntentKind.unknown:
        if (!cloudAiEnabled) {
          return const GateVerdict(
              GateDecision.refuse,
              'Cloud AI is off (private mode). Local commands only.');
        }
        return const GateVerdict(GateDecision.askFirst,
            'This needs cloud AI. It asks before your words leave the device.');
    }
  }

  ActionLogEntry logFor(ParsedIntent intent, GateVerdict verdict, DateTime now,
      {String? detail}) {
    return ActionLogEntry(
      time: now,
      action: intent.kind.name,
      decision: verdict.decision,
      detail: detail ?? (intent.target ?? verdict.reason),
    );
  }
}
