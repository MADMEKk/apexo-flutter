import 'package:apexo/core/observable.dart';
import 'package:apexo/services/archived.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/utils/demo_generator.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/core/offline_store.dart';

import 'appointment_model.dart';

class Appointments extends OfflineStore<Appointment> {
  Appointments()
      : super(
          modeling: Appointment.fromJson,
          tableName: appointmentsTable,
          isDemo: launch.isDemo,
          showArchived: showArchived,
        );

  Map<String, Map<String, List<Appointment>>> byPatient = {};
  Map<String, Map<String, List<Appointment>>> byDoctor = {};

  @override
  init() {
    super.init();

    observableMap.observe((_) => _allPrescriptions = null);
    observableMap.observe((_) {
      byPatient = {};
      byDoctor = {};
      for (var appointment in observableMap.values) {
        final patientID = appointment.patientID ?? "";
        final isDone = appointment.isDone;
        final isUpcoming = appointment.date.isAfter(DateTime.now());
        final isPast = appointment.date.isBefore(DateTime.now());

        // build patient caches
        if (byPatient[patientID] == null) {
          byPatient[patientID] = {
            "upcoming": [],
            "done": [],
            "past": [],
            "all": [],
          };
        }
        byPatient[patientID]!["all"]!.add(appointment);
        if (isUpcoming) {
          byPatient[patientID]!["upcoming"]!.add(appointment);
        } else if (isDone) {
          byPatient[patientID]!["done"]!.add(appointment);
        } else if (isPast) {
          byPatient[patientID]!["past"]!.add(appointment);
        }

        // build doctor caches
        for (var doctorId in appointment.operatorsIDs) {
          if (byDoctor[doctorId] == null) {
            byDoctor[doctorId] = {
              "upcoming": [],
              "done": [],
              "past": [],
              "all": [],
            };
          }
          byDoctor[doctorId]!["all"]!.add(appointment);
          if (isUpcoming) {
            byDoctor[doctorId]!["upcoming"]!.add(appointment);
          } else if (isDone) {
              byDoctor[doctorId]!["done"]!.add(appointment);
          } else if (isPast) {
            byDoctor[doctorId]!["past"]!.add(appointment);
          }
        }
      }
    });

    // Load demo data if in demo mode
    if (launch.isDemo && docs.isEmpty) {
      setAll(demoAppointments(1000));
    }
  }

  final doctorId = ObservableState("");

  Map<String, Appointment> get filtered {
    if (doctorId().isEmpty) return present;
    return Map<String, Appointment>.fromEntries(
        present.entries.where((entry) => entry.value.operatorsIDs.contains(doctorId())));
  }

  List<String>? _allPrescriptions;
  List<String> get allPrescriptions {
    return _allPrescriptions ??= Set<String>.from(present.values.expand((doc) => doc.prescriptions)).toList();
  }

  /// Get appointments by date range
  List<Appointment> getByDateRange(DateTime start, DateTime end) {
    return present.values.where((appointment) {
      return appointment.date.isAfter(start.subtract(Duration(days: 1))) &&
             appointment.date.isBefore(end.add(Duration(days: 1)));
    }).toList();
  }

  /// Get upcoming appointments
  List<Appointment> get upcoming {
    final now = DateTime.now();
    return present.values.where((appointment) {
      return appointment.date.isAfter(now) && !appointment.isDone;
    }).toList();
  }

  /// Get past appointments
  List<Appointment> get past {
    final now = DateTime.now();
    return present.values.where((appointment) {
      return appointment.date.isBefore(now) || appointment.isDone;
    }).toList();
  }
}

final appointments = Appointments();
