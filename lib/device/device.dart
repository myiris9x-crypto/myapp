import 'dart:typed_data';
import 'dart:ui';

import '../data/store.dart';

/// Things only the phone can do: files, camera and sharing.
abstract class Device {
  Future<SqlDb> openDatabase();

  /// Takes or picks a bill photo, stores it in the app and returns its file name.
  Future<String?> addPhoto({required bool camera});
  Future<Uint8List?> readPhoto(String name);
  Future<void> writePhoto(String name, Uint8List bytes);
  Future<void> deletePhoto(String name);

  /// Private files kept by the app itself.
  Future<Uint8List?> readPrivate(String name);
  Future<void> writePrivate(String name, Uint8List bytes);

  Future<Uint8List?> pickFile();

  /// Opens the phone's share sheet. Returns false if the user closed it.
  Future<bool> share(String name, Uint8List bytes, String mime, Rect origin);
}
