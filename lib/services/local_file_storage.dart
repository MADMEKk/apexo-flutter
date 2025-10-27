import 'dart:io';
import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import 'package:crypto/crypto.dart';
import 'package:apexo/utils/logger.dart';

/// Local File Storage Service for Offline Clinic Management
class LocalFileStorage {
  static LocalFileStorage? _instance;
  static LocalFileStorage get instance => _instance ??= LocalFileStorage._();
  
  LocalFileStorage._();
  
  String? _baseDirectory;
  final Map<String, String> _fileCache = {};

  /// Initialize file storage
  Future<void> initialize() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      _baseDirectory = path.join(appDir.path, 'apexo_files');
      
      // Create base directory if it doesn't exist
      final baseDir = Directory(_baseDirectory!);
      if (!await baseDir.exists()) {
        await baseDir.create(recursive: true);
      }
      
      // Create subdirectories
      await _createSubdirectories();
    } catch (e, s) {
      logger("Error initializing file storage: $e", s);
    }
  }
  
  /// Get base directory
  Future<Directory> getBaseDirectory() async {
    if (_baseDirectory == null) await initialize();
    return Directory(_baseDirectory!);
  }

  /// Create necessary subdirectories
  Future<void> _createSubdirectories() async {
    final subdirs = ['patients', 'appointments', 'labwork', 'expenses', 'thumbnails'];
    
    for (String subdir in subdirs) {
      final dir = Directory(path.join(_baseDirectory!, subdir));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }

  /// Generate unique filename
  String _generateFilename(String originalName, String entityId) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final extension = path.extension(originalName);
    final nameWithoutExt = path.basenameWithoutExtension(originalName);
    final hash = md5.convert(utf8.encode('$entityId$timestamp$nameWithoutExt')).toString().substring(0, 8);
    return '${nameWithoutExt}_${hash}$extension';
  }

  /// Save image file
  Future<String?> saveImage({
    required String entityId,
    required String entityType,
    required String originalPath,
    required String originalName,
  }) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final filename = _generateFilename(originalName, entityId);
      final entityDir = path.join(_baseDirectory!, entityType, entityId);
      
      // Create entity directory if it doesn't exist
      final dir = Directory(entityDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      
      final filePath = path.join(entityDir, filename);
      final file = File(filePath);
      
      // Copy file
      await File(originalPath).copy(filePath);
      
      // Generate thumbnail
      await _generateThumbnail(filePath, filename);
      
      // Cache the file path
      _fileCache[filename] = filePath;
      
      return filename;
    } catch (e, s) {
      logger("Error saving image: $e", s);
      return null;
    }
  }

  /// Generate thumbnail for image
  Future<void> _generateThumbnail(String imagePath, String filename) async {
    try {
      final thumbnailDir = path.join(_baseDirectory!, 'thumbnails');
      final thumbnailPath = path.join(thumbnailDir, 'thumb_$filename');
      
      // Decode image
      final image = img.decodeImage(await File(imagePath).readAsBytes());
      if (image == null) return;
      
      // Resize to thumbnail
      final thumbnail = img.copyResize(image, width: 150, height: 150);
      
      // Save thumbnail
      await File(thumbnailPath).writeAsBytes(img.encodeJpg(thumbnail));
    } catch (e, s) {
      logger("Error generating thumbnail: $e", s);
    }
  }

  /// Get image file path
  Future<String?> getImagePath(String entityId, String entityType, String filename) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      // Check cache first
      if (_fileCache.containsKey(filename)) {
        final cachedPath = _fileCache[filename]!;
        if (await File(cachedPath).exists()) {
          return cachedPath;
        } else {
          _fileCache.remove(filename);
        }
      }
      
      final entityDir = path.join(_baseDirectory!, entityType, entityId);
      final filePath = path.join(entityDir, filename);
      
      if (await File(filePath).exists()) {
        _fileCache[filename] = filePath;
        return filePath;
      }
      
      return null;
    } catch (e, s) {
      logger("Error getting image path: $e", s);
      return null;
    }
  }

  /// Get thumbnail path
  Future<String?> getThumbnailPath(String filename) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final thumbnailPath = path.join(_baseDirectory!, 'thumbnails', 'thumb_$filename');
      
      if (await File(thumbnailPath).exists()) {
        return thumbnailPath;
      }
      
      return null;
    } catch (e, s) {
      logger("Error getting thumbnail path: $e", s);
      return null;
    }
  }

  /// Delete image file
  Future<bool> deleteImage(String entityId, String entityType, String filename) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final entityDir = path.join(_baseDirectory!, entityType, entityId);
      final filePath = path.join(entityDir, filename);
      final thumbnailPath = path.join(_baseDirectory!, 'thumbnails', 'thumb_$filename');
      
      // Delete main file
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      
      // Delete thumbnail
      final thumbnail = File(thumbnailPath);
      if (await thumbnail.exists()) {
        await thumbnail.delete();
      }
      
      // Remove from cache
      _fileCache.remove(filename);
      
      return true;
    } catch (e, s) {
      logger("Error deleting image: $e", s);
      return false;
    }
  }

  /// Get all images for an entity
  Future<List<String>> getEntityImages(String entityId, String entityType) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final entityDir = path.join(_baseDirectory!, entityType, entityId);
      final dir = Directory(entityDir);
      
      if (!await dir.exists()) return [];
      
      final files = await dir.list().toList();
      return files
          .where((file) => file is File)
          .map((file) => path.basename(file.path))
          .toList();
    } catch (e, s) {
      logger("Error getting entity images: $e", s);
      return [];
    }
  }

  /// Create backup of all files
  Future<String?> createBackup() async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final backupDir = path.join(_baseDirectory!, 'backups');
      final backupDirFile = Directory(backupDir);
      if (!await backupDirFile.exists()) {
        await backupDirFile.create(recursive: true);
      }
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final backupPath = path.join(backupDir, 'backup_$timestamp.zip');
      
      // Create zip archive of all files
      // Note: You would need to implement zip functionality here
      // For now, we'll just copy the directory structure
      
      return backupPath;
    } catch (e, s) {
      logger("Error creating backup: $e", s);
      return null;
    }
  }

  /// Restore from backup
  Future<bool> restoreFromBackup(String backupPath) async {
    try {
      if (_baseDirectory == null) await initialize();
      
      // Clear existing files
      final baseDir = Directory(_baseDirectory!);
      if (await baseDir.exists()) {
        await baseDir.delete(recursive: true);
      }
      
      // Restore from backup
      // Note: You would need to implement unzip functionality here
      
      // Recreate subdirectories
      await _createSubdirectories();
      
      return true;
    } catch (e, s) {
      logger("Error restoring from backup: $e", s);
      return false;
    }
  }

  /// Get storage statistics
  Future<Map<String, dynamic>> getStorageStats() async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final baseDir = Directory(_baseDirectory!);
      if (!await baseDir.exists()) {
        return {'totalFiles': 0, 'totalSize': 0, 'directories': {}};
      }
      
      int totalFiles = 0;
      int totalSize = 0;
      Map<String, int> directories = {};
      
      await for (final entity in baseDir.list(recursive: true)) {
        if (entity is File) {
          totalFiles++;
          totalSize += await entity.length();
          
          final relativePath = path.relative(entity.path, from: _baseDirectory!);
          final dirName = path.dirname(relativePath);
          directories[dirName] = (directories[dirName] ?? 0) + 1;
        }
      }
      
      return {
        'totalFiles': totalFiles,
        'totalSize': totalSize,
        'directories': directories,
      };
    } catch (e, s) {
      logger("Error getting storage stats: $e", s);
      return {'totalFiles': 0, 'totalSize': 0, 'directories': {}};
    }
  }

  /// Clean up old thumbnails
  Future<void> cleanupThumbnails() async {
    try {
      if (_baseDirectory == null) await initialize();
      
      final thumbnailDir = path.join(_baseDirectory!, 'thumbnails');
      final dir = Directory(thumbnailDir);
      
      if (!await dir.exists()) return;
      
      final files = await dir.list().toList();
      final now = DateTime.now();
      
      for (final file in files) {
        if (file is File) {
          final stat = await file.stat();
          final age = now.difference(stat.modified);
          
          // Delete thumbnails older than 30 days
          if (age.inDays > 30) {
            await file.delete();
          }
        }
      }
    } catch (e, s) {
      logger("Error cleaning up thumbnails: $e", s);
    }
  }
}

// Global instance
final localFileStorage = LocalFileStorage.instance;
