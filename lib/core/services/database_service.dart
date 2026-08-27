import 'dart:convert';
import 'dart:developer';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/registration/domain/models/user_profile.dart';

/// خدمة قاعدة البيانات المحلية باستخدام SQLite
/// Local Database Service using SQLite with automatic migration from SharedPreferences
class DatabaseService {
  DatabaseService._internal();
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;

  Database? _database;
  bool _isInitialized = false;

  Future<Database> get database async {
    if (_database != null) return _database!;
    await initialize();
    return _database!;
  }

  /// تهيئة قاعدة البيانات وإنشاء الجداول
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'future_eyes.db');

      _database = await openDatabase(
        path,
        version: 1,
        onCreate: (db, version) async {
          // 1. جدول ملف تعريف المستخدم (يسمح بصف واحد فقط لضمان تماسك البيانات)
          await db.execute('''
            CREATE TABLE user_profile (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              name TEXT NOT NULL,
              emergency_number TEXT NOT NULL
            )
          ''');

          // 2. جدول الوجوه المسجلة والـ Embeddings المكونة من 192 عنصراً
          await db.execute('''
            CREATE TABLE registered_faces (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT UNIQUE NOT NULL,
              embedding TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');

          log('✅ SQLite Tables created successfully.');
        },
      );

      _isInitialized = true;
      log('✅ SQLite Database initialized.');

      // تشغيل عملية الهجرة التلقائية من SharedPreferences إن وجدت بيانات قديمة
      await _migrateFromSharedPreferences();
    } catch (e) {
      log('❌ Failed to initialize SQLite database: $e');
      rethrow;
    }
  }

  /// هجرة البيانات القديمة من SharedPreferences إلى SQLite
  Future<void> _migrateFromSharedPreferences() async {
    try {
      final db = await database;
      final prefs = await SharedPreferences.getInstance();

      // 1. هجرة بيانات المستخدم
      final oldName = prefs.getString('user_name');
      final oldEmergency = prefs.getString('user_emergency_number');

      if (oldName != null && oldEmergency != null) {
        final existingUser = await getUserProfile();
        if (existingUser == null) {
          log('🚚 Migrating user profile from SharedPreferences to SQLite...');
          await saveUserProfile(UserProfile(name: oldName, emergencyNumber: oldEmergency));
          await prefs.remove('user_name');
          await prefs.remove('user_emergency_number');
          log('✅ User profile migrated successfully.');
        }
      }

      // 2. هجرة وجوه التعرف
      final keys = prefs.getKeys();
      final facesToMigrate = <String, String>{};

      for (final key in keys) {
        if (key.startsWith('face_')) {
          final name = key.substring(5);
          final jsonStr = prefs.getString(key);
          if (jsonStr != null) {
            facesToMigrate[name] = jsonStr;
          }
        }
      }

      if (facesToMigrate.isNotEmpty) {
        log('🚚 Migrating ${facesToMigrate.length} faces from SharedPreferences to SQLite...');
        await db.transaction((txn) async {
          for (final entry in facesToMigrate.entries) {
            await txn.insert(
              'registered_faces',
              {
                'name': entry.key,
                'embedding': entry.value,
                'created_at': DateTime.now().toIso8601String(),
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            await prefs.remove('face_${entry.key}');
          }
        });
        log('✅ All faces migrated successfully.');
      }
    } catch (e) {
      log('⚠️ Error during migration from SharedPreferences: $e');
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// عمليات ملف تعريف المستخدم (User Profile)
  /// ─────────────────────────────────────────────────────────────────────────

  /// حفظ أو تحديث ملف التعريف
  Future<void> saveUserProfile(UserProfile user) async {
    try {
      final db = await database;
      await db.insert(
        'user_profile',
        {
          'id': 1,
          'name': user.name,
          'emergency_number': user.emergencyNumber,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      log('✅ User profile saved to SQLite.');
    } catch (e) {
      log('❌ Error saving user profile to SQLite: $e');
      rethrow;
    }
  }

  /// استرجاع ملف التعريف
  Future<UserProfile?> getUserProfile() async {
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'user_profile',
        where: 'id = ?',
        whereArgs: [1],
      );

      if (maps.isNotEmpty) {
        return UserProfile(
          name: maps.first['name'] as String,
          emergencyNumber: maps.first['emergency_number'] as String,
        );
      }
      return null;
    } catch (e) {
      log('❌ Error reading user profile from SQLite: $e');
      return null;
    }
  }

  /// التحقق مما إذا كان الملف موجوداً
  Future<bool> hasUserProfile() async {
    final profile = await getUserProfile();
    return profile != null;
  }

  /// حذف ملف التعريف
  Future<void> deleteUserProfile() async {
    try {
      final db = await database;
      await db.delete(
        'user_profile',
        where: 'id = ?',
        whereArgs: [1],
      );
      log('✅ User profile deleted from SQLite.');
    } catch (e) {
      log('❌ Error deleting user profile: $e');
      rethrow;
    }
  }

  /// ─────────────────────────────────────────────────────────────────────────
  /// عمليات التعرف على الوجوه (Registered Faces)
  /// ─────────────────────────────────────────────────────────────────────────

  /// حفظ بصمة وجه جديدة
  Future<void> saveFace(String name, List<double> embedding) async {
    try {
      final db = await database;
      await db.insert(
        'registered_faces',
        {
          'name': name,
          'embedding': jsonEncode(embedding),
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      log('✅ Face for "$name" saved to SQLite.');
    } catch (e) {
      log('❌ Error saving face to SQLite: $e');
      rethrow;
    }
  }

  /// تحميل جميع الوجوه البصمية
  Future<Map<String, List<double>>> loadFaces() async {
    final Map<String, List<double>> faces = {};
    try {
      final db = await database;
      final List<Map<String, dynamic>> maps = await db.query('registered_faces');

      for (final map in maps) {
        final name = map['name'] as String;
        final jsonStr = map['embedding'] as String;
        try {
          final List<dynamic> list = jsonDecode(jsonStr);
          faces[name] = list.map<double>((e) => (e as num).toDouble()).toList();
        } catch (jsonErr) {
          log('⚠️ Error decoding face embedding for "$name": $jsonErr');
        }
      }
      log('✅ Loaded ${faces.length} faces from SQLite.');
    } catch (e) {
      log('❌ Error loading faces from SQLite: $e');
    }
    return faces;
  }

  /// حذف بصمة وجه باسم معين
  Future<void> deleteFace(String name) async {
    try {
      final db = await database;
      await db.delete(
        'registered_faces',
        where: 'name = ?',
        whereArgs: [name],
      );
      log('✅ Face for "$name" deleted from SQLite.');
    } catch (e) {
      log('❌ Error deleting face "$name" from SQLite: $e');
      rethrow;
    }
  }

  /// تصفير جميع الوجوه
  Future<void> clearAllFaces() async {
    try {
      final db = await database;
      await db.delete('registered_faces');
      log('✅ All registered faces deleted from SQLite.');
    } catch (e) {
      log('❌ Error clearing faces: $e');
      rethrow;
    }
  }
}
