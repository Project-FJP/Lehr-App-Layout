import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:lernapp/core/fsrs/fsrs_models.dart';
import 'package:path/path.dart' as p;

/// Thrown when an encrypted sync segment fails validation, path checks, or authentication.
///
/// Never exposes secret key material or decrypted payload contents.
class SegmentCodecException implements Exception {
  const SegmentCodecException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'SegmentCodecException: $message';
}

/// Immutable append-only sync segment payload owned by a single device.
class SyncSegment {
  SyncSegment({
    required this.deviceId,
    required this.sequenceNumber,
    required this.createdAtUtc,
    required List<ReviewEvent> events,
    required List<MnemonicCardState> mnemonicUpdates,
  })  : events = List<ReviewEvent>.unmodifiable(events),
        mnemonicUpdates = List<MnemonicCardState>.unmodifiable(mnemonicUpdates);

  final String deviceId;
  final int sequenceNumber;
  final int createdAtUtc;
  final List<ReviewEvent> events;
  final List<MnemonicCardState> mnemonicUpdates;

  /// Canonical relative path under the sync root directory.
  String get relativeFilePath => '_lernapp_sync/${deviceId}_$sequenceNumber.enc';

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'device_id': deviceId,
      'sequence_number': sequenceNumber,
      'created_at_utc': createdAtUtc,
      'events': events.map((ReviewEvent e) => e.toMap()).toList(),
      'mnemonic_updates':
          mnemonicUpdates.map((MnemonicCardState m) => m.toMap()).toList(),
    };
  }

  factory SyncSegment.fromMap(Map<String, Object?> map) {
    final Object? rawDeviceId = map['device_id'];
    final Object? rawSeq = map['sequence_number'];
    final Object? rawCreatedAt = map['created_at_utc'];
    final Object? rawEvents = map['events'];
    final Object? rawMnemonics = map['mnemonic_updates'];

    if (rawDeviceId is! String ||
        rawSeq is! int ||
        rawCreatedAt is! int ||
        rawEvents is! List<Object?> ||
        rawMnemonics is! List<Object?>) {
      throw const FormatException('SyncSegment JSON contains invalid field types.');
    }

    return SyncSegment(
      deviceId: rawDeviceId,
      sequenceNumber: rawSeq,
      createdAtUtc: rawCreatedAt,
      events: rawEvents
          .map(
            (Object? item) => ReviewEvent.fromMap(
              (item! as Map<Object?, Object?>).cast<String, Object?>(),
            ),
          )
          .toList(),
      mnemonicUpdates: rawMnemonics
          .map(
            (Object? item) => MnemonicCardState.fromMap(
              (item! as Map<Object?, Object?>).cast<String, Object?>(),
            ),
          )
          .toList(),
    );
  }
}

/// AES-256-GCM codec and append-only file store for `_lernapp_sync/<device_id>_<seq>.enc`.
class EncryptedSegmentCodec {
  const EncryptedSegmentCodec();

  static const String syncDirName = '_lernapp_sync';
  static const List<int> _magic = <int>[0x4C, 0x4E, 0x53, 0x31]; // 'LNS1'
  static const int _formatVersion = 0x01;
  static const int _keyLengthBytes = 32;
  static const int _nonceLengthBytes = 12;
  static const int _macLengthBytes = 16;
  static const int _headerLengthBytes =
      4 + 1 + _nonceLengthBytes + _macLengthBytes;
  static final List<int> _aad = utf8.encode('lernapp.sync.v1');
  static final RegExp _safeDeviceIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  /// Encrypts [segment] using AES-256-GCM with a 96-bit nonce and authenticated header.
  Future<Uint8List> encode(
    SyncSegment segment, {
    required List<int> secretKeyBytes,
    List<int>? nonce,
  }) async {
    _validateKey(secretKeyBytes);
    _validateSegmentIdentity(segment.deviceId, segment.sequenceNumber);

    final List<int> resolvedNonce = nonce ?? _randomNonce();
    if (resolvedNonce.length != _nonceLengthBytes) {
      throw const SegmentCodecException(
        'AES-256-GCM nonce must be exactly 12 bytes.',
      );
    }

    final List<int> plaintext = utf8.encode(jsonEncode(segment.toMap()));
    final AesGcm cipher = AesGcm.with256bits();
    final SecretBox box = await cipher.encrypt(
      plaintext,
      secretKey: SecretKey(secretKeyBytes),
      nonce: resolvedNonce,
      aad: _aad,
    );

    final BytesBuilder builder = BytesBuilder(copy: false)
      ..add(_magic)
      ..addByte(_formatVersion)
      ..add(box.nonce)
      ..add(box.mac.bytes)
      ..add(box.cipherText);
    return builder.takeBytes();
  }

  /// Decrypts and authenticates an encrypted sync segment byte frame.
  Future<SyncSegment> decode(
    Uint8List encryptedBytes, {
    required List<int> secretKeyBytes,
  }) async {
    _validateKey(secretKeyBytes);
    if (encryptedBytes.length < _headerLengthBytes) {
      throw const SegmentCodecException('Encrypted segment is truncated.');
    }
    for (int i = 0; i < _magic.length; i++) {
      if (encryptedBytes[i] != _magic[i]) {
        throw const SegmentCodecException('Invalid sync segment magic header.');
      }
    }
    if (encryptedBytes[4] != _formatVersion) {
      throw const SegmentCodecException('Unsupported sync segment version.');
    }

    const int nonceStart = 5;
    const int macStart = nonceStart + _nonceLengthBytes;
    const int cipherStart = macStart + _macLengthBytes;

    final Uint8List nonce = encryptedBytes.sublist(nonceStart, macStart);
    final Uint8List macBytes = encryptedBytes.sublist(macStart, cipherStart);
    final Uint8List cipherText = encryptedBytes.sublist(cipherStart);

    final List<int> clearBytes;
    try {
      final AesGcm cipher = AesGcm.with256bits();
      clearBytes = await cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: SecretKey(secretKeyBytes),
        aad: _aad,
      );
    } on SecretBoxAuthenticationError catch (e) {
      throw SegmentCodecException(
        'Sync segment authentication failed (wrong key or corrupted bytes).',
        cause: e,
      );
    }

    try {
      final Object? decoded = jsonDecode(utf8.decode(clearBytes));
      if (decoded is! Map<Object?, Object?>) {
        throw const FormatException('Segment payload must be a JSON object.');
      }
      final SyncSegment segment =
          SyncSegment.fromMap(decoded.cast<String, Object?>());
      _validateSegmentIdentity(segment.deviceId, segment.sequenceNumber);
      return segment;
    } on FormatException catch (e) {
      throw SegmentCodecException('Malformed decrypted sync segment.', cause: e);
    } on TypeError catch (e) {
      throw SegmentCodecException('Invalid sync segment schema.', cause: e);
    }
  }

  /// Writes an encrypted segment atomically under `_lernapp_sync/` in append-only mode.
  Future<File> writeSegmentFile({
    required String rootDirPath,
    required SyncSegment segment,
    required List<int> secretKeyBytes,
    List<int>? nonce,
  }) async {
    _validateSegmentIdentity(segment.deviceId, segment.sequenceNumber);

    final String syncDirPath = p.normalize(p.join(rootDirPath, syncDirName));
    final String targetPath = p.normalize(
      p.join(syncDirPath, '${segment.deviceId}_${segment.sequenceNumber}.enc'),
    );
    if (!p.isWithin(syncDirPath, targetPath)) {
      throw const SegmentCodecException(
        'Rejected segment path outside _lernapp_sync directory.',
      );
    }

    final File targetFile = File(targetPath);
    if (targetFile.existsSync()) {
      throw SegmentCodecException(
        'Append-only violation: segment already exists at ${segment.relativeFilePath}.',
      );
    }

    final Uint8List encrypted = await encode(
      segment,
      secretKeyBytes: secretKeyBytes,
      nonce: nonce,
    );

    Directory(syncDirPath).createSync(recursive: true);
    final File tempFile = File('$targetPath.tmp');
    await tempFile.writeAsBytes(encrypted, flush: true);
    return tempFile.rename(targetPath);
  }

  /// Reads and decrypts a segment file from disk.
  Future<SyncSegment> readSegmentFile({
    required String filePath,
    required List<int> secretKeyBytes,
  }) async {
    final File file = File(filePath);
    if (!file.existsSync()) {
      throw SegmentCodecException('Segment file not found: $filePath');
    }
    final Uint8List bytes = await file.readAsBytes();
    return decode(bytes, secretKeyBytes: secretKeyBytes);
  }

  static void _validateKey(List<int> secretKeyBytes) {
    if (secretKeyBytes.length != _keyLengthBytes) {
      throw const SegmentCodecException(
        'Sync segment secret key must be exactly 32 bytes (AES-256).',
      );
    }
  }

  static void _validateSegmentIdentity(String deviceId, int sequenceNumber) {
    if (!_safeDeviceIdPattern.hasMatch(deviceId)) {
      throw const SegmentCodecException(
        'Invalid deviceId (allowed characters: ASCII letters, digits, _ and -).',
      );
    }
    if (sequenceNumber < 0) {
      throw const SegmentCodecException(
        'Segment sequenceNumber must be non-negative.',
      );
    }
  }

  static List<int> _randomNonce() {
    final Random random = Random.secure();
    return List<int>.generate(_nonceLengthBytes, (_) => random.nextInt(256));
  }
}
