import 'dart:io';

import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:path/path.dart' as p;

/// Result summary returned after executing [WipeService.wipeAllAppData].
class WipeReport {
  const WipeReport({
    required this.databaseClosed,
    required this.deletedPaths,
    required this.keyringCleared,
    required this.externalObsidianVaultUntouched,
  });

  final bool databaseClosed;
  final List<String> deletedPaths;
  final bool keyringCleared;
  final bool externalObsidianVaultUntouched;
}

/// DSGVO-compliant in-app complete reset service across Zone 2, Zone 3 and OS keyring.
///
/// Guarantees that any linked external Obsidian vault is never modified or deleted.
class WipeService {
  const WipeService();

  /// Closes the database, removes all app-owned DB/backup/cache files and clears keyring entries.
  Future<WipeReport> wipeAllAppData({
    required AppZones zones,
    required KeyringStore keyringStore,
    AppDatabase? activeDatabase,
  }) async {
    bool databaseClosed = false;
    if (activeDatabase != null && !activeDatabase.isClosed) {
      activeDatabase.close();
      databaseClosed = true;
    }

    final String? protectedVault =
        (zones.obsidianVaultPath != null && zones.obsidianVaultPath!.isNotEmpty)
            ? p.normalize(p.absolute(zones.obsidianVaultPath!))
            : null;

    final List<String> deletedPaths = <String>[];
    final List<String> fileTargets = <String>[
      zones.databasePath,
      '${zones.databasePath}-wal',
      '${zones.databasePath}-shm',
      '${zones.databasePath}-journal',
    ];
    final List<String> directoryTargets = <String>[
      zones.backupsDir,
      p.join(zones.zone3UserDataDir, '_lernapp_sync'),
      zones.zone2CacheDir,
    ];

    for (final String target in fileTargets) {
      if (_isProtectedPath(target, protectedVault)) continue;
      final File file = File(target);
      if (file.existsSync()) {
        file.deleteSync();
        deletedPaths.add(target);
      }
    }

    for (final String target in directoryTargets) {
      if (_isProtectedPath(target, protectedVault)) continue;
      final Directory dir = Directory(target);
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
        deletedPaths.add(target);
      }
    }

    await keyringStore.deleteAll();

    return WipeReport(
      databaseClosed: databaseClosed || activeDatabase == null,
      deletedPaths: deletedPaths,
      keyringCleared: true,
      externalObsidianVaultUntouched: true,
    );
  }

  static bool _isProtectedPath(String candidatePath, String? vaultPath) {
    if (vaultPath == null) return false;
    final String normalizedCandidate = p.normalize(p.absolute(candidatePath));
    return normalizedCandidate == vaultPath ||
        p.isWithin(vaultPath, normalizedCandidate) ||
        p.isWithin(normalizedCandidate, vaultPath);
  }
}
