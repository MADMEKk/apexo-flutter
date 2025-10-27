import 'package:apexo/app/routes.dart';
import 'package:apexo/core/database_helper.dart';
import 'package:apexo/core/observable.dart';
import 'package:apexo/features/doctors/doctor_model.dart';
import 'package:apexo/features/doctors/doctors_store.dart';
import 'package:apexo/features/login/login_controller.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/utils/logger.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

/// Offline Login Service for the Clinic Management System
class OfflineLoginService extends ObservablePersistingObject {
  OfflineLoginService(super.identifier);

  String email = "";
  String password = "";
  bool _isLoggedIn = false;

  /// Get the current user ID
  String get currentUserID => localAuth.currentUserId;

  /// Get the current doctor if the user is a doctor
  Doctor? get currentMember {
    return doctors.getByEmail(email);
  }

  /// Check if the user is an admin
  bool get isAdmin => localAuth.isAdmin;

  /// Check if the user is logged in
  bool get isLoggedIn => _isLoggedIn;

  /// Hash password using SHA-256
  String _hashPassword(String password) {
    var bytes = utf8.encode(password);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Log out the current user
  void logout() {
    launch.open(false);
    email = "";
    password = "";
    _isLoggedIn = false;
    localAuth.logout();
    notifyAndPersist();
    routes.panels([]);
    loginCtrl.finishedLoginProcess();
  }

  /// Authenticate the user
  Future<bool> authenticate(String inputEmail, String inputPassword) async {
    try {
      final success = await localAuth.authenticate(inputEmail, inputPassword);
      
      if (success) {
        email = inputEmail;
        password = _hashPassword(inputPassword);
        _isLoggedIn = true;
        notifyAndPersist();
        return true;
      }
      
      return false;
    } catch (e, s) {
      logger("Error during authentication: $e", s);
      return false;
    }
  }

  /// Initialize the login service
  Future<void> initialize() async {
    try {
      // Check if database exists
      final dbExists = await DatabaseHelper.databaseExists();
      
      if (!dbExists) {
        // First-time setup - create admin user
        await _createInitialAdmin();
      }
      
      // Check if we have stored credentials
      if (email.isNotEmpty && password.isNotEmpty) {
        // Try to authenticate with stored credentials
        final db = await DatabaseHelper.database;
        final result = await db.query(
          usersTable,
          where: 'email = ? AND active = 1',
          whereArgs: [email],
        );
        
        if (result.isNotEmpty) {
          // Authenticate silently
          await localAuth.authenticate(email, password);
          _isLoggedIn = true;
          notifyAndPersist();
        }
      }
    } catch (e, s) {
      logger("Error initializing login service: $e", s);
    }
  }

  /// Create the initial admin user
  Future<void> _createInitialAdmin() async {
    try {
      // Create default admin user
      await localAuth.createUser(
        email: "admin@clinic.local",
        password: "admin123",
        role: adminRole,
      );
      
      logger("Created initial admin user: admin@clinic.local / admin123", StackTrace.current);
    } catch (e, s) {
      logger("Error creating initial admin user: $e", s);
    }
  }

  /// Activate the application after successful login
  Future<void> activate(String inputEmail, String inputPassword) async {
    loginCtrl.loadingIndicator("Authenticating");
    loginCtrl.loginError("");
    
    try {
      final success = await authenticate(inputEmail, inputPassword);
      
      if (!success) {
        loginCtrl.loginError("Invalid email or password");
        return loginCtrl.finishedLoginProcess(loginCtrl.loginError());
      }
      
      // Initialize stores
      await _initializeStores();
      
      launch.open(true);
      return loginCtrl.finishedLoginProcess();
    } catch (e, s) {
      logger("Error during activation: $e", s);
      loginCtrl.loginError("Error during login: $e");
      return loginCtrl.finishedLoginProcess(loginCtrl.loginError());
    }
  }

  /// Initialize all data stores
  Future<void> _initializeStores() async {
    try {
      // Initialize all stores here
      // This replaces the activators in the original code
      
      // Wait for stores to load
      await doctors.loaded;
      await patients.loaded;
      await appointments.loaded;
      await labworks.loaded;
      await expenses.loaded;
      
      // Initialize stores
      doctors.init();
      patients.init();
      appointments.init();
      labworks.init();
      expenses.init();
      
    } catch (e, s) {
      logger("Error initializing stores: $e", s);
    }
  }

  @override
  fromJson(Map<String, dynamic> json) async {
    email = json['email'] ?? email;
    password = json['password'] ?? password;
    
    loginCtrl.emailField.text = email;
    
    // Initialize on load
    await initialize();
  }

  @override
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = {};
    json['email'] = email;
    json['password'] = password;
    return json;
  }
}

// Global instance
final offlineLogin = OfflineLoginService("offline-login");

// For backward compatibility
final login = offlineLogin;
