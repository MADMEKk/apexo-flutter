import 'dart:io';
import 'package:apexo/common_widgets/button_styles.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:apexo/services/local_backup.dart';
import 'package:apexo/services/localization/locale.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;
import 'package:file_picker/file_picker.dart';

/// Backup Settings Screen for managing backups
class BackupScreen extends StatefulWidget {
  const BackupScreen({Key? key}) : super(key: key);

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _isLoading = false;
  String _statusMessage = '';
  bool _isSuccess = false;
  List<BackupInfo> _backups = [];
  
  @override
  void initState() {
    super.initState();
    _loadBackups();
  }
  
  /// Load backups from service
  Future<void> _loadBackups() async {
    setState(() {
      _backups = localBackup.backupHistory;
    });
  }
  
  /// Create a new backup
  Future<void> _createBackup() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) {
        final nameController = TextEditingController();
        final descriptionController = TextEditingController();
        
        return ContentDialog(
          title: const Text('Create Backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLabel(
                label: 'Backup Name (Optional)',
                child: TextBox(
                  controller: nameController,
                  placeholder: 'Enter backup name',
                ),
              ),
              const SizedBox(height: 10),
              InfoLabel(
                label: 'Description (Optional)',
                child: TextBox(
                  controller: descriptionController,
                  placeholder: 'Enter backup description',
                  maxLines: 3,
                ),
              ),
            ],
          ),
          actions: [
            Button(
              child: const Text('Cancel'),
              onPressed: () => Navigator.pop(context),
            ),
            FilledButton(
              child: const Text('Create Backup'),
              onPressed: () => Navigator.pop(context, {
                'name': nameController.text,
                'description': descriptionController.text,
              }),
            ),
          ],
        );
      },
    );
    
    if (result != null) {
      setState(() {
        _isLoading = true;
        _statusMessage = 'Creating backup...';
        _isSuccess = false;
      });
      
      try {
        final backup = await localBackup.createBackup(
          name: result['name']!.isNotEmpty ? result['name'] : null,
          description: result['description']!.isNotEmpty ? result['description'] : null,
        );
        
        setState(() {
          _isLoading = false;
          _isSuccess = backup != null;
          _statusMessage = backup != null 
              ? 'Backup created successfully' 
              : 'Failed to create backup';
          _loadBackups();
        });
      } catch (e) {
        setState(() {
          _isLoading = false;
          _isSuccess = false;
          _statusMessage = 'Error creating backup: $e';
        });
      }
    }
  }
  
  /// Restore from backup
  Future<void> _restoreBackup(BackupInfo backup) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Restore Backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Warning: Restoring a backup will replace all current data. '
              'This action cannot be undone.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text('Are you sure you want to restore this backup?'),
            const SizedBox(height: 10),
            InfoBar(
              title: Text('Backup: ${backup.name}'),
              content: Text('Created: ${backup.formattedDate}'),
              severity: InfoBarSeverity.info,
            ),
          ],
        ),
        actions: [
          Button(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          FilledButton(
            style: warningButtonStyle,
            child: const Text('Restore'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    
    if (result == true) {
      setState(() {
        _isLoading = true;
        _statusMessage = 'Restoring backup...';
        _isSuccess = false;
      });
      
      try {
        final success = await localBackup.restoreBackup(backup.filePath);
        
        setState(() {
          _isLoading = false;
          _isSuccess = success;
          _statusMessage = success 
              ? 'Backup restored successfully. Please restart the application.' 
              : 'Failed to restore backup';
        });
        
        if (success) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => ContentDialog(
              title: const Text('Restart Required'),
              content: const Text(
                'The backup has been restored successfully. '
                'You need to restart the application for the changes to take effect.',
              ),
              actions: [
                FilledButton(
                  child: const Text('OK'),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          );
          
          // In a real app, you might want to exit the app here
          // SystemNavigator.pop();
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
          _isSuccess = false;
          _statusMessage = 'Error restoring backup: $e';
        });
      }
    }
  }
  
  /// Delete a backup
  Future<void> _deleteBackup(BackupInfo backup) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Delete Backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to delete this backup?'),
            const SizedBox(height: 10),
            InfoBar(
              title: Text('Backup: ${backup.name}'),
              content: Text('Created: ${backup.formattedDate}'),
              severity: InfoBarSeverity.warning,
            ),
          ],
        ),
        actions: [
          Button(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          FilledButton(
            style: warningButtonStyle,
            child: const Text('Delete'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    
    if (result == true) {
      setState(() {
        _isLoading = true;
        _statusMessage = 'Deleting backup...';
        _isSuccess = false;
      });
      
      try {
        final success = await localBackup.deleteBackup(backup.filePath);
        
        setState(() {
          _isLoading = false;
          _isSuccess = success;
          _statusMessage = success 
              ? 'Backup deleted successfully' 
              : 'Failed to delete backup';
          _loadBackups();
        });
      } catch (e) {
        setState(() {
          _isLoading = false;
          _isSuccess = false;
          _statusMessage = 'Error deleting backup: $e';
        });
      }
    }
  }
  
  /// Import a backup
  Future<void> _importBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['apexobackup'],
        allowMultiple: false,
      );
      
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        
        if (file.path != null) {
          setState(() {
            _isLoading = true;
            _statusMessage = 'Importing backup...';
            _isSuccess = false;
          });
          
          // Get file info
          final filePath = file.path!;
          final fileInfo = File(filePath);
          final fileSize = await fileInfo.length();
          
          // Generate backup name
          final fileName = path.basenameWithoutExtension(filePath);
          final now = DateTime.now();
          final timestamp = now.millisecondsSinceEpoch;
          
          // Create backup info
          final backupInfo = BackupInfo(
            name: 'imported_$fileName',
            description: 'Imported backup',
            timestamp: timestamp,
            filePath: filePath,
            size: fileSize,
            isAutomatic: false,
          );
          
          // Add to backup history
          localBackup.backupHistory.add(backupInfo);
          
          setState(() {
            _isLoading = false;
            _isSuccess = true;
            _statusMessage = 'Backup imported successfully';
            _loadBackups();
          });
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _statusMessage = 'Error importing backup: $e';
      });
    }
  }
  
  /// Export a backup
  Future<void> _exportBackup(BackupInfo backup) async {
    try {
      final result = await FilePicker.platform.getDirectoryPath();
      
      if (result != null) {
        setState(() {
          _isLoading = true;
          _statusMessage = 'Exporting backup...';
          _isSuccess = false;
        });
        
        // Copy file to selected directory
        final sourceFile = File(backup.filePath);
        final targetPath = path.join(result, path.basename(backup.filePath));
        await sourceFile.copy(targetPath);
        
        setState(() {
          _isLoading = false;
          _isSuccess = true;
          _statusMessage = 'Backup exported successfully to $targetPath';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _statusMessage = 'Error exporting backup: $e';
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(
        title: Text(txt('backups')),
      ),
      content: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status message
            if (_statusMessage.isNotEmpty)
              InfoBar(
                title: Text(_isSuccess ? 'Success' : 'Status'),
                content: Text(_statusMessage),
                severity: _isSuccess ? InfoBarSeverity.success : InfoBarSeverity.info,
                isLong: true,
              ),
              
            const SizedBox(height: 20),
            
            // Backup settings card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Backup Settings',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildBackupSettings(),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Backup actions card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Backup Actions',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildBackupActions(),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Backup list card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Backup History',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildBackupList(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  /// Build backup settings section
  Widget _buildBackupSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Auto backup toggle
        ToggleSwitch(
          checked: localBackup.autoBackupEnabled,
          onChanged: (value) {
            setState(() {
              localBackup.autoBackupEnabled = value;
            });
          },
          content: const Text('Enable Automatic Backups'),
        ),
        
        const SizedBox(height: 10),
        
        // Auto backup frequency
        if (localBackup.autoBackupEnabled)
          Row(
            children: [
              const Text('Backup Frequency: '),
              const SizedBox(width: 10),
              SizedBox(
                width: 100,
                child: NumberBox<int>(
                  value: localBackup.autoBackupFrequency,
                  min: 1,
                  max: 90,
                  onChanged: (value) {
                    if (value != null && value >= 1) {
                      setState(() {
                        localBackup.autoBackupFrequency = value;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              const Text('days'),
            ],
          ),
          
        const SizedBox(height: 10),
        
        // Max backups
        Row(
          children: [
            const Text('Maximum Backups: '),
            const SizedBox(width: 10),
            SizedBox(
              width: 100,
              child: NumberBox<int>(
                value: localBackup.maxBackups,
                min: 1,
                max: 100,
                onChanged: (value) {
                  if (value != null && value >= 1) {
                    setState(() {
                      localBackup.maxBackups = value;
                    });
                  }
                },
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 10),
        
        // Last backup time
        Text(
          'Last Backup: ${localBackup.lastBackupTime > 0 ? DateFormat('MMM dd, yyyy HH:mm').format(DateTime.fromMillisecondsSinceEpoch(localBackup.lastBackupTime)) : 'Never'}',
        ),
      ],
    );
  }
  
  /// Build backup actions section
  Widget _buildBackupActions() {
    return Row(
      children: [
        FilledButton(
          onPressed: _isLoading ? null : _createBackup,
          child: Row(
            children: [
              const Icon(FluentIcons.save),
              const SizedBox(width: 8),
              Text(_isLoading ? 'Creating...' : 'Create Backup'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Button(
          onPressed: _isLoading ? null : _importBackup,
          child: Row(
            children: [
              const Icon(FluentIcons.import),
              const SizedBox(width: 8),
              const Text('Import Backup'),
            ],
          ),
        ),
      ],
    );
  }
  
  /// Build backup list section
  Widget _buildBackupList() {
    if (_backups.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Text('No backups available'),
        ),
      );
    }
    
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _backups.length,
      itemBuilder: (context, index) {
        final backup = _backups[index];
        return ListTile(
          title: Text(backup.name),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(backup.description),
              Text('${backup.formattedDate} • ${backup.formattedSize}'),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(FluentIcons.export),
                onPressed: _isLoading ? null : () => _exportBackup(backup),
                tooltip: 'Export',
              ),
              IconButton(
                icon: const Icon(FluentIcons.sync),
                onPressed: _isLoading ? null : () => _restoreBackup(backup),
                tooltip: 'Restore',
              ),
              IconButton(
                icon: const Icon(FluentIcons.delete),
                onPressed: _isLoading ? null : () => _deleteBackup(backup),
                tooltip: 'Delete',
              ),
            ],
          ),
          leading: Icon(
            backup.isAutomatic ? FluentIcons.auto_fill : FluentIcons.save,
            color: backup.isAutomatic ? Colors.blue : Colors.green,
          ),
        );
      },
    );
  }
}
