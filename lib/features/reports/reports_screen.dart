import 'dart:io';
import 'package:apexo/common_widgets/button_styles.dart';
import 'package:apexo/features/doctors/doctors_store.dart';
import 'package:apexo/features/patients/patients_store.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:apexo/services/local_reporting.dart';
import 'package:apexo/services/localization/locale.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

/// Reports Screen for generating and viewing reports
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({Key? key}) : super(key: key);

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _isLoading = false;
  String _statusMessage = '';
  bool _isSuccess = false;
  File? _generatedReport;
  
  // Filter values
  final _startDateController = DatePickerController();
  final _endDateController = DatePickerController();
  String? _selectedDoctorId;
  String? _selectedPatientId;
  int _selectedReportType = 0;
  
  @override
  void initState() {
    super.initState();
    
    // Set default date range to current month
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0);
    
    _startDateController.selectedDate = startOfMonth;
    _endDateController.selectedDate = endOfMonth;
  }
  
  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }
  
  /// Generate selected report
  Future<void> _generateReport() async {
    if (_startDateController.selectedDate == null || _endDateController.selectedDate == null) {
      setState(() {
        _isSuccess = false;
        _statusMessage = 'Please select a date range';
      });
      return;
    }
    
    setState(() {
      _isLoading = true;
      _statusMessage = 'Generating report...';
      _isSuccess = false;
      _generatedReport = null;
    });
    
    try {
      File? report;
      
      switch (_selectedReportType) {
        case 0: // Financial Report
          report = await localReporting.generateFinancialReport(
            startDate: _startDateController.selectedDate!,
            endDate: _endDateController.selectedDate!,
            doctorId: _selectedDoctorId,
          );
          break;
        case 1: // Patient Report
          if (_selectedPatientId == null) {
            setState(() {
              _isLoading = false;
              _isSuccess = false;
              _statusMessage = 'Please select a patient';
            });
            return;
          }
          
          report = await localReporting.generatePatientReport(
            patientId: _selectedPatientId!,
            startDate: _startDateController.selectedDate,
            endDate: _endDateController.selectedDate,
          );
          break;
        case 2: // Clinic Statistics Report
          report = await localReporting.generateClinicStatisticsReport(
            startDate: _startDateController.selectedDate!,
            endDate: _endDateController.selectedDate!,
          );
          break;
      }
      
      setState(() {
        _isLoading = false;
        _isSuccess = report != null;
        _statusMessage = report != null 
            ? 'Report generated successfully' 
            : 'Failed to generate report';
        _generatedReport = report;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _statusMessage = 'Error generating report: $e';
      });
    }
  }
  
  /// Open generated report
  Future<void> _openReport() async {
    if (_generatedReport == null) return;
    
    try {
      final uri = Uri.file(_generatedReport!.path);
      await launchUrl(uri);
    } catch (e) {
      setState(() {
        _isSuccess = false;
        _statusMessage = 'Error opening report: $e';
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(
        title: Text(txt('reports')),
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
            
            // Report configuration card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Generate Report',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildReportConfiguration(),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Generated report card
            if (_generatedReport != null)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Generated Report',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    _buildGeneratedReportInfo(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
  
  /// Build report configuration section
  Widget _buildReportConfiguration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Report type
        InfoLabel(
          label: 'Report Type',
          child: ComboBox<int>(
            value: _selectedReportType,
            items: [
              ComboBoxItem(
                value: 0,
                child: const Text('Financial Report'),
              ),
              ComboBoxItem(
                value: 1,
                child: const Text('Patient Report'),
              ),
              ComboBoxItem(
                value: 2,
                child: const Text('Clinic Statistics Report'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _selectedReportType = value;
                  // Reset filters when changing report type
                  if (value != 1) _selectedPatientId = null;
                });
              }
            },
          ),
        ),
        
        const SizedBox(height: 10),
        
        // Date range
        Row(
          children: [
            Expanded(
              child: InfoLabel(
                label: 'Start Date',
                child: DatePicker(
                  controller: _startDateController,
                  header: 'Start Date',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InfoLabel(
                label: 'End Date',
                child: DatePicker(
                  controller: _endDateController,
                  header: 'End Date',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 10),
        
        // Doctor filter (for financial report)
        if (_selectedReportType == 0)
          InfoLabel(
            label: 'Doctor (Optional)',
            child: ComboBox<String?>(
              value: _selectedDoctorId,
              placeholder: const Text('All Doctors'),
              items: [
                const ComboBoxItem(
                  value: null,
                  child: Text('All Doctors'),
                ),
                ...doctors.present.values.map((doctor) => ComboBoxItem(
                  value: doctor.id,
                  child: Text(doctor.title),
                )),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedDoctorId = value;
                });
              },
            ),
          ),
          
        // Patient filter (for patient report)
        if (_selectedReportType == 1)
          InfoLabel(
            label: 'Patient',
            child: ComboBox<String?>(
              value: _selectedPatientId,
              placeholder: const Text('Select Patient'),
              isExpanded: true,
              items: patients.present.values.map((patient) => ComboBoxItem(
                value: patient.id,
                child: Text(patient.title),
              )).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedPatientId = value;
                });
              },
            ),
          ),
          
        const SizedBox(height: 20),
        
        // Generate button
        FilledButton(
          onPressed: _isLoading ? null : _generateReport,
          child: _isLoading
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: ProgressRing(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Generating...'),
                  ],
                )
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.pdf),
                    SizedBox(width: 8),
                    Text('Generate Report'),
                  ],
                ),
        ),
      ],
    );
  }
  
  /// Build generated report info section
  Widget _buildGeneratedReportInfo() {
    if (_generatedReport == null) return const SizedBox();
    
    final fileName = _generatedReport!.path.split('/').last;
    final fileSize = (_generatedReport!.lengthSync() / 1024).toStringAsFixed(1);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoBar(
          title: const Text('Report Generated'),
          content: Text('File: $fileName ($fileSize KB)'),
          severity: InfoBarSeverity.success,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            FilledButton(
              onPressed: _openReport,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(FluentIcons.open_file),
                  SizedBox(width: 8),
                  Text('Open Report'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
