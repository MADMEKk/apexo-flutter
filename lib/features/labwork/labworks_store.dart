import 'package:apexo/services/archived.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/utils/demo_generator.dart';
import 'package:apexo/utils/constants.dart';
import 'package:apexo/core/offline_store.dart';

import 'labwork_model.dart';

class Labworks extends OfflineStore<Labwork> {
  Labworks()
      : super(
          modeling: Labwork.fromJson,
          tableName: labworkTable,
          isDemo: launch.isDemo,
          showArchived: showArchived,
        );

  @override
  init() {
    super.init();
    
    // Load demo data if in demo mode
    if (launch.isDemo && docs.isEmpty) {
      setAll(demoLabworks(25));
    }
  }

  List<String> get allLabs {
    Set<String> labs = {};
    for (var doc in docs.values) {
      labs.add(doc.lab);
    }
    return labs.toList();
  }

  List<String> get allPhones {
    Set<String> phones = {};
    for (var doc in docs.values) {
      phones.add(doc.phoneNumber);
    }
    return phones.toList();
  }

  String? getPhoneNumber(String lab) {
    for (var doc in docs.values) {
      if (doc.lab == lab) {
        return doc.phoneNumber;
      }
    }
    return null;
  }
  
  /// Get labworks by patient ID
  List<Labwork> getByPatientId(String patientId) {
    return present.values.where((labwork) => labwork.patientID == patientId).toList();
  }
  
  /// Get labworks by doctor ID
  List<Labwork> getByDoctorId(String doctorId) {
    return present.values.where((labwork) => labwork.doctorID == doctorId).toList();
  }
  
  /// Get delivered labworks
  List<Labwork> get delivered {
    return present.values.where((labwork) => labwork.delivered).toList();
  }
  
  /// Get undelivered labworks
  List<Labwork> get undelivered {
    return present.values.where((labwork) => !labwork.delivered).toList();
  }
  
  /// Get paid labworks
  List<Labwork> get paid {
    return present.values.where((labwork) => labwork.paid).toList();
  }
  
  /// Get unpaid labworks
  List<Labwork> get unpaid {
    return present.values.where((labwork) => !labwork.paid).toList();
  }
  
  /// Get labworks by date range
  List<Labwork> getByDateRange(DateTime start, DateTime end) {
    return present.values.where((labwork) {
      return labwork.date.isAfter(start.subtract(Duration(days: 1))) &&
             labwork.date.isBefore(end.add(Duration(days: 1)));
    }).toList();
  }
  
  /// Search labworks by lab name
  List<Labwork> searchByLab(String query) {
    if (query.isEmpty) return present.values.toList();
    
    return present.values.where((labwork) {
      return labwork.lab.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }
}

final labworks = Labworks();
