import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart';

/// Script to build offline installer package for Apexo Clinic Management System
void main() async {
  print('Building Apexo Offline Installer...');
  
  // Get project root directory
  final scriptFile = File(Platform.script.toFilePath());
  final projectRoot = path.dirname(path.dirname(scriptFile.path));
  
  // Read version from pubspec.yaml
  final pubspecFile = File(path.join(projectRoot, 'pubspec.yaml'));
  final pubspecContent = await pubspecFile.readAsString();
  final pubspec = loadYaml(pubspecContent);
  final version = pubspec['version'];
  
  print('Building version $version');
  
  // Create dist directory if it doesn't exist
  final distDir = Directory(path.join(projectRoot, 'dist'));
  if (!await distDir.exists()) {
    await distDir.create();
  }
  
  // Build Windows version
  await _buildWindows(projectRoot, version, distDir.path);
  
  print('Build completed successfully!');
}

/// Build Windows installer
Future<void> _buildWindows(String projectRoot, String version, String distDir) async {
  print('Building Windows version...');
  
  // Run Flutter build command
  final buildResult = await Process.run(
    'flutter',
    ['build', 'windows', '--release'],
    workingDirectory: projectRoot,
  );
  
  if (buildResult.exitCode != 0) {
    print('Error building Windows version:');
    print(buildResult.stderr);
    exit(1);
  }
  
  print('Windows build completed. Creating installer package...');
  
  // Create installer directory
  final installerDir = Directory(path.join(projectRoot, 'installer', 'windows'));
  if (await installerDir.exists()) {
    await installerDir.delete(recursive: true);
  }
  await installerDir.create(recursive: true);
  
  // Copy build files
  final buildDir = Directory(path.join(projectRoot, 'build', 'windows', 'runner', 'Release'));
  final files = await buildDir.list(recursive: true).toList();
  
  for (final file in files) {
    if (file is File) {
      final relativePath = path.relative(file.path, from: buildDir.path);
      final targetPath = path.join(installerDir.path, 'app', relativePath);
      final targetDir = Directory(path.dirname(targetPath));
      
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
      
      await file.copy(targetPath);
    }
  }
  
  // Create installer resources
  await _createInstallerResources(installerDir.path, version);
  
  // Create ZIP archive
  final zipFile = path.join(distDir, 'apexo_windows_offline_$version.zip');
  final encoder = ZipFileEncoder();
  encoder.create(zipFile);
  await encoder.addDirectory(Directory(installerDir.path));
  encoder.close();
  
  print('Windows installer package created: $zipFile');
}

/// Create installer resources
Future<void> _createInstallerResources(String installerDir, String version) async {
  // Create README.txt
  final readmeFile = File(path.join(installerDir, 'README.txt'));
  await readmeFile.writeAsString('''
Apexo Clinic Management System
Version $version
Offline Desktop Edition

INSTALLATION INSTRUCTIONS
------------------------
1. Extract all files from this archive
2. Run the "install.bat" file
3. Follow the on-screen instructions
4. After installation, you can launch Apexo from the Start Menu

SYSTEM REQUIREMENTS
------------------
- Windows 10 or later (64-bit)
- 4GB RAM minimum
- 500MB free disk space
- 1280x720 screen resolution minimum

For support, please contact support@apexo.app
''');

  // Create install.bat
  final installBatFile = File(path.join(installerDir, 'install.bat'));
  await installBatFile.writeAsString('''
@echo off
echo Apexo Clinic Management System Installer
echo Version $version
echo.
echo This will install Apexo on your computer.
echo.
set /p INSTALL_DIR="Enter installation directory [C:\\Program Files\\Apexo]: "

if "%INSTALL_DIR%"=="" set INSTALL_DIR=C:\\Program Files\\Apexo

echo.
echo Installing to %INSTALL_DIR%...
echo.

if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"

xcopy /E /I /Y app\\* "%INSTALL_DIR%"

echo.
echo Creating shortcuts...
echo.

powershell -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%USERPROFILE%\\Desktop\\Apexo.lnk'); $s.TargetPath = '%INSTALL_DIR%\\apexo.exe'; $s.Save()"
powershell -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%APPDATA%\\Microsoft\\Windows\\Start Menu\\Programs\\Apexo.lnk'); $s.TargetPath = '%INSTALL_DIR%\\apexo.exe'; $s.Save()"

echo.
echo Installation completed successfully!
echo.
echo You can now launch Apexo from your Desktop or Start Menu.
echo.
pause
''');

  // Create uninstall.bat
  final uninstallBatFile = File(path.join(installerDir, 'app', 'uninstall.bat'));
  await uninstallBatFile.writeAsString('''
@echo off
echo Apexo Clinic Management System Uninstaller
echo Version $version
echo.
echo This will uninstall Apexo from your computer.
echo All data will be preserved in the AppData folder.
echo.
set /p CONFIRM="Are you sure you want to uninstall Apexo? (Y/N): "

if /i "%CONFIRM%" neq "Y" goto :end

echo.
echo Uninstalling Apexo...
echo.

del "%USERPROFILE%\\Desktop\\Apexo.lnk"
del "%APPDATA%\\Microsoft\\Windows\\Start Menu\\Programs\\Apexo.lnk"

echo.
echo Apexo has been uninstalled.
echo.
echo Your data is still preserved in %LOCALAPPDATA%\\Apexo
echo If you want to remove this data as well, delete this folder manually.
echo.
pause

:end
''');
}
