import 'package:companion/core/intent.dart';
import 'package:companion/core/intent_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A fixed clock: Tuesday 22 Dec 2026, 10:00 local.
  final now = DateTime(2026, 12, 22, 10, 0);
  final parser = IntentParser(clock: () => now);

  test('reminder with a clock time', () {
    final r = parser.parse('Remind me to call mom at 8 pm');
    expect(r.kind, IntentKind.addReminder);
    expect(r.target, 'call mom');
    expect(r.when, DateTime(2026, 12, 22, 20, 0));
    expect(r.missingTime, false);
  });

  test('reminder with a duration', () {
    final r = parser.parse('remind me to take the tablets in 15 minutes');
    expect(r.kind, IntentKind.addReminder);
    expect(r.target, 'take the tablets');
    expect(r.when, now.add(const Duration(minutes: 15)));
  });

  test('reminder without a time asks for one', () {
    final r = parser.parse('remind me to pay the rent');
    expect(r.kind, IntentKind.addReminder);
    expect(r.target, 'pay the rent');
    expect(r.missingTime, true);
    expect(r.when, isNull);
  });

  test('add task to the list', () {
    expect(parser.parse('add buy milk to my list').kind, IntentKind.addTask);
    expect(parser.parse('add buy milk to my list').target, 'buy milk');
    expect(parser.parse('add a task call the plumber').target, 'call the plumber');
    expect(parser.parse('note down send the invoice').target, 'send the invoice');
  });

  test('list tasks', () {
    expect(parser.parse('what is on my list').kind, IntentKind.listTasks);
    expect(parser.parse("what's on my list?").kind, IntentKind.listTasks);
    expect(parser.parse('show my tasks').kind, IntentKind.listTasks);
  });

  test('complete task', () {
    final r = parser.parse('mark buy milk as done');
    expect(r.kind, IntentKind.completeTask);
    expect(r.target, 'buy milk');
    expect(parser.parse('i finished the report').target, 'the report');
  });

  test('delete task', () {
    final r = parser.parse('delete buy milk from my list');
    expect(r.kind, IntentKind.deleteTask);
    expect(r.target, 'buy milk');
  });

  test('open app', () {
    final r = parser.parse('Open WhatsApp');
    expect(r.kind, IntentKind.openApp);
    expect(r.target, 'whatsapp');
  });

  test('call contact', () {
    final r = parser.parse('call Anna');
    expect(r.kind, IntentKind.callContact);
    expect(r.target, 'anna');
  });

  test('send message', () {
    final r = parser.parse('send a message to anna saying I am late');
    expect(r.kind, IntentKind.sendMessage);
    expect(r.target, 'anna');
    expect(r.message, 'i am late');
    expect(r.app, 'sms');
  });

  test('message a contact in WhatsApp', () {
    final r = parser.parse('open whatsapp and message anna saying I am late');
    expect(r.kind, IntentKind.sendMessage);
    expect(r.target, 'anna');
    expect(r.message, 'i am late');
    expect(r.app, 'whatsapp');

    final t = parser.parse('text anna that I am on my way');
    expect(t.kind, IntentKind.sendMessage);
    expect(t.target, 'anna');
    expect(t.message, 'i am on my way');
  });

  test('set an alarm', () {
    final r = parser.parse('set an alarm for 10 am');
    expect(r.kind, IntentKind.setAlarm);
    // 10:00 is "now" in this test, so the alarm lands tomorrow.
    expect(r.when, DateTime(2026, 12, 23, 10, 0));

    final r2 = parser.parse('open the alarm app and set alarm for 6:30 pm');
    expect(r2.kind, IntentKind.setAlarm);
    expect(r2.when, DateTime(2026, 12, 22, 18, 30));

    final r3 = parser.parse('wake me up at 7 am');
    expect(r3.kind, IntentKind.setAlarm);
    expect(r3.when, DateTime(2026, 12, 23, 7, 0));

    expect(parser.parse('set an alarm').missingTime, true);
  });

  test('reminder with "on" before the time', () {
    final r = parser.parse('hey buffy, remind me to go to the ground on 8am');
    expect(r.kind, IntentKind.addReminder);
    expect(r.target, 'go to the ground');
    // 8:00 already passed at 10:00, so it rolls to tomorrow.
    expect(r.when, DateTime(2026, 12, 23, 8, 0));
  });

  test('unclear words go to unknown', () {
    expect(parser.parse('tell me a joke about cats').kind, IntentKind.unknown);
    expect(parser.parse('').kind, IntentKind.unknown);
  });

  test('"open my list" is not an app', () {
    expect(parser.parse('open my list').kind, isNot(IntentKind.openApp));
  });

  test('search on YouTube', () {
    final r = parser.parse('search for cats on YouTube');
    expect(r.kind, IntentKind.searchMedia);
    expect(r.target, 'cats');
    expect(r.app, 'youtube');
  });

  test('open YouTube and search', () {
    final r = parser.parse('open YouTube and search for lofi music');
    expect(r.kind, IntentKind.searchMedia);
    expect(r.target, 'lofi music');
    expect(r.app, 'youtube');
  });

  test('search on the web by default', () {
    final r = parser.parse('search for weather tomorrow');
    expect(r.kind, IntentKind.searchMedia);
    expect(r.target, 'weather tomorrow');
    expect(r.app, isNull);
    expect(parser.parse('google football scores').app, 'google');
  });

  test('play a video', () {
    final r = parser.parse('play despacito');
    expect(r.kind, IntentKind.playMedia);
    expect(r.target, 'despacito');
    expect(r.app, 'youtube');

    final r2 = parser.parse('open YouTube and play lofi beats');
    expect(r2.kind, IntentKind.playMedia);
    expect(r2.target, 'lofi beats');
    expect(r2.app, 'youtube');

    final r3 = parser.parse('watch funny dogs');
    expect(r3.kind, IntentKind.playMedia);
    expect(r3.target, 'funny dogs');
    expect(r3.app, 'youtube');
  });

  test('hide the mascot', () {
    expect(parser.parse('boom').kind, IntentKind.hideMascot);
    expect(parser.parse('Boom!').kind, IntentKind.hideMascot);
    expect(parser.parse('hide').kind, IntentKind.hideMascot);
    expect(parser.parse('hide yourself').kind, IntentKind.hideMascot);
    expect(parser.parse('go away').kind, IntentKind.hideMascot);
    expect(parser.parse('Hey Buffy, boom').kind, IntentKind.hideMascot);
    // "boom" inside a longer command is not a hide command.
    expect(parser.parse('search for boom sound').kind, IntentKind.searchMedia);
  });

  test('words the user picked for show and hide', () {
    final custom = IntentParser(
      clock: () => now,
      hidePhrases: ['night night'],
      showPhrases: ['wake up'],
    );
    expect(custom.parse('night night').kind, IntentKind.hideMascot);
    expect(custom.parse('Boom').kind, IntentKind.hideMascot);
    final task = custom.parse('wake up, add milk to my list');
    expect(task.kind, IntentKind.addTask);
    expect(task.target, 'milk');
  });

  test('"buffy" alone calls the mascot', () {
    final task = parser.parse('buffy, add milk to my list');
    expect(task.kind, IntentKind.addTask);
    expect(task.target, 'milk');
  });

  test('reply to a message by voice', () {
    final first = parser.parse('reply I am late to Anna on WhatsApp');
    expect(first.kind, IntentKind.sendMessage);
    expect(first.target, 'anna');
    expect(first.message, 'i am late');
    expect(first.app, 'whatsapp');

    final second = parser.parse('reply to Anna on Instagram saying on my way');
    expect(second.kind, IntentKind.sendMessage);
    expect(second.target, 'anna');
    expect(second.message, 'on my way');
    expect(second.app, 'instagram');
  });

  test('natural search phrases', () {
    final inApp = parser.parse('search YouTube for cats');
    expect(inApp.kind, IntentKind.searchMedia);
    expect(inApp.target, 'cats');
    expect(inApp.app, 'youtube');

    final polite = parser.parse('Hey Buffy, can you play despacito?');
    expect(polite.kind, IntentKind.playMedia);
    expect(polite.target, 'despacito');
    expect(polite.app, 'youtube');

    final buffy = parser.parse('buffy search for dogs on youtube');
    expect(buffy.kind, IntentKind.searchMedia);
    expect(buffy.target, 'dogs');
    expect(buffy.app, 'youtube');
  });
}
