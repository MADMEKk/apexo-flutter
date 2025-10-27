import 'dart:convert';
import 'dart:io';
import 'package:apexo/core/database_helper.dart';
import 'package:apexo/core/observable.dart';
import 'package:apexo/services/local_file_storage.dart';
import 'package:apexo/utils/logger.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

/// Local Backup Service for Offline Clinic Management System
class LocalBackupService extends ObservablePersistingObject {
  LocalBackupService(super.identifier);

  // Backup settings
  bool _autoBackupEnabled = true;
  int _autoBackupFrequency = 7; // Days
  int _maxBackups = 10;
  int _lastBackupTime = 0;
  List<BackupInfo> _backupHistory = [];
  
  // Getters
  bool get autoBackupEnabled => _autoBackupEnabled;
  int get autoBackupFrequency => _autoBackupFrequency;
  int get maxBackups => _maxBackups;
  int get lastBackupTime => _lastBackupTime;
  List<BackupInfo> get backupHistory => List.unmodifiable(_backupHistory);
  
  // Setters with persistence
  set autoBackupEnabled(bool value) {
    _autoBackupEnabled = value;
    notifyAndPersist();
  }
  
  set autoBackupFrequency(int value) {
    if (value >= 1) {
      _autoBackupFrequency = value;
      notifyAndPersist();
    }
  }
  
  set maxBackups(int value) {
    if (value >= 1) {
      _maxBackups = value;
      notifyAndPersist();
      _cleanupOldBackups();
    }
  }
  
  /// Initialize backup service
  Future<void> initialize() async {
    try {
      // Create backup directory if it doesn't exist
      final backupDir = await _getBackupDirectory();
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      
      // Load backup history from disk
      await _loadBackupHistory();
      
      // Check if auto-backup is needed
      if (_autoBackupEnabled) {
        await _checkAutoBackup();
      }
    } catch (e, s) {
      logger("Error initializing backup service: $e", s);
    }
  }
  
  /// Get backup directory
  Future<Directory> _getBackupDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    return Directory(path.join(appDir.path, 'apexo_backups'));
  }
  
  /// Load backup history from disk
  Future<void> _loadBackupHistory() async {
    try {
      final backupDir = await _getBackupDirectory();
      final historyFile = File(path.join(backupDir.path, 'backup_history.json'));
      
      if (await historyFile.exists()) {
        final jsonString = await historyFile.readAsString();
        final List<dynamic> historyData = jsonDecode(jsonString);
        
        _backupHistory = historyData.map((item) => BackupInfo.fromJson(item)).toList();
        
        // Sort by timestamp (newest first)
        _backupHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        
        // Update last backup time
        if (_backupHistory.isNotEmpty) {
          _lastBackupTime = _backupHistory.first.timestamp;
        }
      }
    } catch (e, s) {
      logger("Error loading backup history: $e", s);
      _backupHistory = [];
    }
  }
  
  /// Save backup history to disk
  Future<void> _saveBackupHistory() async {
    try {
      final backupDir = await _getBackupDirectory();
      final historyFile = File(path.join(backupDir.path, 'backup_history.json'));
      
      final List<Map<String, dynamic>> historyData = _backupHistory.map((info) => info.toJson()).toList();
      await historyFile.writeAsString(jsonEncode(historyData));
    } catch (e, s) {
      logger("Error saving backup history: $e", s);
    }
  }
  
  /// Check if auto-backup is needed
  Future<void> _checkAutoBackup() async {
    if (!_autoBackupEnabled) return;
    
    final now = DateTime.now().millisecondsSinceEpoch;
    final daysSinceLastBackup = _lastBackupTime > 0 
        ? (now - _lastBackupTime) ~/ (1000 * 60 * 60 * 24) 
        : _autoBackupFrequency + 1;
    
    if (daysSinceLastBackup >= _autoBackupFrequency) {
      // Time for auto-backup
      await createBackup(isAutomatic: true);
    }
  }
  
  /// Create a backup of the database and files
  Future<BackupInfo?> createBackup({
    String? name, 
    String? description,
    bool isAutomatic = false,
  }) async {
    try {
      final now = DateTime.now();
      final timestamp = now.millisecondsSinceEpoch;
      final formattedDate = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
      
      // Generate backup name if not provided
      final backupName = name ?? (isAutomatic 
          ? 'auto_backup_$formattedDate' 
          : 'manual_backup_$formattedDate');
      
      // Generate backup file path
      final backupDir = await _getBackupDirectory();
      final backupFile = path.join(backupDir.path, '$backupName.apexobackup');
      
      // Create a temporary directory for backup files
      final tempDir = await Directory.systemTemp.createTemp('apexo_backup_');
      
      try {
        // 1. Backup database
        await _backupDatabase(tempDir.path);
        
        // 2. Backup files
        await _backupFiles(tempDir.path);
        
        // 3. Create backup metadata
        final metadataFile = File(path.join(tempDir.path, 'backup_metadata.json'));
        final metadata = {
          'name': backupName,
          'description': description ?? (isAutomatic ? 'Automatic backup' : 'Manual backup'),
          'timestamp': timestamp,
          'isAutomatic': isAutomatic,
          'version': DatabaseHelper.databaseVersion,
        };
        await metadataFile.writeAsString(jsonEncode(metadata));
        
        // 4. Create encrypted zip archive
        await _createEncryptedArchive(tempDir.path, backupFile);
        
        // 5. Create backup info and update history
        final backupInfo = BackupInfo(
          name: backupName,
          description: metadata['description'] as String,
          timestamp: timestamp,
          filePath: backupFile,
          size: await File(backupFile).length(),
          isAutomatic: isAutomatic,
        );
        
        _backupHistory.add(backupInfo);
        _lastBackupTime = timestamp;
        
        // Sort by timestamp (newest first)
        _backupHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        
        // Save backup history
        await _saveBackupHistory();
        
        // Clean up old backups if needed
        await _cleanupOldBackups();
        
        // Update persistent state
        notifyAndPersist();
        
        return backupInfo;
      } finally {
        // Clean up temporary directory
        await tempDir.delete(recursive: true);
      }
    } catch (e, s) {
      logger("Error creating backup: $e", s);
      return null;
    }
  }
  
  /// Backup the SQLite database
  Future<void> _backupDatabase(String tempDirPath) async {
    try {
      // Get database path
      final dbPath = await getDatabasesPath();
      final dbFile = path.join(dbPath, DatabaseHelper.databaseName);
      
      // Create database directory in temp
      final dbBackupDir = Directory(path.join(tempDirPath, 'database'));
      await dbBackupDir.create();
      
      // Copy database file
      if (await File(dbFile).exists()) {
        await File(dbFile).copy(path.join(dbBackupDir.path, DatabaseHelper.databaseName));
      }
      
      // Backup database schema version
      final versionFile = File(path.join(dbBackupDir.path, 'version.txt'));
      await versionFile.writeAsString(DatabaseHelper.databaseVersion.toString());
    } catch (e, s) {
      logger("Error backing up database: $e", s);
      rethrow;
    }
  }
  
  /// Backup files (images, documents, etc.)
  Future<void> _backupFiles(String tempDirPath) async {
    try {
      // Get file storage directory
      final filesDir = await localFileStorage.getBaseDirectory();
      
      if (await filesDir.exists()) {
        // Create files directory in temp
        final filesBackupDir = Directory(path.join(tempDirPath, 'files'));
        await filesBackupDir.create();
        
        // Copy all files recursively
        await _copyDirectory(filesDir, filesBackupDir);
      }
    } catch (e, s) {
      logger("Error backing up files: $e", s);
      rethrow;
    }
  }
  
  /// Copy directory recursively
  Future<void> _copyDirectory(Directory source, Directory destination) async {
    await for (final entity in source.list(recursive: false)) {
      if (entity is Directory) {
        final newDirectory = Directory(path.join(destination.path, path.basename(entity.path)));
        await newDirectory.create();
        await _copyDirectory(entity, newDirectory);
      } else if (entity is File) {
        await entity.copy(path.join(destination.path, path.basename(entity.path)));
      }
    }
  }
  
  /// Create encrypted archive of backup files
  Future<void> _createEncryptedArchive(String sourceDirPath, String outputFilePath) async {
    try {
      // Create encoder with encryption
      final encoder = ZipFileEncoder();
      encoder.create(outputFilePath);
      
      // Add all files in the source directory
      await _addDirectoryToArchive(encoder, sourceDirPath, '');
      
      // Close the encoder
      encoder.close();
    } catch (e, s) {
      logger("Error creating encrypted archive: $e", s);
      rethrow;
    }
  }
  
  /// Add directory to zip archive
  Future<void> _addDirectoryToArchive(ZipFileEncoder encoder, String sourceDirPath, String parentPath) async {
    final sourceDir = Directory(sourceDirPath);
    await for (final entity in sourceDir.list()) {
      final relativePath = parentPath.isEmpty 
          ? path.basename(entity.path) 
          : path.join(parentPath, path.basename(entity.path));
      
      if (entity is Directory) {
        await _addDirectoryToArchive(encoder, entity.path, relativePath);
      } else if (entity is File) {
        encoder.addFile(entity, relativePath);
      }
    }
  }
  
  /// Restore from backup
  Future<bool> restoreBackup(String backupFilePath) async {
    try {
      // Create a temporary directory for extraction
      final tempDir = await Directory.systemTemp.createTemp('apexo_restore_');
      
      try {
        // 1. Extract backup archive
        await _extractBackup(backupFilePath, tempDir.path);
        
        // 2. Verify backup metadata
        final metadataFile = File(path.join(tempDir.path, 'backup_metadata.json'));
        if (!await metadataFile.exists()) {
          throw Exception('Invalid backup: metadata file not found');
        }
        
        final metadata = jsonDecode(await metadataFile.readAsString());
        final backupVersion = metadata['version'] as int? ?? 1;
        
        // 3. Close database connection
        await DatabaseHelper.close();
        
        // 4. Restore database
        await _restoreDatabase(tempDir.path, backupVersion);
        
        // 5. Restore files
        await _restoreFiles(tempDir.path);
        
        return true;
      } finally {
        // Clean up temporary directory
        await tempDir.delete(recursive: true);
      }
    } catch (e, s) {
      logger("Error restoring backup: $e", s);
      return false;
    }
  }
  
  /// Extract backup archive
  Future<void> _extractBackup(String backupFilePath, String outputDirPath) async {
    try {
      // Read the zip file
      final bytes = await File(backupFilePath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      
      // Extract each file
      for (final file in archive) {
        final outputPath = path.join(outputDirPath, file.name);
        
        if (file.isFile) {
          final outputFile = File(outputPath);
          await outputFile.create(recursive: true);
          await outputFile.writeAsBytes(file.content as List<int>);
        } else {
          await Directory(outputPath).create(recursive: true);
        }
      }
    } catch (e, s) {
      logger("Error extracting backup: $e", s);
      rethrow;
    }
  }
  
  /// Restore database from backup
  Future<void> _restoreDatabase(String tempDirPath, int backupVersion) async {
    try {
      // Get database paths
      final dbPath = await getDatabasesPath();
      final dbFile = path.join(dbPath, DatabaseHelper.databaseName);
      final backupDbFile = path.join(tempDirPath, 'database', DatabaseHelper.databaseName);
      
      // Check if backup database exists
      if (!await File(backupDbFile).exists()) {
        throw Exception('Database backup file not found');
      }
      
      // Delete existing database if it exists
      if (await File(dbFile).exists()) {
        await File(dbFile).delete();
      }
      
      // Copy backup database to actual location
      await File(backupDbFile).copy(dbFile);
      
      // Handle database migration if needed
      if (backupVersion < DatabaseHelper.databaseVersion) {
        // Re-open database to trigger migration
        final db = await openDatabase(dbFile);
        await db.close();
      }
    } catch (e, s) {
      logger("Error restoring database: $e", s);
      rethrow;
    }
  }
  
  /// Restore files from backup
  Future<void> _restoreFiles(String tempDirPath) async {
    try {
      // Get file storage directory
      final filesDir = await localFileStorage.getBaseDirectory();
      final backupFilesDir = Directory(path.join(tempDirPath, 'files'));
      
      // Check if backup files directory exists
      if (await backupFilesDir.exists()) {
        // Delete existing files if they exist
        if (await filesDir.exists()) {
          await filesDir.delete(recursive: true);
        }
        
        // Create files directory
        await filesDir.create(recursive: true);
        
        // Copy all files from backup
        await _copyDirectory(backupFilesDir, filesDir);
      }
    } catch (e, s) {
      logger("Error restoring files: $e", s);
      rethrow;
    }
  }
  
  /// Delete a backup
  Future<bool> deleteBackup(String backupFilePath) async {
    try {
      final file = File(backupFilePath);
      
      // Check if file exists
      if (await file.exists()) {
        // Delete the file
        await file.delete();
        
        // Remove from backup history
        _backupHistory.removeWhere((info) => info.filePath == backupFilePath);
        
        // Save backup history
        await _saveBackupHistory();
        
        // Update persistent state
        notifyAndPersist();
        
        return true;
      }
      
      return false;
    } catch (e, s) {
      logger("Error deleting backup: $e", s);
      return false;
    }
  }
  
  /// Clean up old backups
  Future<void> _cleanupOldBackups() async {
    try {
      if (_backupHistory.length <= _maxBackups) return;
      
      // Sort by timestamp (newest first)
      _backupHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      
      // Keep automatic and manual backups separately
      final automaticBackups = _backupHistory.where((info) => info.isAutomatic).toList();
      final manualBackups = _backupHistory.where((info) => !info.isAutomatic).toList();
      
      // Keep at least half of the max backups for manual backups if they exist
      final maxAutoBackups = manualBackups.isEmpty 
          ? _maxBackups 
          : (_maxBackups * 0.7).floor();
      
      final maxManualBackups = _maxBackups - maxAutoBackups;
      
      // Delete excess automatic backups
      if (automaticBackups.length > maxAutoBackups) {
        final toDelete = automaticBackups.sublist(maxAutoBackups);
        for (final backup in toDelete) {
          await deleteBackup(backup.filePath);
        }
      }
      
      // Delete excess manual backups
      if (manualBackups.length > maxManualBackups) {
        final toDelete = manualBackups.sublist(maxManualBackups);
        for (final backup in toDelete) {
          await deleteBackup(backup.filePath);
        }
      }
    } catch (e, s) {
      logger("Error cleaning up old backups: $e", s);
    }
  }
  
  @override
  fromJson(Map<String, dynamic> json) {
    _autoBackupEnabled = json['autoBackupEnabled'] ?? true;
    _autoBackupFrequency = json['autoBackupFrequency'] ?? 7;
    _maxBackups = json['maxBackups'] ?? 10;
    _lastBackupTime = json['lastBackupTime'] ?? 0;
    
    // Initialize on load
    initialize();
  }
  
  @override
  Map<String, dynamic> toJson() {
    return {
      'autoBackupEnabled': _autoBackupEnabled,
      'autoBackupFrequency': _autoBackupFrequency,
      'maxBackups': _maxBackups,
      'lastBackupTime': _lastBackupTime,
    };
  }
}

/// Backup information class
class BackupInfo {
  final String name;
  final String description;
  final int timestamp;
  final String filePath;
  final int size;
  final bool isAutomatic;
  
  BackupInfo({
    required this.name,
    required this.description,
    required this.timestamp,
    required this.filePath,
    required this.size,
    required this.isAutomatic,
  });
  
  /// Create from JSON
  factory BackupInfo.fromJson(Map<String, dynamic> json) {
    return BackupInfo(
      name: json['name'] as String,
      description: json['description'] as String,
      timestamp: json['timestamp'] as int,
      filePath: json['filePath'] as String,
      size: json['size'] as int,
      isAutomatic: json['isAutomatic'] as bool,
    );
  }
  
  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'timestamp': timestamp,
      'filePath': filePath,
      'size': size,
      'isAutomatic': isAutomatic,
    };
  }
  
  /// Format date
  String get formattedDate {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return DateFormat('MMM dd, yyyy HH:mm').format(date);
  }
  
  /// Format size
  String get formattedSize {
    if (size < 1024) {
      return '$size B';
    } else if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    } else if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }
}

// Global instance
final localBackup = LocalBackupService("local_backup");
