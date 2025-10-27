import 'package:apexo/app/app.dart';
import 'package:apexo/services/local_backup.dart';
import 'package:apexo/services/licensing.dart';
import 'package:apexo/services/system_tray_service.dart';
import 'package:apexo/utils/init_stores.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

void main() async {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set up logging
  Logger.root.onRecord.listen((record) {
    // ignore: avoid_print
    print('>>> ${record.level.name}: ${record.time}: ${record.message}');
  });

  // Initialize stores
  initializeStores();
  
  // Initialize services
  await licensing.initialize();
  await localBackup.initialize();
  
  // Initialize system tray for Windows
  await systemTrayService.initialize();

  // Set system UI style
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  // Run the app
  runApp(const ApexoApp());
}
