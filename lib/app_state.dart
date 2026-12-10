import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'core/catalog.dart';
import 'core/calc.dart';
import 'core/dates.dart';
import 'core/models.dart';
import 'data/backup.dart';
import 'data/store.dart';
import 'device/device.dart';

const _undoFile = 'before_restore.zip';

class AppState extends ChangeNotifier {
  AppState(this.device);
  final Device device;
  late Store store;

  List<Project> projects = [];
  List<Entry> entries = [];
  Map<String, String> settings = {};
  bool canUndoRestore = false;

  Project? get projectOrNull => projects.where((p) => p.id == settings['project']).firstOrNull ?? projects.firstOrNull;
  Project get project => projectOrNull!;
  Totals get totals => Totals(entries);
  ThemeMode get themeMode => ThemeMode.values.asNameMap()[settings['theme']] ?? ThemeMode.system;

  Iterable<Entry> of(Kind k) => entries.where((e) => e.kind == k);
  Iterable<Entry> inSpan(Span s) => entries.where((e) => s.has(e.date));

  Future<void> start() async {
    store = Store(await device.openDatabase());
    canUndoRestore = await device.readPrivate(_undoFile) != null;
    await reload();
  }

  Future<void> reload() async {
    settings = await store.settings();
    projects = await store.projects();
    final p = projectOrNull;
    entries = p == null ? [] : await store.entries(p.id);
    notifyListeners();
  }

  Future<void> _set(String k, String v) async {
    await store.setSetting(k, v);
    settings[k] = v;
  }

  Future<void> setTheme(ThemeMode m) async {
    await _set('theme', m.name);
    notifyListeners();
  }

  Future<void> switchTo(String projectId) async {
    await _set('project', projectId);
    await reload();
  }

  Future<void> saveProject(Project p, {bool open = false}) async {
    await store.saveProject(p);
    if (open) await _set('project', p.id);
    await reload();
  }

  Future<void> deleteProject(Project p) async {
    final photos = [
      for (final e in await store.entries(p.id))
        if (e.photo.isNotEmpty) e.photo,
    ];
    await store.deleteProject(p.id);
    for (final f in photos) {
      await device.deletePhoto(f);
    }
    await reload();
  }

  Future<void> saveEntry(Entry e) async {
    final old = entries.where((x) => x.id == e.id).firstOrNull;
    await store.saveEntry(e);
    if (old != null && old.photo.isNotEmpty && old.photo != e.photo) await device.deletePhoto(old.photo);
    await reload();
  }

  Future<void> deleteEntry(Entry e) async {
    await store.deleteEntry(e.id);
    if (e.photo.isNotEmpty) await device.deletePhoto(e.photo);
    await reload();
  }

  int get todayTotal => Totals(inSpan(Span.day(today()))).grand;
  bool get overDailyLimit => project.dailyLimit > 0 && todayTotal > project.dailyLimit;

  DateTime? get lastBackup => DateTime.tryParse(settings['last_backup'] ?? '');

  /// Nudge after 10 entries if there has been no backup for two weeks.
  bool get backupDue =>
      entries.length >= 10 && (lastBackup == null || DateTime.now().difference(lastBackup!).inDays >= 14);

  Future<bool> backup(Rect origin) async {
    final bytes = await createBackup(store, device);
    final ok = await device.share('NirmaanKhata_Backup_${dateKey(today())}.zip', bytes, 'application/zip', origin);
    if (ok) {
      await _set('last_backup', DateTime.now().toIso8601String());
      notifyListeners();
    }
    return ok;
  }

  Future<void> restore(BackupFile b, {required bool replace}) async {
    // Keep a copy of what is on the phone now, so a restore can be undone.
    if (projects.isNotEmpty) {
      await device.writePrivate(_undoFile, await createBackup(store, device));
      canUndoRestore = true;
    }
    await restoreBackup(store, device, b, replace: replace);
    await reload();
  }

  Future<void> undoRestore() async {
    final Uint8List? bytes = await device.readPrivate(_undoFile);
    if (bytes != null) await restore(readBackup(bytes), replace: true);
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext c) => c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
