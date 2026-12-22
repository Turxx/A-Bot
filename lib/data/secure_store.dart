import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small key/value store backed by the Android keystore.
///
/// Holds the database key and the two switches. No key or password is
/// written in the code.
class SecureStore {
  static const _dbKeyName = 'companion_db_key';
  static const _appLockName = 'companion_app_lock';
  static const _cloudAiName = 'companion_cloud_ai';
  static const _overlayName = 'companion_overlay';
  static const _wakeName = 'companion_wake_word';
  static const _showWordName = 'companion_show_word';
  static const _showWordsName = 'companion_show_words';
  static const _hideWordName = 'companion_hide_word';
  static const _bodyColorName = 'companion_body_color';
  static const _nameName = 'companion_name';
  static const _watchedContactsName = 'companion_watched_contacts';

  /// Default words that call the mascot. "buffy" also matches "hey buffy".
  static const defaultShowWords = ['hey buffy', 'buffy'];

  final FlutterSecureStorage _storage;
  SecureStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  /// Returns the database passphrase, creating it on first run.
  Future<String> databaseKey() async {
    final existing = await _storage.read(key: _dbKeyName);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = base64UrlEncode(bytes);
    await _storage.write(key: _dbKeyName, value: key);
    return key;
  }

  Future<bool> appLockEnabled() async =>
      await _storage.read(key: _appLockName) == '1';

  Future<void> setAppLock(bool on) =>
      _storage.write(key: _appLockName, value: on ? '1' : '0');

  Future<bool> cloudAiEnabled() async =>
      await _storage.read(key: _cloudAiName) == '1';

  Future<void> setCloudAi(bool on) =>
      _storage.write(key: _cloudAiName, value: on ? '1' : '0');

  Future<bool> overlayEnabled() async =>
      await _storage.read(key: _overlayName) == '1';

  Future<void> setOverlay(bool on) =>
      _storage.write(key: _overlayName, value: on ? '1' : '0');

  Future<bool> wakeWordEnabled() async =>
      await _storage.read(key: _wakeName) == '1';

  Future<void> setWakeWord(bool on) =>
      _storage.write(key: _wakeName, value: on ? '1' : '0');

  /// Words the user says to call Buffy. Default: "hey buffy", "buffy".
  Future<List<String>> showWords() async {
    final joined = (await _storage.read(key: _showWordsName))?.trim();
    if (joined != null && joined.isNotEmpty) {
      final list = splitWords(joined);
      if (list.isNotEmpty) return list;
    }
    // Old single-word key, kept so an update does not lose the choice.
    final single = (await _storage.read(key: _showWordName))?.trim();
    if (single != null && single.isNotEmpty) return [single];
    return List<String>.from(defaultShowWords);
  }

  Future<void> setShowWords(List<String> words) =>
      _storage.write(key: _showWordsName, value: words.join(','));

  /// Name the user gave the companion. Default: "Buffy".
  Future<String> companionName() async {
    final value = (await _storage.read(key: _nameName))?.trim();
    return (value == null || value.isEmpty) ? 'Buffy' : value;
  }

  Future<void> setCompanionName(String name) =>
      _storage.write(key: _nameName, value: name.trim());

  /// Word the user says to hide Buffy. Default: "boom".
  Future<String> hideWord() async {
    final value = (await _storage.read(key: _hideWordName))?.trim();
    return (value == null || value.isEmpty) ? 'boom' : value;
  }

  Future<void> setHideWord(String word) =>
      _storage.write(key: _hideWordName, value: word.trim());

  /// Body colour of the mascot, as 0xAARRGGBB. Default: purple.
  Future<int> bodyColor() async {
    final value = await _storage.read(key: _bodyColorName);
    final parsed = value == null ? null : int.tryParse(value, radix: 16);
    return parsed ?? 0xFF9B7BD4;
  }

  Future<void> setBodyColor(int color) =>
      _storage.write(key: _bodyColorName, value: color.toRadixString(16));

  /// Names of the people whose messages Buffy may read.
  Future<List<String>> watchedContacts() async {
    final value = await _storage.read(key: _watchedContactsName);
    return value == null ? <String>[] : splitWords(value);
  }

  Future<void> setWatchedContacts(List<String> names) =>
      _storage.write(key: _watchedContactsName, value: names.join(','));
}

/// Splits "hey buffy, buffy" into clean, lower-case words.
List<String> splitWords(String text) {
  return text
      .split(RegExp(r'[,\n]'))
      .map((w) => w.trim().toLowerCase())
      .where((w) => w.isNotEmpty)
      .toList();
}
