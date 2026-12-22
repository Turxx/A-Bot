import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'app/bot_controller.dart';
import 'app/companion_app.dart';
import 'data/database.dart';
import 'data/secure_store.dart';
import 'services/platform_bridge.dart';
import 'services/reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final store = SecureStore();
  final key = await store.databaseKey();
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/companion.sqlite');
  final safeKey = key.replaceAll("'", "''");
  final db = CompanionDb(NativeDatabase.createInBackground(
    file,
    setup: (raw) {
      raw.execute("PRAGMA key = '$safeKey';");
    },
  ));

  final reminders = ReminderService();
  await reminders.init();

  final bridge = PlatformBridge();
  final controller = BotController(
    db: db,
    store: store,
    reminderService: reminders,
    bridge: bridge,
  );
  // Receive commands and reactions from the wake word and the mascot.
  bridge.attachCommandHandler((text) => controller.submitFromVoice(text));
  bridge.onAsk = controller.onWakeAsk;
  bridge.onAskDone = controller.onWakeAskDone;
  bridge.onHide = controller.onWakeHide;
  bridge.onMessage = controller.onIncomingMessage;
  await controller.load();

  runApp(CompanionApp(controller: controller));
}
