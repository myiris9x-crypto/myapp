import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/models.dart';
import '../device/device.dart';
import 'store.dart';

class BackupError implements Exception {
  const BackupError(this.message);
  final String message;
}

class BackupFile {
  BackupFile(this.projects, this.entries, this.photos, this.createdAt);
  final List<Project> projects;
  final List<Entry> entries;
  final Map<String, Uint8List> photos;
  final DateTime createdAt;
}

const _app = 'nirmaan-khata';
final _photoName = RegExp(r'^[0-9a-zA-Z_-]+\.jpg$');

/// One .zip holding every project, every entry and all bill photos.
Future<Uint8List> createBackup(Store store, Device device) async {
  final projects = await store.projects(), entries = await store.entries();
  final zip = Archive()
    ..addFile(
      ArchiveFile.bytes(
        'data.json',
        utf8.encode(
          jsonEncode({
            'app': _app,
            'version': schemaVersion,
            'created_at': DateTime.now().toIso8601String(),
            'projects': [for (final p in projects) p.toRow()],
            'entries': [for (final e in entries) e.toRow()],
          }),
        ),
      ),
    );
  for (final e in entries.where((e) => e.photo.isNotEmpty)) {
    final b = await device.readPhoto(e.photo);
    if (b != null) zip.addFile(ArchiveFile.bytes('photos/${e.photo}', b));
  }
  return ZipEncoder().encodeBytes(zip);
}

/// Checks the whole file before anything on the phone is touched.
BackupFile readBackup(Uint8List bytes) {
  try {
    final zip = ZipDecoder().decodeBytes(bytes);
    final j = jsonDecode(utf8.decode(zip.findFile('data.json')!.content)) as Map<String, Object?>;
    if (j['app'] != _app) throw const FormatException();
    if ((j['version'] as int) > schemaVersion) {
      throw const BackupError('This backup was made by a newer version of the app. Update the app, then restore.');
    }
    List<Map<String, Object?>> rows(String k) => (j[k] as List).cast<Map<String, Object?>>();
    final projects = [for (final r in rows('projects')) Project.fromRow(r)];
    final entries = [for (final r in rows('entries')) Entry.fromRow(r)];
    final ids = {for (final p in projects) p.id};
    if (projects.isEmpty || entries.any((e) => !ids.contains(e.projectId))) throw const FormatException();
    return BackupFile(projects, entries, {
      for (final f in zip.files)
        if (f.isFile && f.name.startsWith('photos/') && _photoName.hasMatch(f.name.substring(7)))
          f.name.substring(7): f.content,
    }, DateTime.parse(j['created_at'] as String));
  } on BackupError {
    rethrow;
  } catch (_) {
    throw const BackupError('This is not a Nirmaan Khata backup, or the file is damaged. Nothing was changed.');
  }
}

/// [replace] swaps everything on the phone for the backup. Otherwise the two
/// are combined, and the most recently edited copy of each record is kept.
Future<void> restoreBackup(Store store, Device device, BackupFile b, {required bool replace}) async {
  for (final p in b.photos.entries) {
    await device.writePhoto(p.key, p.value);
  }
  final newerP = <String, int>{}, newerE = <String, int>{};
  if (!replace) {
    for (final p in await store.projects()) {
      newerP[p.id] = p.updated;
    }
    for (final e in await store.entries()) {
      newerE[e.id] = e.updated;
    }
  }
  await store.db.write([
    if (replace) ...[('DELETE FROM entries', []), ('DELETE FROM projects', [])],
    for (final p in b.projects)
      if ((newerP[p.id] ?? -1) < p.updated) Store.upsert('projects', p.toRow()),
    for (final e in b.entries)
      if ((newerE[e.id] ?? -1) < e.updated) Store.upsert('entries', e.toRow()),
  ]);
}
