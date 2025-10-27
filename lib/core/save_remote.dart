import 'package:pocketbase/pocketbase.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:apexo/core/model.dart';

class SaveRemote {
  final PocketBase pb;
  bool isOnline = true; // Assume online for now
  String storeName = '';
  PocketBase get pbInstance => pb;

  SaveRemote(this.pb);

  Future<void> save(Model model) async {
    // Implementation for saving to remote
  }

  Future<Model?> get(String id) async {
    // Implementation for getting from remote
    return null;
  }

  Future<void> delete(String id) async {
    // Implementation for deleting from remote
  }

  Future<int> getVersion() async {
    // Placeholder
    return 0;
  }

  Future<VersionedResult> getSince({int version = 0}) async {
    // Placeholder
    return VersionedResult(rows: [], version: 0);
  }

  Future<void> put(List<RowToWriteRemotely> rows) async {
    // Placeholder
  }

  Future<void> uploadImage(String rowID, http.MultipartFile file) async {
    // Placeholder
  }

  Future<void> deleteImage(String rowID, String name) async {
    // Placeholder
  }

  Future<bool> checkOnline() async {
    return isOnline;
  }
}

class VersionedResult {
  final List<RemoteRow> rows;
  final int version;

  VersionedResult({required this.rows, required this.version});
}

class RemoteRow {
  final String id;
  final String data;
  final int ts;

  RemoteRow({required this.id, required this.data, required this.ts});
}

class RowToWriteRemotely {
  final String id;
  final String data;

  RowToWriteRemotely({required this.id, required this.data});
}
