import 'package:companion/core/permission_gate.dart';
import 'package:companion/core/intent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gate = PermissionGate();

  test('local actions run without a question', () {
    expect(gate.evaluate(const ParsedIntent(IntentKind.addTask, 'add x', target: 'x')).decision,
        GateDecision.run);
    expect(gate.evaluate(const ParsedIntent(IntentKind.addReminder, 'r', target: 'x')).decision,
        GateDecision.run);
    expect(gate.evaluate(const ParsedIntent(IntentKind.listTasks, 'l')).decision,
        GateDecision.run);
    expect(gate.evaluate(const ParsedIntent(IntentKind.openApp, 'o', target: 'whatsapp')).decision,
        GateDecision.run);
  });

  test('delete, call and message ask first', () {
    expect(gate.evaluate(const ParsedIntent(IntentKind.deleteTask, 'd', target: 'x')).decision,
        GateDecision.askFirst);
    expect(gate.evaluate(const ParsedIntent(IntentKind.callContact, 'c', target: 'anna')).decision,
        GateDecision.askFirst);
    expect(gate.evaluate(const ParsedIntent(IntentKind.sendMessage, 's', target: 'hi')).decision,
        GateDecision.askFirst);
  });

  test('private mode: unclear words are refused, not sent to AI', () {
    final verdict = gate.evaluate(const ParsedIntent(IntentKind.unknown, 'tell me a joke'));
    expect(verdict.decision, GateDecision.refuse);
    expect(verdict.reason, contains('private mode'));
  });

  test('cloud AI on: unclear words ask first', () {
    const cloud = PermissionGate(cloudAiEnabled: true);
    expect(cloud.evaluate(const ParsedIntent(IntentKind.unknown, 'x')).decision,
        GateDecision.askFirst);
  });

  test('protected apps are refused', () {
    expect(
        gate.evaluate(const ParsedIntent(IntentKind.openApp, 'o', target: 'my bank')).decision,
        GateDecision.refuse);
    expect(gate.isProtectedTarget('paytm'), true);
    expect(gate.isProtectedTarget('whatsapp'), false);
  });

  test('search and play run in public apps', () {
    final search = const ParsedIntent(IntentKind.searchMedia, 's',
        target: 'cats', app: 'youtube');
    final play = const ParsedIntent(IntentKind.playMedia, 'p',
        target: 'lofi', app: 'youtube');
    expect(gate.evaluate(search).decision, GateDecision.run);
    expect(gate.evaluate(play).decision, GateDecision.run);
    final bank = const ParsedIntent(IntentKind.searchMedia, 's',
        target: 'balance', app: 'bank');
    expect(gate.evaluate(bank).decision, GateDecision.refuse);
  });

  test('every verdict can be logged', () {
    const intent = ParsedIntent(IntentKind.addTask, 'add milk', target: 'milk');
    final entry = gate.logFor(intent, gate.evaluate(intent), DateTime(2026, 12, 22));
    expect(entry.action, 'addTask');
    expect(entry.decision, GateDecision.run);
    expect(entry.detail, 'milk');
  });
}
