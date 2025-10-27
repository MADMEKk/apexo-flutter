import 'package:apexo/services/archived.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/utils/demo_generator.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/core/offline_store.dart';

import 'doctor_model.dart';

class Doctors extends OfflineStore<Doctor> {
  Doctors()
      : super(
          modeling: Doctor.fromJson,
          tableName: doctorsTable,
          isDemo: launch.isDemo,
          showArchived: showArchived,
        );

  @override
  init() {
    super.init();
    
    // Load demo data if in demo mode
    if (launch.isDemo && docs.isEmpty) {
      setAll(demoDoctors(5));
    }
  }

  Doctor? getByEmail(String email) {
    for (var member in present.values) {
      if (member.email == email) return member;
    }
    return null;
  }

  /// Get doctors by name search
  List<Doctor> searchByName(String query) {
    if (query.isEmpty) return present.values.toList();
    
    return present.values.where((doctor) {
      return doctor.title.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }

  /// Get active doctors (not locked)
  List<Doctor> get activeDoctors {
    return present.values.where((doctor) => !doctor.locked).toList();
  }
}

final doctors = Doctors();
