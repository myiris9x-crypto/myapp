import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' as sq;

import '../core/models.dart';
import '../data/store.dart';
import 'device.dart';

class _Sqflite implements SqlDb {
  _Sqflite(this.db);
  final sq.Database db;

  @override
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]) => db.rawQuery(sql, args);

  @override
  Future<void> write(List<Sql> statements) => db.transaction((t) async {
    for (final (sql, args) in statements) {
      await t.execute(sql, args);
    }
  });
}

class MobileDevice implements Device {
  @override
  Future<SqlDb> openDatabase() async {
    final path = p.join(await sq.getDatabasesPath(), 'nirmaan_khata.db');
    Future<void> upgrade(sq.Database db, int from, int to) async {
      for (var v = from + 1; v <= to; v++) {
        for (final s in migrations[v]!) {
          await db.execute(s);
        }
      }
    }

    return _Sqflite(
      await sq.openDatabase(path, version: schemaVersion, onCreate: (db, v) => upgrade(db, 0, v), onUpgrade: upgrade),
    );
  }

  Future<File> _file(String folder, String name) async {
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, folder));
    await dir.create(recursive: true);
    return File(p.join(dir.path, name));
  }

  @override
  Future<String?> addPhoto({required bool camera}) async {
    final x = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 75,
      requestFullMetadata: false,
    );
    if (x == null) return null;
    final name = '${newId()}.jpg';
    await writePhoto(name, await x.readAsBytes());
    return name;
  }

  Future<Uint8List?> _read(String folder, String name) async {
    final f = await _file(folder, name);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<Uint8List?> readPhoto(String name) => _read('bills', name);

  @override
  Future<void> writePhoto(String name, Uint8List bytes) async =>
      (await _file('bills', name)).writeAsBytes(bytes, flush: true);

  @override
  Future<void> deletePhoto(String name) async {
    final f = await _file('bills', name);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<Uint8List?> readPrivate(String name) => _read('private', name);

  @override
  Future<void> writePrivate(String name, Uint8List bytes) async =>
      (await _file('private', name)).writeAsBytes(bytes, flush: true);

  @override
  Future<Uint8List?> pickFile() async => (await openFile())?.readAsBytes();

  @override
  Future<bool> share(String name, Uint8List bytes, String mime, Rect origin) async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'share'));
    await dir.create(recursive: true);
    final f = File(p.join(dir.path, name));
    await f.writeAsBytes(bytes, flush: true);
    final r = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(f.path, mimeType: mime)],
        sharePositionOrigin: origin,
      ),
    );
    return r.status != ShareResultStatus.dismissed;
  }
}
