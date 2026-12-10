import '../core/models.dart';

typedef Sql = (String, List<Object?>);

/// The small part of SQLite the app needs. The phone version uses sqflite.
abstract class SqlDb {
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]);

  /// Runs everything or nothing.
  Future<void> write(List<Sql> statements);
}

const schemaVersion = 1;

/// Changes to the database, by version. Future updates only ever ADD to this
/// list, so existing records are kept when the app is updated.
const Map<int, List<String>> migrations = {
  1: [
    'CREATE TABLE projects (id TEXT PRIMARY KEY, name TEXT NOT NULL, budget INTEGER NOT NULL, '
        'daily_limit INTEGER NOT NULL, created INTEGER NOT NULL, updated INTEGER NOT NULL)',
    'CREATE TABLE entries (id TEXT PRIMARY KEY, project_id TEXT NOT NULL, kind TEXT NOT NULL, '
        'category TEXT NOT NULL, name TEXT NOT NULL, qty INTEGER NOT NULL, unit TEXT NOT NULL, '
        'rate INTEGER NOT NULL, workers INTEGER NOT NULL, total INTEGER NOT NULL, payments TEXT NOT NULL, '
        'date TEXT NOT NULL, party TEXT NOT NULL, notes TEXT NOT NULL, photo TEXT NOT NULL, '
        'created INTEGER NOT NULL, updated INTEGER NOT NULL)',
    'CREATE INDEX entries_by_project ON entries (project_id, date)',
    'CREATE TABLE settings (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
  ],
};

class Store {
  Store(this.db);
  final SqlDb db;

  static Sql upsert(String table, Map<String, Object?> row) => (
    'INSERT OR REPLACE INTO $table (${row.keys.join(', ')}) VALUES (${List.filled(row.length, '?').join(', ')})',
    row.values.toList(),
  );

  Future<List<Project>> projects() async => [
    for (final r in await db.query('SELECT * FROM projects ORDER BY created')) Project.fromRow(r),
  ];

  Future<List<Entry>> entries([String? projectId]) async => [
    for (final r
        in projectId == null
            ? await db.query('SELECT * FROM entries')
            : await db.query('SELECT * FROM entries WHERE project_id = ? ORDER BY date DESC, created DESC', [
                projectId,
              ]))
      Entry.fromRow(r),
  ];

  Future<void> saveProject(Project p) => db.write([upsert('projects', p.toRow())]);

  Future<void> deleteProject(String id) => db.write([
    ('DELETE FROM entries WHERE project_id = ?', [id]),
    ('DELETE FROM projects WHERE id = ?', [id]),
  ]);

  Future<void> saveEntry(Entry e) => db.write([upsert('entries', e.toRow())]);
  Future<void> deleteEntry(String id) => db.write([
    ('DELETE FROM entries WHERE id = ?', [id]),
  ]);

  Future<Map<String, String>> settings() async => {
    for (final r in await db.query('SELECT * FROM settings')) r['k'] as String: r['v'] as String,
  };

  Future<void> setSetting(String k, String v) => db.write([
    upsert('settings', {'k': k, 'v': v}),
  ]);
}
