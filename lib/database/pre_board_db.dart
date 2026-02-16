import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class ExamDatabase {
  static Database? _db;

  // Get the database (singleton)
  static Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _init();
    return _db!;
  }

  // Initialize the database
  static Future<Database> _init() async {
    final path = join(await getDatabasesPath(), 'exam.db');

    return openDatabase(
      path,
      version: 2,
      onCreate: (db, _) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Drop old tables and recreate to ensure correct schema
        await db.execute('DROP TABLE IF EXISTS course_scores');
        await db.execute('DROP TABLE IF EXISTS exam_sessions');
        await _createTables(db);
      },
    );
  }

  // Create tables
  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE exam_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        taken_at TEXT,
        total_correct INTEGER,
        total_questions INTEGER,
        percentage REAL,
        duration_seconds INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE course_scores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exam_session_id INTEGER,
        course_code TEXT,
        correct INTEGER,
        total INTEGER,
        percentage REAL
      )
    ''');
  }

  // Insert an exam session
  static Future<int> insertExamSession(
    int correct,
    int total,
    int durationSeconds,
  ) async {
    final database = await db;

    return database.insert('exam_sessions', {
      'taken_at': DateTime.now().toIso8601String(),
      'total_correct': correct,
      'total_questions': total,
      'percentage': total == 0 ? 0 : (correct / total) * 100,
      'duration_seconds': durationSeconds,
    });
  }

  // Insert score for a specific course in the exam session
  static Future<void> insertCourseScore(
    int examId,
    String course,
    int correct,
    int total,
  ) async {
    final database = await db;

    await database.insert('course_scores', {
      'exam_session_id': examId,
      'course_code': course,
      'correct': correct,
      'total': total,
      'percentage': total == 0 ? 0 : (correct / total) * 100,
    });
  }

  // Get average scores per course
  static Future<List<Map<String, dynamic>>> getCourseAverages() async {
    final database = await db;

    return database.rawQuery('''
      SELECT 
        course_code,
        AVG(percentage) AS average
      FROM course_scores
      GROUP BY course_code
    ''');
  }

  // Get the last 4 exam sessions
  static Future<List<Map<String, dynamic>>> getLastFourExamSessions() async {
    final database = await db;

    return await database.query(
      'exam_sessions',
      orderBy: 'taken_at DESC',
      limit: 4,
    );
  }
}
