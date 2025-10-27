import 'package:apexo/app/routes.dart';
import 'package:apexo/features/appointments/appointment_model.dart';
import 'package:apexo/features/appointments/appointments_store.dart';
import 'package:apexo/features/appointments/open_appointment_panel.dart';
import 'package:apexo/features/doctors/doctor_model.dart';
import 'package:apexo/features/doctors/doctors_store.dart';
import 'package:apexo/features/doctors/open_doctor_panel.dart';
import 'package:apexo/features/patients/open_patient_panel.dart';
import 'package:apexo/features/patients/patient_model.dart';
import 'package:apexo/features/patients/patients_store.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';

/// Keyboard shortcuts for desktop application
class KeyboardShortcuts {
  /// Initialize keyboard shortcuts
  static void initialize(BuildContext context) {
    // Register keyboard shortcuts
    ServicesBinding.instance.keyboard.addHandler((KeyEvent event) {
      // Only handle key down events
      if (event is! KeyDownEvent) {
        return false;
      }

      // Check for Ctrl key
      final isCtrlPressed = HardwareKeyboard.instance.isControlPressed;
      
      // Navigation shortcuts (Ctrl + number)
      if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.digit1) {
        routes.currentRouteIndex(0); // Dashboard
        return true;
      } else if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.digit2) {
        routes.currentRouteIndex(1); // Calendar
        return true;
      } else if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.digit3) {
        routes.currentRouteIndex(2); // Patients
        return true;
      } else if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.digit4 && 
                 routes.allRoutes.length > 3) {
        routes.currentRouteIndex(3); // Statistics or next available
        return true;
      }
      
      // New item shortcuts
      if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.keyN) {
        _handleNewItem();
        return true;
      }
      
      // Search shortcut
      if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.keyF) {
        _focusSearchField(context);
        return true;
      }
      
      // Save shortcut
      if (isCtrlPressed && event.logicalKey == LogicalKeyboardKey.keyS) {
        _handleSave();
        return true;
      }
      
      // Close panel shortcut (Escape)
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        if (routes.panels().isNotEmpty) {
          routes.closePanel(routes.panels().last);
          return true;
        }
      }
      
      return false;
    });
  }
  
  /// Handle creating new item based on current route
  static void _handleNewItem() {
    final currentRoute = routes.currentRouteIndex();
    
    switch (currentRoute) {
      case 1: // Calendar/Appointments
        openAppointment();
        break;
      case 2: // Patients
        openPatient();
        break;
      case 3: // Statistics or Doctors depending on permissions
        if (localAuth.hasPermission('doctors')) {
          openDoctor();
        }
        break;
      default:
        break;
    }
  }
  
  /// Focus search field in current screen
  static void _focusSearchField(BuildContext context) {
    // Find search field in current route and focus it
    final searchField = FocusTraversalGroup.of(context).findFirstFocus();
    if (searchField != null) {
      searchField.requestFocus();
    }
  }
  
  /// Handle save operation for current panel
  static void _handleSave() {
    if (routes.panels().isEmpty) return;
    
    final currentPanel = routes.panels().last;
    final item = currentPanel.item;
    
    if (item is Patient) {
      patients.set(item);
    } else if (item is Appointment) {
      appointments.set(item);
    } else if (item is Doctor) {
      doctors.set(item);
    }
  }
  
  /// Get keyboard shortcut help text
  static List<KeyboardShortcutHelp> getShortcutHelp() {
    return [
      KeyboardShortcutHelp(
        keys: 'Ctrl + 1-4',
        description: 'Navigate between main screens',
      ),
      KeyboardShortcutHelp(
        keys: 'Ctrl + N',
        description: 'Create new item in current screen',
      ),
      KeyboardShortcutHelp(
        keys: 'Ctrl + F',
        description: 'Focus search field',
      ),
      KeyboardShortcutHelp(
        keys: 'Ctrl + S',
        description: 'Save current item',
      ),
      KeyboardShortcutHelp(
        keys: 'Escape',
        description: 'Close current panel',
      ),
    ];
  }
}

/// Keyboard shortcut help item
class KeyboardShortcutHelp {
  final String keys;
  final String description;
  
  KeyboardShortcutHelp({
    required this.keys,
    required this.description,
  });
}
