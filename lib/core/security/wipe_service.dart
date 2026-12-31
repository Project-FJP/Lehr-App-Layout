import 'dart:io';

import 'package:lernapp/core/config/app_zones.dart';
import 'package:lernapp/core/db/app_database.dart';
import 'package:lernapp/core/security/keyring_store.dart';
import 'package:path/path.dart' as p;

/// Thrown when the linked Obsidian vault overlaps app-owned data directories.
class WipeOverlapException implements Exception {
  const WipeOverlapException({
    required this.message,
    required this.vaultPath,
    required this.conflictingPath,
  });

  final String message;
  final String vaultPath;
  final String conflictingPath;

  @override
  String toString() => 'WipeOverlapException: $message';
}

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
  ///
  /// In portable mode (`zones.isPortable || zones.requiresPassphraseUnlock`),
  /// the host OS keyring is never touched and [WipeReport.keyringCleared] is `false`.
  ///
  /// Throws [WipeOverlapException] before closing the database, deleting any
  /// files, or clearing the keyring if the linked Obsidian vault overlaps any
  /// app-owned directory or database file.
  Future<WipeReport> wipeAllAppData({
    required AppZones zones,
    required KeyringStore keyringStore,
    AppDatabase? activeDatabase,
  }) async {
    final List<String> fileTargets = <String>[
      zones.databasePath,
      '${zones.databasePath}-wal',
      '${zones.databasePath}-shm',
      '${zones.databasePath}-journal',
    ];
    final String syncDir = p.join(zones.zone3UserDataDir, '_lernapp_sync');
    final List<String> directoryTargets = <String>[
      zones.backupsDir,
      syncDir,
      zones.zone2CacheDir,
    ];

    final String? rawVaultPath = zones.obsidianVaultPath;
    if (rawVaultPath != null && rawVaultPath.isNotEmpty) {
      final String canonicalVault = _canonicalizePath(rawVaultPath);
      final List<String> overlapCandidates = <String>[
        zones.zone3UserDataDir,
        zones.zone2CacheDir,
        zones.backupsDir,
        syncDir,
        ...fileTargets,
      ];
      for (final String candidate in overlapCandidates) {
        final String canonicalCandidate = _canonicalizePath(candidate);
        if (_pathsOverlap(canonicalVault, canonicalCandidate)) {
          throw WipeOverlapException(
            message:
                'Cannot wipe app data while the linked Obsidian vault '
                '($rawVaultPath) overlaps app directory/file ($candidate). '
                'Please unlink the Obsidian vault first and retry.',
            vaultPath: rawVaultPath,
            conflictingPath: candidate,
          );
        }
      }
    }

    bool databaseClosed = false;
    if (activeDatabase != null && !activeDatabase.isClosed) {
      activeDatabase.close();
      databaseClosed = true;
    }

    final List<String> deletedPaths = <String>[];
    for (final String target in fileTargets) {
      final File file = File(target);
      if (file.existsSync()) {
        file.deleteSync();
        deletedPaths.add(target);
      }
    }

    for (final String target in directoryTargets) {
      final Directory dir = Directory(target);
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
        deletedPaths.add(target);
      }
    }

    final bool isPortableMode =
        zones.isPortable || zones.requiresPassphraseUnlock;
    final bool keyringCleared;
    if (isPortableMode) {
      keyringCleared = false;
    } else {
      await keyringStore.deleteAll();
      keyringCleared = true;
    }

    return WipeReport(
      databaseClosed: databaseClosed || activeDatabase == null,
      deletedPaths: deletedPaths,
      keyringCleared: keyringCleared,
      externalObsidianVaultUntouched: true,
    );
  }

  static String _canonicalizePath(String rawPath) {
    final String normalized = p.normalize(p.absolute(rawPath));
    String probe = normalized;
    final List<String> tail = <String>[];

    while (true) {
      final FileSystemEntityType entityType =
          FileSystemEntity.typeSync(probe, followLinks: false);
      if (entityType != FileSystemEntityType.notFound) {
        try {
          final String resolved = File(probe).resolveSymbolicLinksSync();
          return p.normalize(p.joinAll(<String>[resolved, ...tail.reversed]));
        } on FileSystemException {
          return normalized;
        }
      }
      final String parent = p.dirname(probe);
      if (parent == probe) {
        return normalized;
      }
      tail.add(p.basename(probe));
      probe = parent;
    }
  }

  static bool _pathsOverlap(String canonicalA, String canonicalB) {
    return canonicalA == canonicalB ||
        p.isWithin(canonicalA, canonicalB) ||
        p.isWithin(canonicalB, canonicalA);
  }
}
