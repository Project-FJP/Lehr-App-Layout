import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:lernapp/core/security/wipe_service.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const int baseUtc = 1700000000;

  AppZones createTempZones(Directory root) {
    final String zone1 = p.join(root.path, 'zone1_bin');
    final String zone2 = p.join(root.path, 'zone2_cache');
    final String zone3 = p.join(root.path, 'zone3_userdata');
    final String vault = p.join(root.path, 'external_obsidian_vault');
    Directory(zone1).createSync(recursive: true);
    Directory(zone2).createSync(recursive: true);
    Directory(zone3).createSync(recursive: true);
    Directory(vault).createSync(recursive: true);
    return AppZones(
      zone1AppDir: zone1,
      zone2CacheDir: zone2,
      zone3UserDataDir: zone3,
      databasePath: p.join(zone3, 'lernapp.db'),
      backupsDir: p.join(zone3, 'backups'),
      obsidianVaultPath: vault,
      isPortable: false,
      requiresPassphraseUnlock: false,
    );
  }

  void seedDatabase(AppDatabase db) {
    db.execute(
      '''
      INSERT INTO domains (domain_id, title, description, language_code, version, created_at_utc, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['dom_es', 'Spanisch', 'Beruf', 'es', '1.0.0', baseUtc, baseUtc],
    );
    db.execute(
      '''
      INSERT INTO modules (module_id, domain_id, title, description, sort_order, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['mod_1', 'dom_es', 'Restaurant', 'Grundlagen', 1, baseUtc],
    );
    db.execute(
      '''
      INSERT INTO concept_nodes (concept_id, module_id, title, summary_md, sort_order, status, updated_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>['con_1', 'mod_1', 'Tiere', 'Verwechslungspaare', 1, 'active', baseUtc],
    );
    db.execute(
      '''
      INSERT INTO micro_chunks (
        chunk_id, concept_id, module_id, title, explanation_md, context_md,
        example_connections_json, sensory_cues_json, content_version, content_hash,
        status, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'chk_pato',
        'con_1',
        'mod_1',
        'el pato',
        'Die Ente',
        'Beim Arbeitsessen bestellen.',
        '[]',
        '[]',
        '1.0.0',
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'active',
        baseUtc,
      ],
    );
    db.execute(
      '''
      INSERT INTO fsrs_parameter_sets (param_set_id, name, weights_json, is_default, created_at_utc)
      VALUES (?, ?, ?, ?, ?);
      ''',
      <Object?>['fsrs6_default_v1', 'Default', '[]', 1, baseUtc],
    );
    db.execute(
      '''
      INSERT INTO user_progress_state (
        chunk_id, param_set_id, lifecycle_state, learning_step_index,
        fsrs_stability, fsrs_difficulty, reps, lapses_total, lapses_since_leech,
        last_review_utc, next_review_utc, needs_recheck, last_event_id, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'chk_pato',
        'fsrs6_default_v1',
        'IN_SRS',
        1,
        14.25,
        4.1,
        6,
        0,
        0,
        baseUtc,
        baseUtc + 86400 * 14,
        0,
        'evt_99',
        baseUtc,
      ],
    );
    db.execute(
      '''
      INSERT INTO mnemonic_card_state (
        chunk_id, selected_connection_word, custom_connection_md,
        elaborated_story_md, sensory_tags_json, device_id, updated_at_utc
      ) VALUES (?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'chk_pato',
        'Pate',
        'Mein Pate isst Ente.',
        'Lange Geschichte.',
        '["visual","taste"]',
        'dev_1',
        baseUtc,
      ],
    );
    db.execute(
      '''
      INSERT INTO review_events (
        event_id, chunk_id, task_id, session_group_id, device_id, phase,
        outcome, fsrs_rating, confidence_level, elaboration_time_ms,
        param_set_id, raw_timestamp_utc, timestamp_utc, metadata_json
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      <Object?>[
        'evt_99',
        'chk_pato',
        't_1',
        null,
        'dev_1',
        'srs_recall',
        'passed',
        3,
        3,
        5100,
        'fsrs6_default_v1',
        baseUtc,
        baseUtc,
        '{}',
      ],
    );
  }

  Future<String> sha256Hex(List<int> bytes) async {
    final Hash hash = await Sha256().hash(bytes);
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  group('IT-03 Keyring, Argon2id Backup & In-App Wipe', () {
    test('roundtrip export -> complete wipe (Obsidian untouched) -> restore', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_it03_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones zones = createTempZones(root);
      final InMemoryKeyringStore keyring = InMemoryKeyringStore();
      final String dek = generateRandomHexKey();
      await keyring.write(KeyringKeys.databaseKey, dek);
      await keyring.write(KeyringKeys.geminiOAuthToken, 'dummy-oauth-token-123');

      final AppDatabase db = AppDatabase.open(
        path: zones.databasePath,
        encryptionKey: dek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(db);

      final File cacheFile = File(p.join(zones.zone2CacheDir, 'audio_cache.bin'))
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);
      Directory(zones.backupsDir).createSync(recursive: true);
      final File oldSnap = File(p.join(zones.backupsDir, 'old.db.bak'))
        ..writeAsBytesSync(<int>[9, 9, 9]);
      final File walSidecar = File('${zones.databasePath}-wal')
        ..writeAsBytesSync(<int>[0]);
      final File shmSidecar = File('${zones.databasePath}-shm')
        ..writeAsBytesSync(<int>[0]);
      final File journalSidecar = File('${zones.databasePath}-journal')
        ..writeAsBytesSync(<int>[0]);

      final File obsidianNote =
          File(p.join(zones.obsidianVaultPath!, 'es_a1_042_el_pato.md'))
            ..writeAsStringSync('# Mein externer Vault\nBitte niemals löschen!');

      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );
      final String backupPath = p.join(root.path, 'export.lernbackup');
      final File backupFile = await backupService.exportBackup(
        zones: zones,
        keyringStore: keyring,
        passphrase: 'strong-passphrase-2026!',
        outputPath: backupPath,
        activeDatabase: db,
        createdAtUtc: baseUtc,
      );
      expect(backupFile.existsSync(), isTrue);

      final WipeReport report = await const WipeService().wipeAllAppData(
        zones: zones,
        keyringStore: keyring,
        activeDatabase: db,
      );

      expect(db.isClosed, isTrue);
      expect(report.databaseClosed, isTrue);
      expect(report.keyringCleared, isTrue);
      expect(report.externalObsidianVaultUntouched, isTrue);
      expect(File(zones.databasePath).existsSync(), isFalse);
      expect(walSidecar.existsSync(), isFalse);
      expect(shmSidecar.existsSync(), isFalse);
      expect(journalSidecar.existsSync(), isFalse);
      expect(oldSnap.existsSync(), isFalse);
      expect(Directory(zones.backupsDir).existsSync(), isFalse);
      expect(cacheFile.existsSync(), isFalse);
      expect(Directory(zones.zone2CacheDir).existsSync(), isFalse);
      expect(keyring.isEmpty, isTrue);
      expect(await keyring.read(KeyringKeys.databaseKey), isNull);
      expect(await keyring.read(KeyringKeys.geminiOAuthToken), isNull);

      expect(obsidianNote.existsSync(), isTrue);
      expect(
        obsidianNote.readAsStringSync(),
        '# Mein externer Vault\nBitte niemals löschen!',
      );

      await backupService.restoreBackup(
        backupPath: backupPath,
        passphrase: 'strong-passphrase-2026!',
        zones: zones,
        keyringStore: keyring,
      );

      final String? restoredDek = await keyring.read(KeyringKeys.databaseKey);
      expect(restoredDek, dek);
      expect(File(zones.databasePath).existsSync(), isTrue);

      final AppDatabase restoredDb = AppDatabase.open(
        path: zones.databasePath,
        encryptionKey: restoredDek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      addTearDown(restoredDb.close);

      final chunk = restoredDb.select(
        'SELECT title FROM micro_chunks WHERE chunk_id = ?;',
        <Object?>['chk_pato'],
      ).single;
      expect(chunk['title'], 'el pato');

      final progress = restoredDb.select(
        'SELECT fsrs_stability, reps, next_review_utc FROM user_progress_state WHERE chunk_id = ?;',
        <Object?>['chk_pato'],
      ).single;
      expect(progress['fsrs_stability'], 14.25);
      expect(progress['reps'], 6);
      expect(progress['next_review_utc'], baseUtc + 86400 * 14);

      final mnemonic = restoredDb.select(
        'SELECT selected_connection_word FROM mnemonic_card_state WHERE chunk_id = ?;',
        <Object?>['chk_pato'],
      ).single;
      expect(mnemonic['selected_connection_word'], 'Pate');

      expect(
        restoredDb.select('SELECT count(*) AS c FROM review_events;').single['c'],
        1,
      );
    });

    test('fails deterministically on wrong passphrase, tampered payload, manifest or AAD', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_it03_neg_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones zones = createTempZones(root);
      final InMemoryKeyringStore keyring = InMemoryKeyringStore();
      final String dek = generateRandomHexKey();
      await keyring.write(KeyringKeys.databaseKey, dek);

      final AppDatabase db = AppDatabase.open(
        path: zones.databasePath,
        encryptionKey: dek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(db);
      db.close();

      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );
      final String backupPath = p.join(root.path, 'valid.lernbackup');

      await expectLater(
        () => backupService.exportBackup(
          zones: zones,
          keyringStore: keyring,
          passphrase: '',
          outputPath: backupPath,
        ),
        throwsA(isA<BackupVerificationException>()),
      );

      await backupService.exportBackup(
        zones: zones,
        keyringStore: keyring,
        passphrase: 'correct-horse-battery-staple',
        outputPath: backupPath,
        createdAtUtc: baseUtc,
      );

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: '',
          zones: zones,
          keyringStore: keyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: backupPath,
          passphrase: 'wrong-passphrase',
          zones: zones,
          keyringStore: keyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );

      final Map<String, Object?> original =
          (jsonDecode(File(backupPath).readAsStringSync()) as Map<Object?, Object?>)
              .cast<String, Object?>();

      // Tamper ciphertext byte
      final Map<String, Object?> tamperedPayload =
          Map<String, Object?>.from(original);
      final List<int> ct = base64Decode(original['ciphertext_b64']! as String).toList();
      ct[0] = ct[0] ^ 0xFF;
      tamperedPayload['ciphertext_b64'] = base64Encode(ct);
      final String tamperedPayloadPath = p.join(root.path, 'tampered_payload.lernbackup');
      File(tamperedPayloadPath).writeAsStringSync(jsonEncode(tamperedPayload));
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: tamperedPayloadPath,
          passphrase: 'correct-horse-battery-staple',
          zones: zones,
          keyringStore: keyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );

      // Tamper manifest field without updating manifest_sha256
      final Map<String, Object?> tamperedManifest =
          Map<String, Object?>.from(original);
      final Map<String, Object?> manifestCopy = Map<String, Object?>.from(
        (original['manifest']! as Map<Object?, Object?>).cast<String, Object?>(),
      );
      manifestCopy['created_at_utc'] = baseUtc + 1;
      tamperedManifest['manifest'] = manifestCopy;
      final String tamperedManifestPath = p.join(root.path, 'tampered_manifest.lernbackup');
      File(tamperedManifestPath).writeAsStringSync(jsonEncode(tamperedManifest));
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: tamperedManifestPath,
          passphrase: 'correct-horse-battery-staple',
          zones: zones,
          keyringStore: keyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );

      // Tamper manifest field WITH recomputed manifest_sha256 -> AES-GCM AAD must reject
      final Map<String, Object?> aadManifest = Map<String, Object?>.from(manifestCopy)
        ..remove('manifest_sha256');
      final List<String> sortedKeys = aadManifest.keys.toList()..sort();
      final Map<String, Object?> canonical = <String, Object?>{
        for (final String k in sortedKeys) k: aadManifest[k],
      };
      aadManifest['manifest_sha256'] = await sha256Hex(utf8.encode(jsonEncode(canonical)));
      final Map<String, Object?> tamperedAad = Map<String, Object?>.from(original)
        ..['manifest'] = aadManifest;
      final String tamperedAadPath = p.join(root.path, 'tampered_aad.lernbackup');
      File(tamperedAadPath).writeAsStringSync(jsonEncode(tamperedAad));
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: tamperedAadPath,
          passphrase: 'correct-horse-battery-staple',
          zones: zones,
          keyringStore: keyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
    });

    test('rotates pre-update snapshots keeping only the latest 5', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_snap_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones zones = createTempZones(root);
      final File dbFile = File(zones.databasePath)..writeAsBytesSync(<int>[1, 2, 3]);
      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );

      for (int i = 1; i <= 7; i++) {
        dbFile.writeAsBytesSync(<int>[i]);
        await backupService.createPreUpdateSnapshot(
          zones: zones,
          timestampUtc: baseUtc + i * 10,
        );
      }

      final List<File> snapshots = backupService.listPreUpdateSnapshots(zones);
      expect(snapshots.length, 5);
      final List<int> keptContents =
          snapshots.map((f) => f.readAsBytesSync().single).toList();
      expect(keptContents, <int>[3, 4, 5, 6, 7]);
    });

    test('enforces Keyring confidentiality, MethodChannel delegation and OWASP Argon2id defaults', () async {
      expect(Argon2idConfig.owaspDefault.memoryKiB, 19456);
      expect(Argon2idConfig.owaspDefault.iterations, 2);
      expect(Argon2idConfig.owaspDefault.parallelism, 1);
      expect(Argon2idConfig.owaspDefault.hashLength, 32);

      final InMemoryKeyringStore memoryStore = InMemoryKeyringStore();
      await memoryStore.write(KeyringKeys.geminiOAuthToken, 'super-secret-token');
      expect(memoryStore.toString().contains('super-secret-token'), isFalse);

      final List<MethodCall> calls = <MethodCall>[];
      const MethodChannel channel = MethodChannel('lernapp/keyring');
      final TestDefaultBinaryMessenger messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        if (call.method == 'read') {
          return 'channel-secret-value';
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      const MethodChannelKeyringStore channelStore = MethodChannelKeyringStore();
      await channelStore.write(KeyringKeys.databaseKey, 'dek-val');
      final String? readVal = await channelStore.read(KeyringKeys.databaseKey);
      await channelStore.delete(KeyringKeys.databaseKey);
      await channelStore.deleteAll();

      expect(readVal, 'channel-secret-value');
      expect(channelStore.toString().contains('dek-val'), isFalse);
      expect(calls.map((c) => c.method).toList(), <String>[
        'write',
        'read',
        'delete',
        'deleteAll',
      ]);
    });
  });
}
