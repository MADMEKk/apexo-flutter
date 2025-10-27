import 'package:apexo/services/archived.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/utils/demo_generator.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/core/offline_store.dart';

import 'patient_model.dart';

class Patients extends OfflineStore<Patient> {
  Patients()
      : super(
          modeling: Patient.fromJson,
          tableName: patientsTable,
          isDemo: launch.isDemo,
          showArchived: showArchived,
        );

  @override
  init() {
    super.init();
    
    // Load demo data if in demo mode
    if (launch.isDemo && docs.isEmpty) {
      setAll(demoPatients(100));
    }
  }

  List<String> get allTags {
    return Set<String>.from(present.values.expand((doc) => doc.tags)).toList();
  }

  /// Get patients by name search
  List<Patient> searchByName(String query) {
    if (query.isEmpty) return present.values.toList();
    
    return present.values.where((patient) {
      return patient.title.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }

  /// Get patients by tag
  List<Patient> getByTag(String tag) {
    return present.values.where((patient) {
      return patient.tags.contains(tag);
    }).toList();
  }
}

final patients = Patients();
