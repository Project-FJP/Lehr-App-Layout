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

    test('aborts export with BackupVerificationException when database key is missing unless requiresPassphraseUnlock is true', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_hoch3_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones standardZones = createTempZones(root);
      final AppZones portableZones = standardZones.copyWith(
        isPortable: true,
        requiresPassphraseUnlock: true,
      );
      final String dek = generateRandomHexKey();
      final AppDatabase db = AppDatabase.open(
        path: standardZones.databasePath,
        encryptionKey: dek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(db);
      db.close();

      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );

      // 1. Standard zone with missing key in keyring must abort without creating file.
      final InMemoryKeyringStore emptyKeyring = InMemoryKeyringStore();
      final String missingKeyOut = p.join(root.path, 'missing_key.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: standardZones,
          keyringStore: emptyKeyring,
          passphrase: 'backup-passphrase-123',
          outputPath: missingKeyOut,
          createdAtUtc: baseUtc,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(missingKeyOut).existsSync(), isFalse);

      // 2. Standard zone with empty string key in keyring must also abort.
      final InMemoryKeyringStore blankKeyring = InMemoryKeyringStore();
      await blankKeyring.write(KeyringKeys.databaseKey, '');
      final String blankKeyOut = p.join(root.path, 'blank_key.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: standardZones,
          keyringStore: blankKeyring,
          passphrase: 'backup-passphrase-123',
          outputPath: blankKeyOut,
          createdAtUtc: baseUtc,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(blankKeyOut).existsSync(), isFalse);

      // 3. Portable zone (requiresPassphraseUnlock == true) succeeds without keyring DEK
      // and marks requires_passphrase_unlock = true in the manifest.
      final String portableOut = p.join(root.path, 'portable.lernbackup');
      final File portableFile = await backupService.exportBackup(
        zones: portableZones,
        keyringStore: emptyKeyring,
        passphrase: 'backup-passphrase-123',
        outputPath: portableOut,
        createdAtUtc: baseUtc,
        databasePassphrase: dek,
      );
      final Map<String, Object?> portableJson =
          (jsonDecode(portableFile.readAsStringSync()) as Map<Object?, Object?>)
              .cast<String, Object?>();
      final Map<String, Object?> portableManifest =
          (portableJson['manifest']! as Map<Object?, Object?>)
              .cast<String, Object?>();
      expect(portableManifest['requires_passphrase_unlock'], isTrue);

      // Normal export with DEK in keyring marks requires_passphrase_unlock = false.
      final InMemoryKeyringStore populatedKeyring = InMemoryKeyringStore();
      await populatedKeyring.write(KeyringKeys.databaseKey, dek);
      final String standardOut = p.join(root.path, 'standard.lernbackup');
      final File standardFile = await backupService.exportBackup(
        zones: standardZones,
        keyringStore: populatedKeyring,
        passphrase: 'backup-passphrase-123',
        outputPath: standardOut,
        createdAtUtc: baseUtc,
      );
      final Map<String, Object?> standardJson =
          (jsonDecode(standardFile.readAsStringSync()) as Map<Object?, Object?>)
              .cast<String, Object?>();
      final Map<String, Object?> standardManifest =
          (standardJson['manifest']! as Map<Object?, Object?>)
              .cast<String, Object?>();
      expect(standardManifest['requires_passphrase_unlock'], isFalse);
    });

    test('preserves existing database and keyring and removes temp files when restore fails on keyring write, corrupt DB, or swap error', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_hoch2_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones zones = createTempZones(root);
      final String oldDek = generateRandomHexKey();
      final String newDek = generateRandomHexKey();
      final String otherDek = generateRandomHexKey();
      final String wrongBackupDek = generateRandomHexKey();

      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );

      void insertMarkerChunk(AppDatabase db, String chunkId, String title) {
        db.execute(
          '''
          INSERT INTO micro_chunks (
            chunk_id, concept_id, module_id, title, explanation_md, context_md,
            example_connections_json, sensory_cues_json, content_version, content_hash,
            status, updated_at_utc
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
          ''',
          <Object?>[
            chunkId,
            'con_1',
            'mod_1',
            title,
            'Erklärung',
            'Kontext',
            '[]',
            '[]',
            '1.0.0',
            'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
            'active',
            baseUtc,
          ],
        );
      }

      void expectOldDbAndKeyIntact(String? actualKey) {
        expect(actualKey, oldDek);
        expect(File('${zones.databasePath}.restore.tmp').existsSync(), isFalse);
        expect(File('${zones.databasePath}.rollback.tmp').existsSync(), isFalse);
        final AppDatabase verifyDb = AppDatabase.open(
          path: zones.databasePath,
          encryptionKey: oldDek,
          requireEncryption: true,
          factory: const NativeSqlite3DatabaseFactory(),
        );
        try {
          final rows = verifyDb.select(
            'SELECT chunk_id FROM micro_chunks WHERE chunk_id = ?;',
            <Object?>['chk_old'],
          );
          expect(rows.length, 1);
        } finally {
          verifyDb.close();
        }
      }

      // Create the backup source for a valid new database ('chk_new', newDek).
      final Directory srcNewDir = Directory(p.join(root.path, 'src_new'))
        ..createSync(recursive: true);
      final AppZones srcNewZones = createTempZones(srcNewDir);
      final InMemoryKeyringStore srcNewKeyring = InMemoryKeyringStore();
      await srcNewKeyring.write(KeyringKeys.databaseKey, newDek);
      final AppDatabase newDb = AppDatabase.open(
        path: srcNewZones.databasePath,
        encryptionKey: newDek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(newDb);
      insertMarkerChunk(newDb, 'chk_new', 'new chunk');
      newDb.close();
      final String validNewBackupPath = p.join(root.path, 'new.lernbackup');
      await backupService.exportBackup(
        zones: srcNewZones,
        keyringStore: srcNewKeyring,
        passphrase: 'backup-passphrase-123',
        outputPath: validNewBackupPath,
        createdAtUtc: baseUtc,
      );

      // Create a cryptographically valid .lernbackup whose embedded DB key does not match the DB file.
      final Directory srcMismatchDir = Directory(p.join(root.path, 'src_mismatch'))
        ..createSync(recursive: true);
      final AppZones srcMismatchZones = createTempZones(srcMismatchDir);
      final InMemoryKeyringStore srcMismatchKeyring = InMemoryKeyringStore();
      await srcMismatchKeyring.write(KeyringKeys.databaseKey, wrongBackupDek);
      final AppDatabase mismatchDb = AppDatabase.open(
        path: srcMismatchZones.databasePath,
        encryptionKey: otherDek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(mismatchDb);
      mismatchDb.close();
      final String badKeyBackupPath = p.join(root.path, 'bad_db_key.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: srcMismatchZones,
          keyringStore: srcMismatchKeyring,
          passphrase: 'backup-passphrase-123',
          outputPath: badKeyBackupPath,
          createdAtUtc: baseUtc,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(badKeyBackupPath).existsSync(), isFalse);

      // Build the cryptographically valid .lernbackup directly so the restore
      // check for a mismatched embedded DB key stays exercised without weakening.
      await _writeAuthenticBackupArchive(
        outputPath: badKeyBackupPath,
        dbBytes: File(srcMismatchZones.databasePath).readAsBytesSync(),
        databaseKey: wrongBackupDek,
        passphrase: 'backup-passphrase-123',
        createdAtUtc: baseUtc,
      );

      // Seed existing database ('chk_old', oldDek).
      final AppDatabase oldDb = AppDatabase.open(
        path: zones.databasePath,
        encryptionKey: oldDek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(oldDb);
      insertMarkerChunk(oldDb, 'chk_old', 'old chunk');
      oldDb.close();

      // 1. Keyring write throws -> existing DB and keyring stay intact, no temp files remain.
      final _HookedKeyringStore failingWriteKeyring = _HookedKeyringStore(
        initialEntries: <String, String>{KeyringKeys.databaseKey: oldDek},
        onWrite: (String key, String value) {
          throw StateError('Simulated OS keyring write failure');
        },
      );
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: validNewBackupPath,
          passphrase: 'backup-passphrase-123',
          zones: zones,
          keyringStore: failingWriteKeyring,
        ),
        throwsA(isA<StateError>()),
      );
      expectOldDbAndKeyIntact(await failingWriteKeyring.read(KeyringKeys.databaseKey));

      // 2. Corrupt/wrong-key DB inside valid .lernbackup -> rejected before touching old DB or keyring.
      final InMemoryKeyringStore normalKeyring = InMemoryKeyringStore();
      await normalKeyring.write(KeyringKeys.databaseKey, oldDek);
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: badKeyBackupPath,
          passphrase: 'backup-passphrase-123',
          zones: zones,
          keyringStore: normalKeyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expectOldDbAndKeyIntact(await normalKeyring.read(KeyringKeys.databaseKey));

      // 3. Filesystem swap failure after keyring write succeeds -> both DB and keyring roll back.
      bool triggeredSwapFailure = false;
      final _HookedKeyringStore swapFailKeyring = _HookedKeyringStore(
        initialEntries: <String, String>{KeyringKeys.databaseKey: oldDek},
        onWrite: (String key, String value) {
          if (!triggeredSwapFailure) {
            triggeredSwapFailure = true;
            final File restoreTmp = File('${zones.databasePath}.restore.tmp');
            if (restoreTmp.existsSync()) {
              restoreTmp.deleteSync();
            }
          }
        },
      );
      await expectLater(
        () => backupService.restoreBackup(
          backupPath: validNewBackupPath,
          passphrase: 'backup-passphrase-123',
          zones: zones,
          keyringStore: swapFailKeyring,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(triggeredSwapFailure, isTrue);
      expectOldDbAndKeyIntact(await swapFailKeyring.read(KeyringKeys.databaseKey));
    });

    test('aborts wipe with WipeOverlapException before touching DB, files or keyring when Obsidian vault overlaps app directories', () async {
      final Directory root = Directory.systemTemp.createTempSync('lernapp_mittel2_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones baseZones = createTempZones(root);
      final List<({String label, String vaultPath})> cases =
          <({String label, String vaultPath})>[
        (label: 'vault wraps app directories', vaultPath: root.path),
        (
          label: 'vault inside zone3UserDataDir',
          vaultPath: p.join(baseZones.zone3UserDataDir, 'vault'),
        ),
        (
          label: 'vault inside backupsDir',
          vaultPath: p.join(baseZones.backupsDir, 'vault'),
        ),
        (
          label: 'vault inside zone2CacheDir',
          vaultPath: p.join(baseZones.zone2CacheDir, 'vault'),
        ),
      ];

      for (int i = 0; i < cases.length; i++) {
        final ({String label, String vaultPath}) testCase = cases[i];
        final Directory caseRoot =
            Directory(p.join(root.path, 'case_$i'))..createSync(recursive: true);
        final AppZones caseZones = createTempZones(caseRoot);
        final String vaultPath = i == 0
            ? caseRoot.path
            : p.join(
                i == 1
                    ? caseZones.zone3UserDataDir
                    : i == 2
                        ? caseZones.backupsDir
                        : caseZones.zone2CacheDir,
                'vault',
              );
        Directory(vaultPath).createSync(recursive: true);
        final AppZones overlappingZones =
            caseZones.copyWith(obsidianVaultPath: vaultPath);

        final InMemoryKeyringStore keyring = InMemoryKeyringStore();
        final String dek = generateRandomHexKey();
        await keyring.write(KeyringKeys.databaseKey, dek);
        await keyring.write(KeyringKeys.geminiOAuthToken, 'oauth-keep-me-$i');

        final AppDatabase db = AppDatabase.open(
          path: overlappingZones.databasePath,
          encryptionKey: dek,
          requireEncryption: true,
          factory: const NativeSqlite3DatabaseFactory(),
        );
        seedDatabase(db);
        Directory(overlappingZones.backupsDir).createSync(recursive: true);
        final File backupFile =
            File(p.join(overlappingZones.backupsDir, 'snap.db.bak'))
              ..writeAsBytesSync(<int>[1, 2, 3]);
        final File cacheFile =
            File(p.join(overlappingZones.zone2CacheDir, 'cache.bin'))
              ..writeAsBytesSync(<int>[4, 5, 6]);
        final File vaultNote = File(p.join(vaultPath, 'note.md'))
          ..writeAsStringSync('# Keep this vault note intact');

        try {
          await expectLater(
            () => const WipeService().wipeAllAppData(
              zones: overlappingZones,
              keyringStore: keyring,
              activeDatabase: db,
            ),
            throwsA(
              isA<WipeOverlapException>().having(
                (WipeOverlapException e) => e.message.toLowerCase(),
                'message explaining to unlink vault first',
                allOf(
                  contains('vault'),
                  anyOf(contains('unlink'), contains('disconnect'), contains('lösen')),
                ),
              ),
            ),
            reason: testCase.label,
          );

          expect(db.isClosed, isFalse, reason: testCase.label);
          expect(File(overlappingZones.databasePath).existsSync(), isTrue,
              reason: testCase.label);
          expect(backupFile.existsSync(), isTrue, reason: testCase.label);
          expect(cacheFile.existsSync(), isTrue, reason: testCase.label);
          expect(vaultNote.existsSync(), isTrue, reason: testCase.label);
          expect(
            vaultNote.readAsStringSync(),
            '# Keep this vault note intact',
            reason: testCase.label,
          );
          expect(
            await keyring.read(KeyringKeys.databaseKey),
            dek,
            reason: testCase.label,
          );
          expect(
            await keyring.read(KeyringKeys.geminiOAuthToken),
            'oauth-keep-me-$i',
            reason: testCase.label,
          );
        } finally {
          db.close();
        }
      }
    });

    test('enforces portable passphrase validation, requires passphrase on standard->portable restore, and reports keyringCleared=false on portable wipe', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('lernapp_portable_guard_');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });

      final AppZones portableZones = createTempZones(root).copyWith(
        isPortable: true,
        requiresPassphraseUnlock: true,
      );
      final AppZones stdZones = createTempZones(
        Directory(p.join(root.path, 'std'))..createSync(recursive: true),
      );
      const String portablePass = 'portable-secret-pass';
      final String stdDek = generateRandomHexKey();

      final AppDatabase portableDb = AppDatabase.open(
        path: portableZones.databasePath,
        encryptionKey: portablePass,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(portableDb);
      portableDb.close();

      final AppDatabase stdDb = AppDatabase.open(
        path: stdZones.databasePath,
        encryptionKey: stdDek,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      seedDatabase(stdDb);
      stdDb.close();

      final _HookedKeyringStore forbiddenKeyring = _HookedKeyringStore(
        initialEntries: <String, String>{KeyringKeys.databaseKey: stdDek},
        onRead: (String key) =>
            throw StateError('Portable mode must never read host keyring'),
        onWrite: (String key, String value) =>
            throw StateError('Portable mode must never write host keyring'),
        onDelete: (String key) =>
            throw StateError('Portable mode must never delete from host keyring'),
        onDeleteAll: () =>
            throw StateError('Portable mode must never clear host keyring'),
      );

      final BackupService backupService = BackupService(
        kdfConfig: Argon2idConfig.fastForTests,
      );

      // Portable export with wrong databasePassphrase aborts without creating archive.
      final String wrongPassOut = p.join(root.path, 'wrong_pass.lernbackup');
      await expectLater(
        () => backupService.exportBackup(
          zones: portableZones,
          keyringStore: forbiddenKeyring,
          passphrase: 'backup-passphrase-123',
          outputPath: wrongPassOut,
          databasePassphrase: 'wrong-db-passphrase',
          createdAtUtc: baseUtc,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      expect(File(wrongPassOut).existsSync(), isFalse);

      // Portable export with correct databasePassphrase succeeds without touching host keyring.
      final String okPassOut = p.join(root.path, 'ok_pass.lernbackup');
      await backupService.exportBackup(
        zones: portableZones,
        keyringStore: forbiddenKeyring,
        passphrase: 'backup-passphrase-123',
        outputPath: okPassOut,
        databasePassphrase: portablePass,
        createdAtUtc: baseUtc,
      );
      expect(File(okPassOut).existsSync(), isTrue);

      // Standard backup restored into portable install without databasePassphrase aborts cleanly.
      final InMemoryKeyringStore stdKeyring = InMemoryKeyringStore();
      await stdKeyring.write(KeyringKeys.databaseKey, stdDek);
      final String stdBackupPath = p.join(root.path, 'std.lernbackup');
      await backupService.exportBackup(
        zones: stdZones,
        keyringStore: stdKeyring,
        passphrase: 'backup-passphrase-123',
        outputPath: stdBackupPath,
        createdAtUtc: baseUtc,
      );

      await expectLater(
        () => backupService.restoreBackup(
          backupPath: stdBackupPath,
          passphrase: 'backup-passphrase-123',
          zones: portableZones,
          keyringStore: forbiddenKeyring,
        ),
        throwsA(isA<BackupVerificationException>()),
      );
      final AppDatabase stillPortable = AppDatabase.open(
        path: portableZones.databasePath,
        encryptionKey: portablePass,
        requireEncryption: true,
        factory: const NativeSqlite3DatabaseFactory(),
      );
      stillPortable.close();

      // Portable wipe leaves host keyring untouched and reports keyringCleared == false.
      final WipeReport report = await const WipeService().wipeAllAppData(
        zones: portableZones,
        keyringStore: forbiddenKeyring,
      );
      expect(report.keyringCleared, isFalse);
      expect(File(portableZones.databasePath).existsSync(), isFalse);
    });
  });
}

Future<void> _writeAuthenticBackupArchive({
  required String outputPath,
  required Uint8List dbBytes,
  required String? databaseKey,
  required String passphrase,
  required int createdAtUtc,
}) async {
  final bool requiresPassphraseUnlock = databaseKey == null;
  final List<int> salt = List<int>.generate(16, (int i) => i + 1);
  final List<int> nonce = List<int>.generate(12, (int i) => i + 1);

  List<int> canonicalJson(Map<String, Object?> map) {
    final List<String> keys = map.keys.toList()..sort();
    return utf8.encode(
      jsonEncode(<String, Object?>{for (final String k in keys) k: map[k]}),
    );
  }

  Future<String> sha256Hex(List<int> bytes) async {
    final Hash hash = await Sha256().hash(bytes);
    return hash.bytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  final Map<String, Object?> aad = <String, Object?>{
    'format_version': 1,
    'created_at_utc': createdAtUtc,
    'kdf': 'argon2id',
    'kdf_memory_kib': Argon2idConfig.fastForTests.memoryKiB,
    'kdf_iterations': Argon2idConfig.fastForTests.iterations,
    'kdf_parallelism': Argon2idConfig.fastForTests.parallelism,
    'cipher': 'aes-256-gcm',
    'requires_passphrase_unlock': requiresPassphraseUnlock,
    'salt_b64': base64Encode(salt),
    'nonce_b64': base64Encode(nonce),
  };
  final SecretKey derivedKey = await Argon2id(
    memory: Argon2idConfig.fastForTests.memoryKiB,
    iterations: Argon2idConfig.fastForTests.iterations,
    parallelism: Argon2idConfig.fastForTests.parallelism,
    hashLength: Argon2idConfig.fastForTests.hashLength,
  ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  final SecretBox box = await AesGcm.with256bits().encrypt(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'db_bytes_b64': base64Encode(dbBytes),
        'database_key': databaseKey,
        'requires_passphrase_unlock': requiresPassphraseUnlock,
      }),
    ),
    secretKey: derivedKey,
    nonce: nonce,
    aad: canonicalJson(aad),
  );
  final Map<String, Object?> manifest = <String, Object?>{
    ...aad,
    'mac_b64': base64Encode(box.mac.bytes),
    'payload_sha256': await sha256Hex(box.cipherText),
  };
  manifest['manifest_sha256'] = await sha256Hex(canonicalJson(manifest));
  File(outputPath).writeAsStringSync(
    jsonEncode(<String, Object?>{
      'manifest': manifest,
      'ciphertext_b64': base64Encode(box.cipherText),
    }),
  );
}

class _HookedKeyringStore implements KeyringStore {
  _HookedKeyringStore({
    Map<String, String> initialEntries = const <String, String>{},
    this.onRead,
    this.onWrite,
    this.onDelete,
    this.onDeleteAll,
  }) : _entries = Map<String, String>.from(initialEntries);

  final Map<String, String> _entries;
  final void Function(String key)? onRead;
  final void Function(String key, String value)? onWrite;
  final void Function(String key)? onDelete;
  final void Function()? onDeleteAll;

  @override
  Future<String?> read(String key) async {
    onRead?.call(key);
    return _entries[key];
  }

  @override
  Future<void> write(String key, String value) async {
    onWrite?.call(key, value);
    _entries[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    onDelete?.call(key);
    _entries.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    onDeleteAll?.call();
    _entries.clear();
  }
}
