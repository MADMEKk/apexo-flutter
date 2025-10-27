import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:apexo/core/database_helper.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/utils/uuid.dart';
import 'package:apexo/core/observable.dart';

/// Local Authentication Service for Offline Clinic Management
class LocalAuthService extends ObservablePersistingObject {
  LocalAuthService(super.identifier);

  String _currentUserId = "";
  String _currentUserEmail = "";
  String _currentUserRole = "";
  Map<String, bool> _permissions = {};
  bool _isLoggedIn = false;

  // Getters
  String get currentUserId => _currentUserId;
  String get currentUserEmail => _currentUserEmail;
  String get currentUserRole => _currentUserRole;
  Map<String, bool> get permissions => Map.unmodifiable(_permissions);
  bool get isLoggedIn => _isLoggedIn;
  bool get isAdmin => _currentUserRole == adminRole;
  bool get isDoctor => _currentUserRole == doctorRole;
  bool get isSecretary => _currentUserRole == secretaryRole;

  /// Hash password using SHA-256
  String _hashPassword(String password) {
    var bytes = utf8.encode(password);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Generate default permissions based on role
  Map<String, bool> _getDefaultPermissions(String role) {
    switch (role) {
      case adminRole:
        return {
          permissionPatients: true,
          permissionAppointments: true,
          permissionDoctors: true,
          permissionLabwork: true,
          permissionExpenses: true,
          permissionReports: true,
          permissionSettings: true,
          permissionUsers: true,
        };
      case doctorRole:
        return {
          permissionPatients: true,
          permissionAppointments: true,
          permissionDoctors: false,
          permissionLabwork: true,
          permissionExpenses: false,
          permissionReports: true,
          permissionSettings: false,
          permissionUsers: false,
        };
      case secretaryRole:
        return {
          permissionPatients: true,
          permissionAppointments: true,
          permissionDoctors: false,
          permissionLabwork: false,
          permissionExpenses: false,
          permissionReports: false,
          permissionSettings: false,
          permissionUsers: false,
        };
      default:
        return {};
    }
  }

  /// Create a new user
  Future<bool> createUser({
    required String email,
    required String password,
    required String role,
    Map<String, bool>? customPermissions,
  }) async {
    try {
      final db = await DatabaseHelper.database;
      
      // Check if user already exists
      final existingUser = await db.query(
        usersTable,
        where: 'email = ?',
        whereArgs: [email],
      );
      
      if (existingUser.isNotEmpty) {
        return false; // User already exists
      }

      // Validate role
      if (![adminRole, doctorRole, secretaryRole].contains(role)) {
        return false; // Invalid role
      }

      final userId = uuid();
      final hashedPassword = _hashPassword(password);
      final permissions = customPermissions ?? _getDefaultPermissions(role);
      final now = DateTime.now().millisecondsSinceEpoch;

      await db.insert(usersTable, {
        'id': userId,
        'email': email,
        'password': hashedPassword,
        'role': role,
        'permissions': jsonEncode(permissions),
        'active': 1,
        'created_at': now,
        'updated_at': now,
      });

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Authenticate user
  Future<bool> authenticate(String email, String password) async {
    try {
      final db = await DatabaseHelper.database;
      final hashedPassword = _hashPassword(password);
      
      final result = await db.query(
        usersTable,
        where: 'email = ? AND password = ? AND active = 1',
        whereArgs: [email, hashedPassword],
      );

      if (result.isNotEmpty) {
        final user = result.first;
        _currentUserId = user['id'] as String;
        _currentUserEmail = user['email'] as String;
        _currentUserRole = user['role'] as String;
        
        // Parse permissions
        final permissionsJson = user['permissions'] as String?;
        if (permissionsJson != null) {
          _permissions = Map<String, bool>.from(jsonDecode(permissionsJson));
        } else {
          _permissions = _getDefaultPermissions(_currentUserRole);
        }
        
        _isLoggedIn = true;
        notifyAndPersist();
        return true;
      }
      
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Logout user
  void logout() {
    _currentUserId = "";
    _currentUserEmail = "";
    _currentUserRole = "";
    _permissions.clear();
    _isLoggedIn = false;
    notifyAndPersist();
  }

  /// Check if user has specific permission
  bool hasPermission(String permission) {
    return _permissions[permission] ?? false;
  }

  /// Update user permissions (admin only)
  Future<bool> updateUserPermissions(String userId, Map<String, bool> newPermissions) async {
    if (!isAdmin) return false;
    
    try {
      final db = await DatabaseHelper.database;
      await db.update(
        usersTable,
        {
          'permissions': jsonEncode(newPermissions),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Get all users (admin only)
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    if (!isAdmin) return [];
    
    try {
      final db = await DatabaseHelper.database;
      return await db.query(
        usersTable,
        columns: ['id', 'email', 'role', 'permissions', 'active', 'created_at'],
        orderBy: 'created_at DESC',
      );
    } catch (e) {
      return [];
    }
  }

  /// Update user role (admin only)
  Future<bool> updateUserRole(String userId, String newRole) async {
    if (!isAdmin) return false;
    if (![adminRole, doctorRole, secretaryRole].contains(newRole)) return false;
    
    try {
      final db = await DatabaseHelper.database;
      await db.update(
        usersTable,
        {
          'role': newRole,
          'permissions': jsonEncode(_getDefaultPermissions(newRole)),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Deactivate user (admin only)
  Future<bool> deactivateUser(String userId) async {
    if (!isAdmin) return false;
    
    try {
      final db = await DatabaseHelper.database;
      await db.update(
        usersTable,
        {
          'active': 0,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Change password
  Future<bool> changePassword(String currentPassword, String newPassword) async {
    try {
      final db = await DatabaseHelper.database;
      final currentHashed = _hashPassword(currentPassword);
      final newHashed = _hashPassword(newPassword);
      
      final result = await db.update(
        usersTable,
        {
          'password': newHashed,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ? AND password = ?',
        whereArgs: [_currentUserId, currentHashed],
      );
      
      return result > 0;
    } catch (e) {
      return false;
    }
  }

  @override
  fromJson(Map<String, dynamic> json) {
    _currentUserId = json['currentUserId'] ?? "";
    _currentUserEmail = json['currentUserEmail'] ?? "";
    _currentUserRole = json['currentUserRole'] ?? "";
    _isLoggedIn = json['isLoggedIn'] ?? false;
    
    if (json['permissions'] != null) {
      _permissions = Map<String, bool>.from(json['permissions']);
    }
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'currentUserId': _currentUserId,
      'currentUserEmail': _currentUserEmail,
      'currentUserRole': _currentUserRole,
      'isLoggedIn': _isLoggedIn,
      'permissions': _permissions,
    };
  }
}

// Global instance
final localAuth = LocalAuthService("local_auth");
