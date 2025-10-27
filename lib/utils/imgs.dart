import 'dart:io';
import 'package:apexo/services/local_file_storage.dart';
import 'package:apexo/utils/hash.dart';
import 'package:apexo/utils/logger.dart';
import 'package:apexo/utils/safe_dir.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as path;
import 'package:image/image.dart' as img;

Future<void> createDirectory(String path) async {
  final Directory dir = Directory(path);
  if (await dir.exists()) {
    return;
  } else {
    await dir.create(recursive: true);
  }
}

Future<bool> checkIfFileExists(String name) async {
  final File file = File(path.join(await filesDir(), name));
  return await file.exists();
}

Future<File> getOrCreateFile(String name) async {
  await createDirectory(await filesDir());
  return File(path.join(await filesDir(), name));
}

String _nameToThumbName(String name) {
  return "${path.withoutExtension(name)}.thumb${path.extension(name)}";
}

String _urlToThumbUrl(String url) {
  return "$url?thumb=100x100";
}

// Handle a new image - copy to local storage and generate thumbnail
Future<String> handleNewImage({required String entityId, required String targetPath, String entityType = "appointments", bool updateModel = true}) async {
  try {
    // Generate a unique filename based on hash
    final extension = path.extension(targetPath);
    final imgName = simpleHash(targetPath) + extension;
    
    // Save the image to local storage
    final savedImageName = await localFileStorage.saveImage(
      entityId: entityId,
      entityType: entityType,
      originalPath: targetPath,
      originalName: imgName,
    );
    
    return savedImageName ?? imgName;
  } catch (e, s) {
    logger("Error handling new image: $e", s);
    return "";
  }
}

// In-memory cache for images
final imgMemoryCache = <String, ImageProvider?>{};

// Get image (either full size or thumbnail)
Future<ImageProvider?> getImage(String entityId, String name, [bool thumb = true, String entityType = "appointments"]) async {
  try {
    // Check cache first
    final cacheKey = "${entityId}_${name}_${thumb ? 'thumb' : 'full'}";
    if (imgMemoryCache.containsKey(cacheKey) && imgMemoryCache[cacheKey] != null) {
      return imgMemoryCache[cacheKey];
    }
    
    // Get image path
    String? imagePath;
    if (thumb) {
      imagePath = await localFileStorage.getThumbnailPath(name);
    } else {
      imagePath = await localFileStorage.getImagePath(entityId, entityType, name);
    }
    
    // If image path is found, load the image
    if (imagePath != null) {
      final imageProvider = Image.file(File(imagePath)).image;
      
      // Cache the image provider
      imgMemoryCache[cacheKey] = imageProvider;
      
      // Limit cache size
      if (imgMemoryCache.length > 50) {
        imgMemoryCache.remove(imgMemoryCache.keys.first);
      }
      
      return imageProvider;
    }
    
    return null;
  } catch (e, s) {
    logger("Error getting image: $e", s);
    return null;
  }
}

// Save a picked image to local storage
Future<File> savePickedImage(File image, String newName) async {
  try {
    final File newImage = await getOrCreateFile(newName);
    if (await newImage.exists()) return newImage;
    return await image.copy(newImage.path);
  } catch (e, s) {
    logger("Error saving picked image: $e", s);
    throw Exception('Failed to save picked image: $e');
  }
}

// Delete an image
Future<bool> deleteImage(String entityId, String name, [String entityType = "appointments"]) async {
  try {
    // Remove from cache
    imgMemoryCache.removeWhere((key, value) => key.contains(name));
    
    // Delete from local storage
    return await localFileStorage.deleteImage(entityId, entityType, name);
  } catch (e, s) {
    logger("Error deleting image: $e", s);
    return false;
  }
}

// Get all images for an entity
Future<List<String>> getEntityImages(String entityId, [String entityType = "appointments"]) async {
  try {
    return await localFileStorage.getEntityImages(entityId, entityType);
  } catch (e, s) {
    logger("Error getting entity images: $e", s);
    return [];
  }
}

// Helper function for file extensions
String getFileExtension(String filePath) {
  final ext = path.extension(filePath).toLowerCase();
  
  if (ext.isEmpty) {
    return '.jpg'; // Default extension
  }
  
  // Validate extension is an image type
  if (['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.heic'].contains(ext)) {
    return ext;
  }
  
  return '.jpg'; // Default to jpg for unsupported types
}
