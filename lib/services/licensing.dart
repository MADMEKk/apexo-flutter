import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:apexo/core/observable.dart';
import 'package:apexo/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Licensing Service for Offline Clinic Management System
class LicensingService extends ObservablePersistingObject {
  LicensingService(super.identifier);

  // License information
  String _licenseKey = "";
  String _clinicName = "";
  String _licenseType = "";
  int _expirationDate = 0;
  bool _isActivated = false;
  String _hardwareId = "";
  int _maxUsers = 0;
  
  // Getters
  String get licenseKey => _licenseKey;
  String get clinicName => _clinicName;
  String get licenseType => _licenseType;
  int get expirationDate => _expirationDate;
  bool get isActivated => _isActivated;
  String get hardwareId => _hardwareId;
  int get maxUsers => _maxUsers;
  
  // License types
  static const String typeSingle = "single";
  static const String typeStandard = "standard";
  static const String typeProfessional = "professional";
  static const String typeEnterprise = "enterprise";
  
  // License status
  bool get isValid => _isActivated && (_expirationDate > DateTime.now().millisecondsSinceEpoch || _expirationDate == 0);
  bool get isExpired => _isActivated && _expirationDate > 0 && _expirationDate < DateTime.now().millisecondsSinceEpoch;
  bool get isExpiringSoon => _isActivated && _expirationDate > 0 && 
      _expirationDate < DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch;
  
  // Days remaining
  int get daysRemaining {
    if (_expirationDate == 0) return -1; // Perpetual license
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_expirationDate < now) return 0; // Expired
    return (_expirationDate - now) ~/ (1000 * 60 * 60 * 24);
  }
  
  /// Initialize licensing service
  Future<void> initialize() async {
    try {
      // Generate hardware ID if not already generated
      if (_hardwareId.isEmpty) {
        _hardwareId = await _generateHardwareId();
      }
      
      // Check if we're in trial mode
      final prefs = await SharedPreferences.getInstance();
      final trialStarted = prefs.getInt('trial_started');
      
      if (trialStarted == null && !_isActivated) {
        // Start trial
        await _startTrial();
      }
      
      // Validate license if activated
      if (_isActivated) {
        await _validateLicense();
      }
      
      notifyAndPersist();
    } catch (e, s) {
      logger("Error initializing licensing service: $e", s);
    }
  }
  
  /// Generate hardware ID based on system information
  Future<String> _generateHardwareId() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      String hardwareInfo = "";
      
      if (Platform.isWindows) {
        final windowsInfo = await deviceInfo.windowsInfo;
        hardwareInfo = "${windowsInfo.computerName}|${windowsInfo.deviceId}|${windowsInfo.productId}";
      } else if (Platform.isMacOS) {
        final macOsInfo = await deviceInfo.macOsInfo;
        hardwareInfo = "${macOsInfo.computerName}|${macOsInfo.systemGUID ?? ""}|${macOsInfo.model}";
      } else if (Platform.isLinux) {
        final linuxInfo = await deviceInfo.linuxInfo;
        hardwareInfo = "${linuxInfo.name}|${linuxInfo.machineId ?? ""}|${linuxInfo.version}";
      } else {
        // Fallback for other platforms
        hardwareInfo = "unknown|${DateTime.now().millisecondsSinceEpoch}";
      }
      
      // Generate hash from hardware info
      final bytes = utf8.encode(hardwareInfo);
      final digest = sha256.convert(bytes);
      return digest.toString().substring(0, 32);
    } catch (e, s) {
      logger("Error generating hardware ID: $e", s);
      // Fallback to a random ID
      return DateTime.now().millisecondsSinceEpoch.toString();
    }
  }
  
  /// Start trial period
  Future<void> _startTrial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      
      // Set trial start date
      await prefs.setInt('trial_started', now);
      
      // Set trial license information
      _licenseKey = "TRIAL-${_hardwareId.substring(0, 8)}";
      _clinicName = "Trial User";
      _licenseType = "trial";
      _expirationDate = now + (30 * 24 * 60 * 60 * 1000); // 30 days
      _isActivated = true;
      _maxUsers = 3;
      
      notifyAndPersist();
    } catch (e, s) {
      logger("Error starting trial: $e", s);
    }
  }
  
  /// Validate license key
  Future<bool> _validateLicense() async {
    try {
      if (_licenseKey.isEmpty) return false;
      
      // For trial licenses
      if (_licenseKey.startsWith("TRIAL-")) {
        final prefs = await SharedPreferences.getInstance();
        final trialStarted = prefs.getInt('trial_started');
        
        if (trialStarted == null) return false;
        
        final now = DateTime.now().millisecondsSinceEpoch;
        final trialEnd = trialStarted + (30 * 24 * 60 * 60 * 1000); // 30 days
        
        if (now > trialEnd) {
          _isActivated = false;
          notifyAndPersist();
          return false;
        }
        
        return true;
      }
      
      // For regular licenses
      // Decode license key
      final licenseData = _decodeLicenseKey(_licenseKey);
      
      // Validate hardware ID
      if (licenseData['hardwareId'] != _hardwareId) {
        _isActivated = false;
        notifyAndPersist();
        return false;
      }
      
      // Validate expiration
      final expiration = licenseData['expiration'] as int;
      if (expiration > 0 && expiration < DateTime.now().millisecondsSinceEpoch) {
        _isActivated = false;
        notifyAndPersist();
        return false;
      }
      
      return true;
    } catch (e, s) {
      logger("Error validating license: $e", s);
      return false;
    }
  }
  
  /// Decode license key
  Map<String, dynamic> _decodeLicenseKey(String key) {
    try {
      // In a real implementation, this would use proper encryption/decryption
      // For now, we'll use a simple base64 encoding for demonstration
      final base64Data = key.split('-').last;
      final jsonData = utf8.decode(base64.decode(base64Data));
      return jsonDecode(jsonData);
    } catch (e, s) {
      logger("Error decoding license key: $e", s);
      return {};
    }
  }
  
  /// Activate license with a key
  Future<bool> activateLicense(String key, String clinicName) async {
    try {
      // In a real implementation, this would validate the key with a server
      // or with a proper cryptographic verification
      
      // For demonstration, we'll create a simple validation
      if (key.isEmpty) return false;
      
      // Parse the license key
      final licenseData = _decodeLicenseKey(key);
      
      // Check if the license is for this hardware
      final hardwareId = licenseData['hardwareId'] as String?;
      if (hardwareId != _hardwareId) {
        return false;
      }
      
      // Set license information
      _licenseKey = key;
      _clinicName = clinicName;
      _licenseType = licenseData['type'] as String? ?? typeSingle;
      _expirationDate = licenseData['expiration'] as int? ?? 0;
      _isActivated = true;
      _maxUsers = licenseData['maxUsers'] as int? ?? 1;
      
      notifyAndPersist();
      return true;
    } catch (e, s) {
      logger("Error activating license: $e", s);
      return false;
    }
  }
  
  /// Generate a license key for this hardware (for demonstration purposes)
  /// In a real implementation, this would be done by a license server
  String generateDemoLicense(String type, int durationDays, int maxUsers) {
    try {
      final expiration = durationDays > 0 
          ? DateTime.now().add(Duration(days: durationDays)).millisecondsSinceEpoch 
          : 0;
      
      final licenseData = {
        'hardwareId': _hardwareId,
        'type': type,
        'expiration': expiration,
        'maxUsers': maxUsers,
        'generated': DateTime.now().millisecondsSinceEpoch,
      };
      
      final jsonData = jsonEncode(licenseData);
      final base64Data = base64.encode(utf8.encode(jsonData));
      
      return "APEXO-$type-$base64Data";
    } catch (e, s) {
      logger("Error generating demo license: $e", s);
      return "";
    }
  }
  
  /// Deactivate license
  Future<void> deactivateLicense() async {
    _licenseKey = "";
    _clinicName = "";
    _licenseType = "";
    _expirationDate = 0;
    _isActivated = false;
    _maxUsers = 0;
    
    notifyAndPersist();
  }
  
  /// Check if user limit is reached
  Future<bool> canAddUser(int currentUserCount) async {
    if (!isValid) return false;
    if (_licenseType == "trial" && currentUserCount >= _maxUsers) return false;
    if (_maxUsers > 0 && currentUserCount >= _maxUsers) return false;
    return true;
  }
  
  @override
  fromJson(Map<String, dynamic> json) {
    _licenseKey = json['licenseKey'] ?? "";
    _clinicName = json['clinicName'] ?? "";
    _licenseType = json['licenseType'] ?? "";
    _expirationDate = json['expirationDate'] ?? 0;
    _isActivated = json['isActivated'] ?? false;
    _hardwareId = json['hardwareId'] ?? "";
    _maxUsers = json['maxUsers'] ?? 0;
    
    // Initialize on load
    initialize();
  }
  
  @override
  Map<String, dynamic> toJson() {
    return {
      'licenseKey': _licenseKey,
      'clinicName': _clinicName,
      'licenseType': _licenseType,
      'expirationDate': _expirationDate,
      'isActivated': _isActivated,
      'hardwareId': _hardwareId,
      'maxUsers': _maxUsers,
    };
  }
}

// Global instance
final licensing = LicensingService("licensing");
