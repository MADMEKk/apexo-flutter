import 'package:apexo/core/database_helper.dart';
import 'package:apexo/core/observable.dart';
import 'package:apexo/core/model.dart';
import 'package:apexo/utils/logger.dart';
import 'package:apexo/utils/imgs.dart';
import 'package:apexo/core/store.dart'; // For SyncResult

/// Offline Store for local data management
class OfflineStore<G extends Model> extends Store<G> {
  final String tableName;

  late Future<void> _loaded;

  @override
  Future<void> get loaded => _loaded;

  OfflineStore({
    required ModellingFunc<G> modeling,
    required this.tableName,
    bool? isDemo,
    ObservableState<bool>? showArchived,
    int debounceMS = 100,
  }) : super(
          modeling: modeling,
          isDemo: isDemo,
          showArchived: showArchived,
          debounceMS: debounceMS,
        ) {
    _loaded = _loadFromDatabase();
  }

  /// Load data from SQLite database
  Future<void> _loadFromDatabase() async {
    try {
      final db = await DatabaseHelper.database;
      final List<Map<String, dynamic>> results = await db.query(tableName);

      List<G> models = results.map((row) {
        // Convert database row to model
        Map<String, dynamic> modelData = Map.from(row);
        return modeling(modelData);
      }).toList();

      // Update observable map
      observableMap.silently(() {
        observableMap.clear();
        observableMap.setAll(models);
      });
      observableMap.notifyView();
    } catch (e, s) {
      logger("Error loading data from database: $e", s);
    }
  }

  @override
  Future<void> reload() async {
    await Future.delayed(Duration(milliseconds: debounceMS + 2));
    await _loadFromDatabase();
  }

  /// Get items by custom query
  Future<List<G>> query(String where, {List<dynamic>? whereArgs}) async {
    try {
      final db = await DatabaseHelper.database;
      final List<Map<String, dynamic>> results = await db.query(
        tableName,
        where: where,
        whereArgs: whereArgs,
      );

      return results.map((row) => modeling(row)).toList();
    } catch (e, s) {
      logger("Error querying database: $e", s);
      return [];
    }
  }

  /// Get count of items
  Future<int> count({String? where, List<dynamic>? whereArgs}) async {
    try {
      final db = await DatabaseHelper.database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM $tableName${where != null ? ' WHERE $where' : ''}',
        whereArgs,
      );
      return result.first['count'] as int;
    } catch (e, s) {
      logger("Error counting items: $e", s);
      return 0;
    }
  }

  @override
  Future<List<SyncResult>> synchronize() async {
    // OfflineStore does not support remote synchronization
    return [];
  }

  @override
  Future<void> deleteImg(String rowID, String name) async {
    // For offline store, just delete from local storage
    await deleteImage(rowID, name);
  }

  @override
  Future<void> uploadImg(String rowID, String path) async {
    // For offline store, just save to local storage
    await handleNewImage(entityId: rowID, targetPath: path);
  }
}
