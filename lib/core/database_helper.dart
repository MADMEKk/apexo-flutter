import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:apexo/utils/constants.dart';

/// SQLite Database Helper for Offline Clinic Management
class DatabaseHelper {
  static Database? _database;
  static const String _databaseName = 'apexo_clinic.db';
  static const int _databaseVersion = databaseVersion;

  /// Get database instance
  static Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initialize database
  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), _databaseName);
    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Create database tables
  static Future<void> _onCreate(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE $usersTable (
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL,
        permissions TEXT,
        active INTEGER DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Patients table
    await db.execute('''
      CREATE TABLE $patientsTable (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        birth INTEGER NOT NULL,
        gender INTEGER NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        tags TEXT,
        notes TEXT,
        teeth TEXT,
        archived INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Doctors table
    await db.execute('''
      CREATE TABLE $doctorsTable (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        email TEXT UNIQUE NOT NULL,
        duty_days TEXT,
        locked INTEGER DEFAULT 0,
        archived INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Appointments table
    await db.execute('''
      CREATE TABLE $appointmentsTable (
        id TEXT PRIMARY KEY,
        patient_id TEXT NOT NULL,
        operators_ids TEXT NOT NULL,
        date INTEGER NOT NULL,
        time TEXT NOT NULL,
        price REAL DEFAULT 0,
        paid REAL DEFAULT 0,
        notes TEXT,
        prescriptions TEXT,
        pre_op_notes TEXT,
        post_op_notes TEXT,
        is_done INTEGER DEFAULT 0,
        imgs TEXT,
        archived INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (patient_id) REFERENCES $patientsTable (id)
      )
    ''');

    // Labwork table
    await db.execute('''
      CREATE TABLE $labworkTable (
        id TEXT PRIMARY KEY,
        patient_id TEXT,
        doctor_id TEXT,
        date INTEGER NOT NULL,
        description TEXT,
        delivered INTEGER DEFAULT 0,
        paid INTEGER DEFAULT 0,
        locked INTEGER DEFAULT 0,
        archived INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (patient_id) REFERENCES $patientsTable (id),
        FOREIGN KEY (doctor_id) REFERENCES $doctorsTable (id)
      )
    ''');

    // Expenses table
    await db.execute('''
      CREATE TABLE $expensesTable (
        id TEXT PRIMARY KEY,
        date INTEGER NOT NULL,
        amount REAL NOT NULL,
        description TEXT,
        items TEXT,
        locked INTEGER DEFAULT 0,
        archived INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Settings table
    await db.execute('''
      CREATE TABLE $settingsTable (
        id TEXT PRIMARY KEY,
        key TEXT UNIQUE NOT NULL,
        value TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Create indexes for better performance
    await db.execute('CREATE INDEX idx_patients_archived ON $patientsTable (archived)');
    await db.execute('CREATE INDEX idx_appointments_patient ON $appointmentsTable (patient_id)');
    await db.execute('CREATE INDEX idx_appointments_date ON $appointmentsTable (date)');
    await db.execute('CREATE INDEX idx_appointments_archived ON $appointmentsTable (archived)');
    await db.execute('CREATE INDEX idx_labwork_patient ON $labworkTable (patient_id)');
    await db.execute('CREATE INDEX idx_labwork_doctor ON $labworkTable (doctor_id)');
    await db.execute('CREATE INDEX idx_expenses_date ON $expensesTable (date)');
  }

  /// Handle database upgrades
  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle database schema upgrades here
    if (oldVersion < 2) {
      // Add new columns or tables for version 2
    }
  }

  /// Close database
  static Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  /// Clear all data (for testing/reset)
  static Future<void> clearAllData() async {
    final db = await database;
    await db.delete(patientsTable);
    await db.delete(appointmentsTable);
    await db.delete(doctorsTable);
    await db.delete(labworkTable);
    await db.delete(expensesTable);
    await db.delete(usersTable);
    await db.delete(settingsTable);
  }

  /// Get database version
  static Future<int> getVersion() async {
    final db = await database;
    return await db.getVersion();
  }

  /// Check if database exists
  static Future<bool> databaseExists() async {
    try {
      final db = await database;
      return db.isOpen;
    } catch (e) {
      return false;
    }
  }
}
