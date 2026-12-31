import 'package:flutter_test/flutter_test.dart';
import 'package:lernapp/core/config/app_zones.dart';

void main() {
  group('AppZonesResolver', () {
    test('resolves Linux standard zones under user-writable home paths', () {
      const resolver = AppZonesResolver();

      final zones = resolver.resolve(
        platform: AppPlatform.linux,
        homeDir: '/home/alice',
        executablePath: '/home/alice/.local/share/lernapp/bin/lernapp',
        fileExistsOverride: (_) => false,
      );

      expect(zones.zone1AppDir, '/home/alice/.local/share/lernapp/bin');
      expect(zones.zone1AppDir.startsWith('/opt/'), isFalse);
      expect(zones.zone2CacheDir, '/home/alice/.cache/lernapp/cache');
      expect(zones.zone3UserDataDir, '/home/alice/.local/share/lernapp/userdata');
      expect(
        zones.databasePath,
        '/home/alice/.local/share/lernapp/userdata/lernapp.db',
      );
      expect(
        zones.backupsDir,
        '/home/alice/.local/share/lernapp/userdata/backups',
      );
      expect(
        <String>{
          zones.zone1AppDir,
          zones.zone2CacheDir,
          zones.zone3UserDataDir,
        }.length,
        3,
      );
      expect(zones.isPortable, isFalse);
      expect(zones.requiresPassphraseUnlock, isFalse);
    });

    test('honors XDG overrides on Linux', () {
      const resolver = AppZonesResolver();

      final zones = resolver.resolve(
        platform: AppPlatform.linux,
        homeDir: '/home/alice',
        xdgDataHome: '/mnt/data/xdg',
        xdgCacheHome: '/mnt/cache/xdg',
        fileExistsOverride: (_) => false,
      );

      expect(zones.zone1AppDir, '/mnt/data/xdg/lernapp/bin');
      expect(zones.zone2CacheDir, '/mnt/cache/xdg/lernapp/cache');
      expect(zones.zone3UserDataDir, '/mnt/data/xdg/lernapp/userdata');
      expect(zones.databasePath, '/mnt/data/xdg/lernapp/userdata/lernapp.db');
      expect(zones.backupsDir, '/mnt/data/xdg/lernapp/userdata/backups');
      expect(zones.isPortable, isFalse);
    });

    test('resolves macOS standard zones cleanly', () {
      const resolver = AppZonesResolver();

      final zones = resolver.resolve(
        platform: AppPlatform.macos,
        homeDir: '/Users/alice',
        executablePath: '/Applications/LernApp.app/Contents/MacOS/lernapp',
        fileExistsOverride: (_) => false,
      );

      expect(zones.zone1AppDir, '/Applications/LernApp.app/Contents/MacOS');
      expect(
        zones.zone2CacheDir,
        '/Users/alice/Library/Caches/lernapp/cache',
      );
      expect(
        zones.zone3UserDataDir,
        '/Users/alice/Library/Application Support/lernapp/userdata',
      );
      expect(
        zones.databasePath,
        '/Users/alice/Library/Application Support/lernapp/userdata/lernapp.db',
      );
      expect(
        zones.backupsDir,
        '/Users/alice/Library/Application Support/lernapp/userdata/backups',
      );
      expect(zones.isPortable, isFalse);
      expect(zones.requiresPassphraseUnlock, isFalse);
    });

    test('resolves Windows standard zones with Windows separators', () {
      const resolver = AppZonesResolver();

      final zones = resolver.resolve(
        platform: AppPlatform.windows,
        executablePath: r'C:\Program Files\LernApp\lernapp.exe',
        appDataDir: r'C:\Users\alice\AppData\Roaming',
        localAppDataDir: r'C:\Users\alice\AppData\Local',
        fileExistsOverride: (_) => false,
      );

      expect(zones.zone1AppDir, r'C:\Program Files\LernApp');
      expect(
        zones.zone2CacheDir,
        r'C:\Users\alice\AppData\Local\lernapp\cache',
      );
      expect(
        zones.zone3UserDataDir,
        r'C:\Users\alice\AppData\Roaming\lernapp\userdata',
      );
      expect(
        zones.databasePath,
        r'C:\Users\alice\AppData\Roaming\lernapp\userdata\lernapp.db',
      );
      expect(
        zones.backupsDir,
        r'C:\Users\alice\AppData\Roaming\lernapp\userdata\backups',
      );
      expect(zones.isPortable, isFalse);
      expect(zones.requiresPassphraseUnlock, isFalse);
    });

    test('ignores .portable marker on Android and iOS', () {
      const resolver = AppZonesResolver();

      final androidZones = resolver.resolve(
        platform: AppPlatform.android,
        appInstallDir: '/data/app/lernapp',
        cacheDir: '/data/user/0/app.lernapp/cache',
        appSupportDir: '/data/user/0/app.lernapp/files',
        executablePath: '/data/app/lernapp/liblernapp.so',
        fileExistsOverride: (_) => true,
      );
      expect(androidZones.zone1AppDir, '/data/app/lernapp');
      expect(androidZones.zone2CacheDir, '/data/user/0/app.lernapp/cache');
      expect(
        androidZones.zone3UserDataDir,
        '/data/user/0/app.lernapp/files/userdata',
      );
      expect(
        androidZones.databasePath,
        '/data/user/0/app.lernapp/files/userdata/lernapp.db',
      );
      expect(androidZones.isPortable, isFalse);
      expect(androidZones.requiresPassphraseUnlock, isFalse);

      final iosZones = resolver.resolve(
        platform: AppPlatform.ios,
        appInstallDir: '/var/containers/Bundle/Application/LernApp.app',
        cacheDir: '/var/mobile/Containers/Data/Library/Caches',
        appSupportDir: '/var/mobile/Containers/Data/Library/Application Support',
        executablePath:
            '/var/containers/Bundle/Application/LernApp.app/Runner',
        fileExistsOverride: (_) => true,
      );
      expect(iosZones.isPortable, isFalse);
      expect(iosZones.requiresPassphraseUnlock, isFalse);
      expect(
        iosZones.databasePath,
        '/var/mobile/Containers/Data/Library/Application Support/userdata/lernapp.db',
      );
    });

    test('activates portable mode on Linux, macOS and Windows', () {
      const linuxExec = '/media/usb/lernapp/lernapp';
      final linuxResolver = AppZonesResolver(
        fileExists: (path) => path == '/media/usb/lernapp/.portable',
      );
      final linuxZones = linuxResolver.resolve(
        platform: AppPlatform.linux,
        homeDir: '/home/alice',
        executablePath: linuxExec,
      );
      expect(linuxZones.zone1AppDir, '/media/usb/lernapp');
      expect(linuxZones.zone2CacheDir, '/media/usb/lernapp/portable_data/cache');
      expect(
        linuxZones.zone3UserDataDir,
        '/media/usb/lernapp/portable_data/userdata',
      );
      expect(
        linuxZones.databasePath,
        '/media/usb/lernapp/portable_data/userdata/lernapp.db',
      );
      expect(
        linuxZones.backupsDir,
        '/media/usb/lernapp/portable_data/userdata/backups',
      );
      expect(linuxZones.isPortable, isTrue);
      expect(linuxZones.requiresPassphraseUnlock, isTrue);

      final macResolver = AppZonesResolver(
        fileExists: (path) => path == '/Volumes/Stick/LernApp/.portable',
      );
      final macZones = macResolver.resolve(
        platform: AppPlatform.macos,
        homeDir: '/Users/alice',
        executablePath: '/Volumes/Stick/LernApp/lernapp',
      );
      expect(
        macZones.zone2CacheDir,
        '/Volumes/Stick/LernApp/portable_data/cache',
      );
      expect(
        macZones.zone3UserDataDir,
        '/Volumes/Stick/LernApp/portable_data/userdata',
      );
      expect(macZones.isPortable, isTrue);
      expect(macZones.requiresPassphraseUnlock, isTrue);

      final winResolver = AppZonesResolver(
        fileExists: (path) => path == r'E:\LernApp\.portable',
      );
      final winZones = winResolver.resolve(
        platform: AppPlatform.windows,
        executablePath: r'E:\LernApp\lernapp.exe',
        appDataDir: r'C:\Users\alice\AppData\Roaming',
        localAppDataDir: r'C:\Users\alice\AppData\Local',
      );
      expect(winZones.zone1AppDir, r'E:\LernApp');
      expect(winZones.zone2CacheDir, r'E:\LernApp\portable_data\cache');
      expect(winZones.zone3UserDataDir, r'E:\LernApp\portable_data\userdata');
      expect(
        winZones.databasePath,
        r'E:\LernApp\portable_data\userdata\lernapp.db',
      );
      expect(
        winZones.backupsDir,
        r'E:\LernApp\portable_data\userdata\backups',
      );
      expect(winZones.isPortable, isTrue);
      expect(winZones.requiresPassphraseUnlock, isTrue);
    });

    test('preserves external obsidianVaultPath separately from app zones', () {
      const resolver = AppZonesResolver();
      const vaultPath = '/home/alice/Documents/MyObsidianVault';

      final zones = resolver.resolve(
        platform: AppPlatform.linux,
        homeDir: '/home/alice',
        obsidianVaultPath: vaultPath,
        fileExistsOverride: (_) => false,
      );

      expect(zones.obsidianVaultPath, vaultPath);
      expect(zones.zone3UserDataDir, isNot(vaultPath));
      expect(zones.databasePath.startsWith(vaultPath), isFalse);
      expect(zones.backupsDir.startsWith(vaultPath), isFalse);
    });
  });
}
