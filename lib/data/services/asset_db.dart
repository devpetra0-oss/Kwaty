import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// A read-only SQLite database shipped in assets/db/. On first use it is
/// copied to the app's databases folder (once per [version]) and opened
/// read-only.
class AssetDb {
  AssetDb(this.name, this.version);

  /// File name inside assets/db/, without ".db" (e.g. "bible").
  final String name;

  /// Bump when the asset changes so devices replace their copy.
  final int version;

  /// Tests: use sqflite_common_ffi and open the asset files in place.
  static DatabaseFactory? factoryOverride;
  static String? assetDirOverride;

  Future<Database>? _db;

  Future<Database> get db => _db ??= _open().catchError((Object e) {
    _db = null; // allow a retry
    throw e;
  });

  Future<Database> _open() async {
    final factory = factoryOverride ?? databaseFactory;
    final options = OpenDatabaseOptions(readOnly: true, singleInstance: true);
    final dirOverride = assetDirOverride;
    if (dirOverride != null) {
      return factory.openDatabase(
        p.join(dirOverride, '$name.db'),
        options: options,
      );
    }
    final dir = await factory.getDatabasesPath();
    final path = p.join(dir, '${name}_v$version.db');
    if (!File(path).existsSync()) {
      await Directory(dir).create(recursive: true);
      final data = await rootBundle.load('assets/db/$name.db');
      final tmp = '$path.tmp';
      await File(tmp).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await File(tmp).rename(path);
      // Remove copies from older app versions.
      for (final f in Directory(dir).listSync()) {
        final base = p.basename(f.path);
        if (base.startsWith('${name}_v') && f.path != path) {
          try {
            f.deleteSync();
          } catch (_) {}
        }
      }
    }
    return factory.openDatabase(path, options: options);
  }
}
