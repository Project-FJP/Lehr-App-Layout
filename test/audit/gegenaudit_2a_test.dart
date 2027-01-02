import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/security/backup_service.dart';
import 'package:path/path.dart' as p;

/// Reproductions for the findings of the counter-audit 2A of steps 01–06
/// (commit d5ad73e).
///
/// 2A-M1: the snapshot rotation deletes the newest snapshot after the clock
/// jumped (SPEC_V4.md Teil 6.2).
void main() {
  const int t0 = 1700000000;

  late Directory root;
  final BackupService backupService = BackupService(
    kdfConfig: Argon2idConfig.fastForTests,
    nowUtcSeconds: () => t0,
  );

  setUp(() => root = Directory.systemTemp.createTempSync('lernapp_gegenaudit_2a_'));
  tearDown(() => root.deleteSync(recursive: true));

  AppZones makeZones(String name, {bool portable = false}) {
    final String zone2 = p.join(root.path, name, 'cache');
    final String zone3 = p.join(root.path, name, 'userdata');
    Directory(zone2).createSync(recursive: true);
    Directory(zone3).createSync(recursive: true);
    return AppZones(
      zone1AppDir: p.join(root.path, name, 'bin'),
      zone2CacheDir: zone2,
      zone3UserDataDir: zone3,
      databasePath: p.join(zone3, 'lernapp.db'),
      backupsDir: p.join(zone3, 'backups'),
      isPortable: portable,
      requiresPassphraseUnlock: portable,
    );
  }

  group('2A-M1 the rotation keeps the newest pre-update snapshot', () {
    /// Takes five snapshots at [earlier] + 1..5, then one at [later] with the
    /// database content 6, and returns that last snapshot.
    Future<File> snapshotAfterClockJump(
      AppZones zones, {
      required int earlier,
      required int later,
    }) async {
      final File dbFile = File(zones.databasePath);
      for (int i = 1; i <= 5; i++) {
        dbFile.writeAsBytesSync(<int>[i]);
        await backupService.createPreUpdateSnapshot(
          zones: zones,
          timestampUtc: earlier + i,
        );
      }
      dbFile.writeAsBytesSync(<int>[6]);
      return backupService.createPreUpdateSnapshot(
        zones: zones,
        timestampUtc: later,
      );
    }

    void expectNewestKept(AppZones zones, File newest) {
      expect(newest.existsSync(), isTrue);
      expect(newest.readAsBytesSync(), <int>[6]);
      final List<File> snapshots = backupService.listPreUpdateSnapshots(zones);
      expect(
        snapshots.map((File f) => f.readAsBytesSync().single).toList(),
        <int>[2, 3, 4, 5, 6],
      );
      expect(snapshots.last.path, newest.path);
    }

    test('2A-M1 a snapshot taken after the clock was set back survives the rotation', () async {
      final AppZones zones = makeZones('clock_back');
      // The clock ran an hour ahead while the first five snapshots were taken.
      final File newest =
          await snapshotAfterClockJump(zones, earlier: t0 + 3600, later: t0);
      expectNewestKept(zones, newest);
    });

    test('2A-M1 a snapshot taken after the clock jumped from 1970 to today survives the rotation', () async {
      final AppZones zones = makeZones('clock_1970');
      // A dead clock battery starts the device in 1970. The timestamps of the
      // first five snapshots have four digits, today has ten.
      final File newest =
          await snapshotAfterClockJump(zones, earlier: 3600, later: t0);
      expectNewestKept(zones, newest);
    });
  });
}
