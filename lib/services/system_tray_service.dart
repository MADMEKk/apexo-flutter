import 'dart:io';
import 'package:apexo/app/routes.dart';
import 'package:apexo/utils/logger.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:system_tray/system_tray.dart';
import 'package:window_manager/window_manager.dart';

/// System Tray Service for Windows Desktop Integration
class SystemTrayService {
  static final SystemTrayService _instance = SystemTrayService._internal();
  factory SystemTrayService() => _instance;
  
  SystemTrayService._internal();
  
  final SystemTray _systemTray = SystemTray();
  final AppWindow _appWindow = AppWindow();
  
  bool _initialized = false;
  
  /// Initialize system tray
  Future<void> initialize() async {
    if (!Platform.isWindows || _initialized) return;
    
    try {
      // Initialize window manager
      await windowManager.ensureInitialized();
      
      // Set window options
      await windowManager.setTitle('Apexo Clinic Management');
      await windowManager.setMinimumSize(const Size(800, 600));
      
      // Handle window close event
      windowManager.addListener(WindowListener(
        onWindowClose: () async {
          await windowManager.hide();
          // Prevent default close behavior
          return false;
        },
      ));
      
      // Initialize system tray
      String iconPath = 'assets/app_icon.png';
      
      // Set system tray icon
      await _systemTray.initSystemTray(
        title: 'Apexo',
        iconPath: iconPath,
      );
      
      // Create system tray menu
      final Menu menu = Menu();
      await menu.buildFrom([
        MenuItemLabel(
          label: 'Open Apexo',
          onClicked: (menuItem) async {
            await windowManager.show();
            await windowManager.focus();
          },
        ),
        MenuItemLabel(
          label: 'Dashboard',
          onClicked: (menuItem) async {
            await windowManager.show();
            await windowManager.focus();
            routes.currentRouteIndex(0);
          },
        ),
        MenuItemLabel(
          label: 'Calendar',
          onClicked: (menuItem) async {
            await windowManager.show();
            await windowManager.focus();
            routes.currentRouteIndex(1);
          },
        ),
        MenuItemLabel(
          label: 'Patients',
          onClicked: (menuItem) async {
            await windowManager.show();
            await windowManager.focus();
            routes.currentRouteIndex(2);
          },
        ),
        MenuSeparator(),
        MenuItemLabel(
          label: 'Exit',
          onClicked: (menuItem) async {
            await windowManager.destroy();
          },
        ),
      ]);
      
      // Set system tray menu
      await _systemTray.setContextMenu(menu);
      
      // Handle system tray events
      _systemTray.registerSystemTrayEventHandler((eventName) {
        if (eventName == kSystemTrayEventClick) {
          _appWindow.show();
        } else if (eventName == kSystemTrayEventRightClick) {
          _systemTray.popUpContextMenu();
        }
      });
      
      _initialized = true;
      logger('System tray initialized successfully', StackTrace.current);
    } catch (e, s) {
      logger('Failed to initialize system tray: $e', s);
    }
  }
  
  /// Show notification in system tray
  Future<void> showNotification(String title, String message) async {
    if (!Platform.isWindows || !_initialized) return;
    
    try {
      await _systemTray.showNotification(
        title: title,
        message: message,
      );
    } catch (e, s) {
      logger('Failed to show notification: $e', s);
    }
  }
  
  /// Set system tray tooltip
  Future<void> setTooltip(String tooltip) async {
    if (!Platform.isWindows || !_initialized) return;
    
    try {
      await _systemTray.setToolTip(tooltip);
    } catch (e, s) {
      logger('Failed to set tooltip: $e', s);
    }
  }
}

// Global instance
final systemTrayService = SystemTrayService();
