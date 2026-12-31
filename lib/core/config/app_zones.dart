import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Supported runtime platforms for 3-zone path resolution.
enum AppPlatform {
  linux,
  macos,
  windows,
  android,
  ios;

  /// Whether this platform is a desktop target supporting `.portable` mode.
  bool get isDesktop =>
      this == AppPlatform.linux ||
      this == AppPlatform.macos ||
      this == AppPlatform.windows;

  /// Detects the active platform from `dart:io`.
  static AppPlatform current() {
    if (Platform.isLinux) return AppPlatform.linux;
    if (Platform.isMacOS) return AppPlatform.macos;
    if (Platform.isWindows) return AppPlatform.windows;
    if (Platform.isAndroid) return AppPlatform.android;
    if (Platform.isIOS) return AppPlatform.ios;
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }
}

/// Immutable directory and file paths separating the app into 3 storage zones.
class AppZones {
  const AppZones({
    required this.zone1AppDir,
    required this.zone2CacheDir,
    required this.zone3UserDataDir,
    required this.databasePath,
    required this.backupsDir,
    required this.isPortable,
    required this.requiresPassphraseUnlock,
    this.obsidianVaultPath,
  });

  /// Zone 1: Read-only app binary and bundled assets.
  final String zone1AppDir;

  /// Zone 2: Disposable cache directory.
  final String zone2CacheDir;

  /// Zone 3: Persistent user data directory.
  final String zone3UserDataDir;

  /// Full path to the SQLCipher database file inside Zone 3.
  final String databasePath;

  /// Full path to the backup snapshot directory inside Zone 3.
  final String backupsDir;

  /// Optional external Obsidian vault path (never wiped by app reset).
  final String? obsidianVaultPath;

  /// Whether portable mode (`.portable` marker beside desktop executable) is active.
  final bool isPortable;

  /// Whether unlocking the DB requires a user passphrase (true in portable mode).
  final bool requiresPassphraseUnlock;

  AppZones copyWith({
    String? zone1AppDir,
    String? zone2CacheDir,
    String? zone3UserDataDir,
    String? databasePath,
    String? backupsDir,
    String? obsidianVaultPath,
    bool clearObsidianVaultPath = false,
    bool? isPortable,
    bool? requiresPassphraseUnlock,
  }) {
    return AppZones(
      zone1AppDir: zone1AppDir ?? this.zone1AppDir,
      zone2CacheDir: zone2CacheDir ?? this.zone2CacheDir,
      zone3UserDataDir: zone3UserDataDir ?? this.zone3UserDataDir,
      databasePath: databasePath ?? this.databasePath,
      backupsDir: backupsDir ?? this.backupsDir,
      obsidianVaultPath: clearObsidianVaultPath
          ? null
          : (obsidianVaultPath ?? this.obsidianVaultPath),
      isPortable: isPortable ?? this.isPortable,
      requiresPassphraseUnlock:
          requiresPassphraseUnlock ?? this.requiresPassphraseUnlock,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppZones &&
        other.zone1AppDir == zone1AppDir &&
        other.zone2CacheDir == zone2CacheDir &&
        other.zone3UserDataDir == zone3UserDataDir &&
        other.databasePath == databasePath &&
        other.backupsDir == backupsDir &&
        other.obsidianVaultPath == obsidianVaultPath &&
        other.isPortable == isPortable &&
        other.requiresPassphraseUnlock == requiresPassphraseUnlock;
  }

  @override
  int get hashCode => Object.hash(
        zone1AppDir,
        zone2CacheDir,
        zone3UserDataDir,
        databasePath,
        backupsDir,
        obsidianVaultPath,
        isPortable,
        requiresPassphraseUnlock,
      );

  @override
  String toString() {
    return 'AppZones(zone1AppDir: $zone1AppDir, zone2CacheDir: $zone2CacheDir, '
        'zone3UserDataDir: $zone3UserDataDir, databasePath: $databasePath, '
        'backupsDir: $backupsDir, obsidianVaultPath: $obsidianVaultPath, '
        'isPortable: $isPortable, '
        'requiresPassphraseUnlock: $requiresPassphraseUnlock)';
  }
}

/// Pure, injectable resolver for Zone 1, Zone 2 and Zone 3 paths.
class AppZonesResolver {
  const AppZonesResolver({this.fileExists});

  /// File existence probe used to detect the `.portable` marker file.
  final bool Function(String path)? fileExists;

  /// Resolves the 3 storage zones without OS side effects when inputs are injected.
  AppZones resolve({
    required AppPlatform platform,
    String? executablePath,
    String? homeDir,
    String? xdgDataHome,
    String? xdgCacheHome,
    String? appDataDir,
    String? localAppDataDir,
    String? appSupportDir,
    String? cacheDir,
    String? appInstallDir,
    String? obsidianVaultPath,
    bool Function(String path)? fileExistsOverride,
  }) {
    final p.Context ctx = p.Context(
      style: platform == AppPlatform.windows ? p.Style.windows : p.Style.posix,
    );
    final bool Function(String path) checkExists =
        fileExistsOverride ?? fileExists ?? _defaultFileExists;

    final String? execDir = _nonEmpty(executablePath) != null
        ? ctx.dirname(executablePath!)
        : null;

    if (platform.isDesktop && execDir != null) {
      final String portableMarker = ctx.join(execDir, '.portable');
      if (checkExists(portableMarker)) {
        final String portableCache = ctx.join(execDir, 'portable_data', 'cache');
        final String portableUserData =
            ctx.join(execDir, 'portable_data', 'userdata');
        return AppZones(
          zone1AppDir: execDir,
          zone2CacheDir: portableCache,
          zone3UserDataDir: portableUserData,
          databasePath: ctx.join(portableUserData, 'lernapp.db'),
          backupsDir: ctx.join(portableUserData, 'backups'),
          obsidianVaultPath: _nonEmpty(obsidianVaultPath),
          isPortable: true,
          requiresPassphraseUnlock: true,
        );
      }
    }

    final String resolvedHome = _nonEmpty(homeDir) ??
        (platform == AppPlatform.windows ? r'C:\Users\default' : '/home/user');

    late final String zone1;
    late final String zone2;
    late final String zone3;

    switch (platform) {
      case AppPlatform.linux:
        final String dataBase =
            _nonEmpty(xdgDataHome) ?? ctx.join(resolvedHome, '.local', 'share');
        final String cacheBase =
            _nonEmpty(xdgCacheHome) ?? ctx.join(resolvedHome, '.cache');
        zone1 = _nonEmpty(appInstallDir) ?? ctx.join(dataBase, 'lernapp', 'bin');
        zone2 = _nonEmpty(cacheDir) ?? ctx.join(cacheBase, 'lernapp', 'cache');
        zone3 = _nonEmpty(appSupportDir) ??
            ctx.join(dataBase, 'lernapp', 'userdata');
      case AppPlatform.macos:
        zone1 = _nonEmpty(appInstallDir) ??
            execDir ??
            ctx.join(resolvedHome, 'Applications', 'lernapp');
        zone2 = _nonEmpty(cacheDir) ??
            ctx.join(resolvedHome, 'Library', 'Caches', 'lernapp', 'cache');
        zone3 = _nonEmpty(appSupportDir) ??
            ctx.join(
              resolvedHome,
              'Library',
              'Application Support',
              'lernapp',
              'userdata',
            );
      case AppPlatform.windows:
        final String localBase =
            _nonEmpty(localAppDataDir) ?? ctx.join(resolvedHome, 'AppData', 'Local');
        final String roamingBase =
            _nonEmpty(appDataDir) ?? ctx.join(resolvedHome, 'AppData', 'Roaming');
        zone1 = _nonEmpty(appInstallDir) ??
            execDir ??
            ctx.join(localBase, 'lernapp', 'bin');
        zone2 = _nonEmpty(cacheDir) ?? ctx.join(localBase, 'lernapp', 'cache');
        zone3 = _nonEmpty(appSupportDir) ??
            ctx.join(roamingBase, 'lernapp', 'userdata');
      case AppPlatform.android:
      case AppPlatform.ios:
        final String supportBase =
            _nonEmpty(appSupportDir) ?? ctx.join(resolvedHome, 'files');
        zone1 = _nonEmpty(appInstallDir) ?? ctx.join(resolvedHome, 'app');
        zone2 = _nonEmpty(cacheDir) ?? ctx.join(resolvedHome, 'cache');
        zone3 = ctx.join(supportBase, 'userdata');
    }

    return AppZones(
      zone1AppDir: zone1,
      zone2CacheDir: zone2,
      zone3UserDataDir: zone3,
      databasePath: ctx.join(zone3, 'lernapp.db'),
      backupsDir: ctx.join(zone3, 'backups'),
      obsidianVaultPath: _nonEmpty(obsidianVaultPath),
      isPortable: false,
      requiresPassphraseUnlock: false,
    );
  }

  /// Resolves the 3 storage zones for the current runtime device via `path_provider`.
  Future<AppZones> resolveForCurrentDevice({String? obsidianVaultPath}) async {
    final AppPlatform platform = AppPlatform.current();
    final Map<String, String> env = Platform.environment;
    final Directory supportDir = await getApplicationSupportDirectory();
    final Directory cacheDir = await getApplicationCacheDirectory();

    return resolve(
      platform: platform,
      executablePath: Platform.resolvedExecutable,
      homeDir: env['HOME'] ?? env['USERPROFILE'],
      xdgDataHome: env['XDG_DATA_HOME'],
      xdgCacheHome: env['XDG_CACHE_HOME'],
      appDataDir: env['APPDATA'],
      localAppDataDir: env['LOCALAPPDATA'],
      appSupportDir: supportDir.path,
      cacheDir: cacheDir.path,
      obsidianVaultPath: obsidianVaultPath,
    );
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.isEmpty) return null;
    return value;
  }

  static bool _defaultFileExists(String path) => File(path).existsSync();
}
