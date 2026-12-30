import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/hifz_models.dart';

class DatabaseService {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'sahib_al_quran_v1.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE hifz_plan (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            methodology INTEGER NOT NULL,
            direction INTEGER NOT NULL,
            daily_new_pages REAL NOT NULL,
            near_window INTEGER NOT NULL,
            far_pages_per_day INTEGER NOT NULL,
            far_cycle_days INTEGER NOT NULL,
            active_weekdays TEXT NOT NULL,
            freeze_new INTEGER NOT NULL DEFAULT 0,
            include_prep INTEGER NOT NULL DEFAULT 1,
            include_bedtime INTEGER NOT NULL DEFAULT 1,
            daily_sard_target INTEGER NOT NULL DEFAULT 5,
            start_date TEXT NOT NULL,
            cursor_page INTEGER NOT NULL DEFAULT 1,
            tracks_json TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute('''
          CREATE TABLE page_progress (
            page INTEGER PRIMARY KEY,
            stage INTEGER NOT NULL DEFAULT 0,
            mastery_score REAL NOT NULL DEFAULT 0,
            stability_days REAL NOT NULL DEFAULT 1,
            difficulty REAL NOT NULL DEFAULT 5,
            review_count INTEGER NOT NULL DEFAULT 0,
            sard_count INTEGER NOT NULL DEFAULT 0,
            mistake_count INTEGER NOT NULL DEFAULT 0,
            memorized_at TEXT,
            last_reviewed_at TEXT,
            next_review_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE mistakes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            ayah_gid INTEGER NOT NULL,
            page INTEGER NOT NULL,
            word_index INTEGER NOT NULL,
            word_text TEXT NOT NULL,
            type INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            occurrences INTEGER NOT NULL DEFAULT 1,
            resolved INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE page_notes (
            page INTEGER PRIMARY KEY,
            mental_link TEXT NOT NULL DEFAULT '',
            bridge_note TEXT NOT NULL DEFAULT '',
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE daily_logs (
            date_key TEXT PRIMARY KEY,
            completed_tasks TEXT NOT NULL DEFAULT '',
            minutes_studied INTEGER NOT NULL DEFAULT 0,
            pages_reviewed INTEGER NOT NULL DEFAULT 0,
            new_pages_done INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE bookmarks (
            page INTEGER PRIMARY KEY,
            label TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  // --- Hifz Plan ---
  Future<HifzPlan> loadPlan() async {
    final db = await database;
    final rows = await db.query('hifz_plan', where: 'id = ?', whereArgs: [1]);
    if (rows.isEmpty) {
      final def = HifzPlan.defaultPlan();
      await savePlan(def);
      return def;
    }
    final row = rows.first;
    List<HifzTrack>? tracks;
    final rawTracks = row['tracks_json'] as String?;
    if (rawTracks != null && rawTracks.isNotEmpty) {
      try {
        final list = json.decode(rawTracks) as List<dynamic>;
        if (list.isNotEmpty) {
          tracks = list.map((e) => HifzTrack.fromJson(e as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
    }
    return HifzPlan.fromMap(row, parsedTracks: tracks);
  }

  Future<void> savePlan(HifzPlan plan) async {
    final db = await database;
    final map = plan.toMap();
    map['tracks_json'] = json.encode(plan.tracks.map((t) => t.toJson()).toList());
    await db.insert('hifz_plan', map, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- 604 Page Progress ---
  Future<Map<int, PageProgress>> loadAllPageProgress() async {
    final db = await database;
    final rows = await db.query('page_progress');
    final map = <int, PageProgress>{};
    for (final r in rows) {
      final p = PageProgress.fromMap(r);
      map[p.page] = p;
    }
    return map;
  }

  Future<void> upsertPageProgress(PageProgress progress) async {
    final db = await database;
    await db.insert(
      'page_progress',
      progress.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertBatchPageProgress(List<PageProgress> items) async {
    final db = await database;
    final batch = db.batch();
    for (final item in items) {
      batch.insert('page_progress', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  // --- Word-Level Mistake Bank ---
  Future<List<MistakeEntry>> loadMistakes({bool includeResolved = false}) async {
    final db = await database;
    final rows = await db.query(
      'mistakes',
      where: includeResolved ? null : 'resolved = 0',
      orderBy: 'occurrences DESC, updated_at DESC',
    );
    return rows.map(MistakeEntry.fromMap).toList();
  }

  Future<void> logMistake({
    required int globalAyahId,
    required int page,
    required int wordIndex,
    required String wordText,
    required MistakeType type,
    String note = '',
  }) async {
    final db = await database;
    final existing = await db.query(
      'mistakes',
      where: 'ayah_gid = ? AND word_index = ? AND resolved = 0',
      whereArgs: [globalAyahId, wordIndex],
    );
    if (existing.isNotEmpty) {
      final row = existing.first;
      await db.update(
        'mistakes',
        {
          'occurrences': (row['occurrences'] as int? ?? 1) + 1,
          'type': type.index,
          if (note.isNotEmpty) 'note': note,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    } else {
      await db.insert('mistakes', MistakeEntry(
        globalAyahId: globalAyahId,
        page: page,
        wordIndex: wordIndex,
        wordText: wordText,
        type: type,
        note: note,
        updatedAt: DateTime.now(),
      ).toMap());
    }
  }

  Future<void> resolveMistake(int id) async {
    final db = await database;
    await db.update(
      'mistakes',
      {'resolved': 1, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Personal Page Visual Anchor & Bridge Notes ---
  Future<Map<int, PageAnchorNote>> loadAllPageNotes() async {
    final db = await database;
    final rows = await db.query('page_notes');
    return {
      for (final r in rows) (r['page'] as int): PageAnchorNote.fromMap(r),
    };
  }

  Future<void> savePageNote(PageAnchorNote note) async {
    final db = await database;
    await db.insert('page_notes', note.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- Daily Logs & Streak ---
  Future<Map<String, DailyCompletionRecord>> loadDailyLogs() async {
    final db = await database;
    final rows = await db.query('daily_logs', orderBy: 'date_key DESC');
    return {
      for (final r in rows) (r['date_key'] as String): DailyCompletionRecord.fromMap(r),
    };
  }

  Future<void> saveDailyLog(DailyCompletionRecord log) async {
    final db = await database;
    await db.insert('daily_logs', log.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- Bookmarks ---
  Future<Set<int>> loadBookmarks() async {
    final db = await database;
    final rows = await db.query('bookmarks');
    return rows.map((r) => r['page'] as int).toSet();
  }

  Future<void> toggleBookmark(int page, String label) async {
    final db = await database;
    final exists = await db.query('bookmarks', where: 'page = ?', whereArgs: [page]);
    if (exists.isNotEmpty) {
      await db.delete('bookmarks', where: 'page = ?', whereArgs: [page]);
    } else {
      await db.insert('bookmarks', {
        'page': page,
        'label': label,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  // --- Full JSON Export / Import Backup ---
  Future<String> exportFullBackupJson() async {
    final plan = await loadPlan();
    final pages = await loadAllPageProgress();
    final mistakes = await loadMistakes(includeResolved: true);
    final notes = await loadAllPageNotes();
    final logs = await loadDailyLogs();
    final bookmarks = await loadBookmarks();

    final payload = {
      'app': 'sahib_al_quran',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'plan': plan.toMap(),
      'pages': pages.values.map((e) => e.toMap()).toList(),
      'mistakes': mistakes.map((e) => e.toMap()).toList(),
      'notes': notes.values.map((e) => e.toMap()).toList(),
      'logs': logs.values.map((e) => e.toMap()).toList(),
      'bookmarks': bookmarks.toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> importFullBackupJson(String jsonStr) async {
    final decoded = json.decode(jsonStr) as Map<String, dynamic>;
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('hifz_plan');
      await txn.delete('page_progress');
      await txn.delete('mistakes');
      await txn.delete('page_notes');
      await txn.delete('daily_logs');
      await txn.delete('bookmarks');

      if (decoded['plan'] is Map<String, dynamic>) {
        final planMap = Map<String, dynamic>.from(decoded['plan'] as Map);
        if (planMap['tracks_json'] is List) {
          planMap['tracks_json'] = json.encode(planMap['tracks_json']);
        }
        await txn.insert('hifz_plan', planMap);
      }
      for (final p in (decoded['pages'] as List<dynamic>? ?? const [])) {
        await txn.insert('page_progress', Map<String, dynamic>.from(p as Map));
      }
      for (final m in (decoded['mistakes'] as List<dynamic>? ?? const [])) {
        final mm = Map<String, dynamic>.from(m as Map);
        mm.remove('id');
        await txn.insert('mistakes', mm);
      }
      for (final n in (decoded['notes'] as List<dynamic>? ?? const [])) {
        await txn.insert('page_notes', Map<String, dynamic>.from(n as Map));
      }
      for (final l in (decoded['logs'] as List<dynamic>? ?? const [])) {
        await txn.insert('daily_logs', Map<String, dynamic>.from(l as Map));
      }
      for (final b in (decoded['bookmarks'] as List<dynamic>? ?? const [])) {
        await txn.insert('bookmarks', {
          'page': (b as num).toInt(),
          'label': '',
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });
  }
}
