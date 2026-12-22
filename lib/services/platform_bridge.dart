import 'package:flutter/services.dart';

/// Result of asking Android to open an app.
class AppOpenResult {
  final bool found;
  final String? label;

  const AppOpenResult({required this.found, this.label});
}

/// Result of asking Android to run a search or open a media link.
class SearchOutcome {
  final bool ok;

  /// App or browser name that took the action, when known.
  final String? label;

  /// True when the app was opened, but it takes no search text from us.
  final bool appOnly;

  const SearchOutcome({required this.ok, this.label, this.appOnly = false});
}

/// Result of asking Android to set an alarm.
class AlarmResult {
  final bool ok;

  /// True when the clock app opened with the time filled in, and the user
  /// still has to press Save.
  final bool needsConfirm;

  const AlarmResult({required this.ok, this.needsConfirm = false});

  static const failed = AlarmResult(ok: false);
}

/// Calls the small Kotlin side for system actions.
class PlatformBridge {
  static const _channel = MethodChannel('companion/platform');

  void Function(String text)? _onCommand;

  /// Called when the wake word was heard and Buffy asks a question.
  void Function()? onAsk;

  /// Called when the question is over.
  void Function()? onAskDone;

  /// Called when the hide word was heard.
  void Function()? onHide;

  /// Called with a new message from a watched app.
  void Function(String sender, String text, String app)? onMessage;

  /// Listens for voice commands captured by the "Hey Buffy" wake word.
  void attachCommandHandler(void Function(String) onCommand) {
    _onCommand = onCommand;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onCommand') {
        final map = call.arguments;
        if (map is Map && map['text'] is String) {
          final text = (map['text'] as String).trim();
          if (text.isNotEmpty) _onCommand?.call(text);
        }
      } else if (call.method == 'onAsk') {
        onAsk?.call();
      } else if (call.method == 'onAskDone') {
        onAskDone?.call();
      } else if (call.method == 'onHide') {
        onHide?.call();
      } else if (call.method == 'onMessage') {
        final map = call.arguments;
        if (map is Map && map['sender'] is String && map['text'] is String) {
          onMessage?.call(
            map['sender'] as String,
            map['text'] as String,
            (map['app'] as String?) ?? 'WhatsApp',
          );
        }
      }
      return null;
    });
    // Tell Android the Dart side is ready for commands.
    _channel.invokeMethod<void>('ready').catchError((_) {});
  }

  /// Returns a command saved while the app was closed.
  Future<String?> consumePendingCommand() async {
    try {
      final text = await _channel.invokeMethod<String>('consumeCommand');
      final clean = text?.trim();
      return (clean == null || clean.isEmpty) ? null : clean;
    } catch (_) {
      return null;
    }
  }

  /// Looks for an installed app by name and opens it with the launcher.
  Future<AppOpenResult> openApp(String name) async {
    try {
      final map = await _channel
          .invokeMapMethod<String, dynamic>('openApp', {'name': name});
      if (map == null) return const AppOpenResult(found: false);
      return AppOpenResult(
        found: map['found'] == true,
        label: map['label'] as String?,
      );
    } on MissingPluginException {
      return const AppOpenResult(found: false);
    } on PlatformException {
      return const AppOpenResult(found: false);
    }
  }

  /// Searches inside a known app, or in the browser when [app] is null.
  Future<SearchOutcome> searchInApp(String query, String? app) async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'searchInApp',
        {'query': query, 'app': app ?? ''},
      );
      if (map == null) return const SearchOutcome(ok: false);
      return SearchOutcome(
        ok: map['ok'] == true,
        label: map['label'] as String?,
        appOnly: map['appOnly'] == true,
      );
    } on MissingPluginException {
      return const SearchOutcome(ok: false);
    } on PlatformException {
      return const SearchOutcome(ok: false);
    }
  }

  /// Opens one YouTube video in the YouTube app (or the browser).
  Future<bool> playYouTube(String videoId) async {
    try {
      final ok = await _channel
          .invokeMethod<bool>('playYouTube', {'videoId': videoId});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the dialer with a number or name typed in. Never dials directly.
  Future<bool> openDialer(String number) async {
    try {
      final ok = await _channel.invokeMethod<bool>('dial', {'number': number});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  // ------------------------------------------------- screen helper + wake word

  Future<bool> hasOverlayPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod<void>('openOverlaySettings');
    } catch (_) {}
  }

  Future<bool> requestMicPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestMicPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts, updates or stops the walking mascot and wake-word service.
  Future<void> applyAssistantFlags({
    required bool overlay,
    required bool wake,
  }) async {
    try {
      await _channel.invokeMethod<void>('applyFlags', {
        'overlay': overlay,
        'wake': wake,
      });
    } catch (_) {}
  }

  /// Shows a short reply bubble next to the walking mascot.
  Future<void> showBubble(String text) async {
    try {
      await _channel.invokeMethod<void>('showBubble', {'text': text});
    } catch (_) {}
  }

  /// Saves the words, the name and the body colour the user picked.
  Future<void> setMascotSettings({
    required List<String> showWords,
    required String hideWord,
    required int color,
    required String name,
  }) async {
    try {
      await _channel.invokeMethod<void>('setMascotSettings', {
        'showWords': showWords.join(','),
        'hideWord': hideWord,
        'color': color,
        'name': name,
      });
    } catch (_) {}
  }

  /// True when Buffy may read contacts. False means call and message would
  /// ask for the permission first.
  Future<bool> hasContactsPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasContactsPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Asks for contacts and phone permission once and waits for the answer.
  Future<bool> requestContactsPermissions() async {
    try {
      return await _channel
              .invokeMethod<bool>('requestContactsPermissions') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Calls a contact by name. Returns the name that was dialled, or null.
  Future<String?> callContact(String name, {String? app}) async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'callContact',
        {'name': name, 'app': app ?? ''},
      );
      if (map == null || map['ok'] != true) return null;
      return map['label'] as String? ?? name;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Opens a chat with a contact and puts the text in the box.
  Future<String?> sendMessage(String name, String body, {String? app}) async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'sendMessage',
        {'name': name, 'body': body, 'app': app ?? ''},
      );
      if (map == null || map['ok'] != true) return null;
      return map['label'] as String? ?? name;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Sets a system alarm in the clock app.
  Future<AlarmResult> setAlarm(int hour, int minute, {String? label}) async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('setAlarm', {
        'hour': hour,
        'minute': minute,
        'label': label ?? '',
      });
      if (map == null) return AlarmResult.failed;
      return AlarmResult(
        ok: map['ok'] == true,
        needsConfirm: map['needsConfirm'] == true,
      );
    } on MissingPluginException {
      return AlarmResult.failed;
    } on PlatformException {
      return AlarmResult.failed;
    }
  }

  /// Pauses the wake word while the app records your voice, and starts it
  /// again when the app stops. This keeps one microphone user at a time.
  Future<void> setAppListening(bool on) async {
    try {
      await _channel.invokeMethod<void>('setAppListening', {'on': on});
    } catch (_) {}
  }

  /// True when Buffy may read message notifications.
  Future<bool> hasNotificationAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasNotificationAccess') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the phone settings for notification access.
  Future<void> openNotificationAccess() async {
    try {
      await _channel.invokeMethod<void>('openNotificationAccess');
    } catch (_) {}
  }

  /// Saves the contact names Buffy may watch.
  Future<void> setWatchedContacts(List<String> names) async {
    try {
      await _channel.invokeMethod<void>('setWatchedContacts', {
        'contacts': names.join(','),
      });
    } catch (_) {}
  }

  /// A message that arrived while the app was closed, or null.
  Future<Map<String, String>?> consumeMessage() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'consumeMessage',
      );
      if (map == null) return null;
      final sender = map['sender'] as String? ?? '';
      final text = map['text'] as String? ?? '';
      if (sender.isEmpty || text.isEmpty) return null;
      return {
        'sender': sender,
        'text': text,
        'app': map['app'] as String? ?? 'WhatsApp',
      };
    } catch (_) {
      return null;
    }
  }

  /// Replies from the message notification. Returns false when the app has
  /// no reply action to use.
  Future<bool> sendAppReply(String name, String body, String app) async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'sendAppReply',
        {'name': name, 'body': body, 'app': app},
      );
      return map?['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Stops the wake question that is in progress.
  Future<void> cancelAsk() async {
    try {
      await _channel.invokeMethod<void>('cancelAsk');
    } catch (_) {}
  }

  /// Hides the mascot from the screen, or brings her back.
  Future<void> setMascotHidden(bool hidden) async {
    try {
      await _channel.invokeMethod<void>('setMascotHidden', {'hidden': hidden});
    } catch (_) {}
  }
}
