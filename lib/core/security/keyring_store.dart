import 'dart:math';

import 'package:flutter/services.dart';

/// Well-known keys persisted inside [KeyringStore].
abstract final class KeyringKeys {
  static const String databaseKey = 'lernapp.db.dek';
  static const String syncSegmentKey = 'lernapp.sync.key';
  static const String geminiOAuthToken = 'lernapp.research.oauth_token';
}

/// Abstract OS keyring boundary ensuring secrets never land in plaintext files or logs.
abstract interface class KeyringStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

/// Production keyring adapter backed by a platform `MethodChannel` without extra packages.
class MethodChannelKeyringStore implements KeyringStore {
  const MethodChannelKeyringStore({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const String channelName = 'lernapp/keyring';

  final MethodChannel _channel;

  @override
  Future<String?> read(String key) {
    return _channel.invokeMethod<String>('read', <String, Object?>{'key': key});
  }

  @override
  Future<void> write(String key, String value) async {
    await _channel.invokeMethod<void>(
      'write',
      <String, Object?>{'key': key, 'value': value},
    );
  }

  @override
  Future<void> delete(String key) async {
    await _channel.invokeMethod<void>('delete', <String, Object?>{'key': key});
  }

  @override
  Future<void> deleteAll() async {
    await _channel.invokeMethod<void>('deleteAll');
  }

  @override
  String toString() => 'MethodChannelKeyringStore(channel: $channelName)';
}

/// In-memory keyring implementation for headless unit and integration tests.
class InMemoryKeyringStore implements KeyringStore {
  final Map<String, String> _entries = <String, String>{};

  bool get isEmpty => _entries.isEmpty;
  int get entryCount => _entries.length;

  @override
  Future<String?> read(String key) async => _entries[key];

  @override
  Future<void> write(String key, String value) async {
    _entries[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _entries.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _entries.clear();
  }

  @override
  String toString() => 'InMemoryKeyringStore(entries: ${_entries.length})';
}

/// Generates a cryptographically secure lowercase hex key using [Random.secure].
String generateRandomHexKey({int byteLength = 32}) {
  if (byteLength <= 0) {
    throw ArgumentError.value(byteLength, 'byteLength', 'Must be positive.');
  }
  final Random random = Random.secure();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < byteLength; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
