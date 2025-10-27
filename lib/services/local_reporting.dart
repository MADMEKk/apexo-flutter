import 'dart:io';
import 'package:apexo/core/database_helper.dart';
import 'package:apexo/features/appointments/appointment_model.dart';
import 'package:apexo/features/appointments/appointments_store.dart';
import 'package:apexo/features/doctors/doctor_model.dart';
import 'package:apexo/features/doctors/doctors_store.dart';
import 'package:apexo/features/expenses/expense_model.dart';
import 'package:apexo/features/expenses/expenses_store.dart';
import 'package:apexo/features/patients/patient_model.dart';
import 'package:apexo/features/patients/patients_store.dart';
import 'package:apexo/utils/logger.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path/path.dart' as path;

/// Local Reporting Service for Offline Clinic Management System
class LocalReportingService {
  static final LocalReportingService _instance = LocalReportingService._internal();
  factory LocalReportingService() => _instance;
  
  LocalReportingService._internal();
  
  /// Generate financial report
  Future<File?> generateFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
    String? doctorId,
  }) async {
    try {
      final pdf = pw.Document();
      
      // Get data
      final appointmentsData = await _getAppointmentsData(startDate, endDate, doctorId);
      final expensesData = await _getExpensesData(startDate, endDate);
      
      // Calculate totals
      final totalRevenue = appointmentsData.fold<double>(0, (sum, item) => sum + item.paid);
      final totalExpenses = expensesData.fold<double>(0, (sum, item) => sum + item.amount);
      final profit = totalRevenue - totalExpenses;
      
      // Format dates
      final dateFormat = DateFormat('MMM dd, yyyy');
      final startDateStr = dateFormat.format(startDate);
      final endDateStr = dateFormat.format(endDate);
      
      // Get doctor name if specified
      String doctorName = 'All Doctors';
      if (doctorId != null) {
        final doctor = doctors.get(doctorId);
        if (doctor != null) {
          doctorName = doctor.title;
        }
      }
      
      // Build PDF
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              _buildReportHeader('Financial Report', '$startDateStr to $endDateStr', doctorName),
              pw.SizedBox(height: 20),
              _buildSummarySection(totalRevenue, totalExpenses, profit),
              pw.SizedBox(height: 20),
              _buildRevenueSection(appointmentsData),
              pw.SizedBox(height: 20),
              _buildExpensesSection(expensesData),
            ];
          },
        ),
      );
      
      // Save PDF
      return await _savePdf(pdf, 'financial_report_${DateFormat('yyyy_MM_dd').format(DateTime.now())}.pdf');
    } catch (e, s) {
      logger('Error generating financial report: $e', s);
      return null;
    }
  }
  
  /// Generate patient report
  Future<File?> generatePatientReport({
    required String patientId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final patient = patients.get(patientId);
      if (patient == null) return null;
      
      final pdf = pw.Document();
      
      // Get appointments for patient
      List<Appointment> patientAppointments;
      if (startDate != null && endDate != null) {
        patientAppointments = appointments.present.values
            .where((app) => app.patientID == patientId)
            .where((app) => app.date.isAfter(startDate.subtract(const Duration(days: 1))) && 
                           app.date.isBefore(endDate.add(const Duration(days: 1))))
            .toList();
      } else {
        patientAppointments = appointments.present.values
            .where((app) => app.patientID == patientId)
            .toList();
      }
      
      // Sort appointments by date (newest first)
      patientAppointments.sort((a, b) => b.date.compareTo(a.date));
      
      // Format dates
      final dateFormat = DateFormat('MMM dd, yyyy');
      final startDateStr = startDate != null ? dateFormat.format(startDate) : 'All time';
      final endDateStr = endDate != null ? dateFormat.format(endDate) : 'Present';
      
      // Build PDF
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              _buildReportHeader('Patient Report', '$startDateStr to $endDateStr', patient.title),
              pw.SizedBox(height: 20),
              _buildPatientInfoSection(patient),
              pw.SizedBox(height: 20),
              _buildPatientAppointmentsSection(patientAppointments),
            ];
          },
        ),
      );
      
      // Save PDF
      return await _savePdf(pdf, 'patient_report_${patient.title.replaceAll(' ', '_')}_${DateFormat('yyyy_MM_dd').format(DateTime.now())}.pdf');
    } catch (e, s) {
      logger('Error generating patient report: $e', s);
      return null;
    }
  }
  
  /// Generate clinic statistics report
  Future<File?> generateClinicStatisticsReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final pdf = pw.Document();
      
      // Get data
      final appointmentsData = await _getAppointmentsData(startDate, endDate, null);
      final patientsData = await _getPatientsData(startDate, endDate);
      
      // Calculate statistics
      final totalAppointments = appointmentsData.length;
      final completedAppointments = appointmentsData.where((app) => app.isDone).length;
      final missedAppointments = appointmentsData.where((app) => !app.isDone && app.date.isBefore(DateTime.now())).length;
      final upcomingAppointments = appointmentsData.where((app) => !app.isDone && app.date.isAfter(DateTime.now())).length;
      final newPatients = patientsData.length;
      
      // Format dates
      final dateFormat = DateFormat('MMM dd, yyyy');
      final startDateStr = dateFormat.format(startDate);
      final endDateStr = dateFormat.format(endDate);
      
      // Build PDF
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              _buildReportHeader('Clinic Statistics Report', '$startDateStr to $endDateStr', 'All Doctors'),
              pw.SizedBox(height: 20),
              _buildClinicStatisticsSection(
                totalAppointments, 
                completedAppointments, 
                missedAppointments, 
                upcomingAppointments, 
                newPatients
              ),
              pw.SizedBox(height: 20),
              _buildAppointmentsBreakdownSection(appointmentsData),
            ];
          },
        ),
      );
      
      // Save PDF
      return await _savePdf(pdf, 'clinic_statistics_${DateFormat('yyyy_MM_dd').format(DateTime.now())}.pdf');
    } catch (e, s) {
      logger('Error generating clinic statistics report: $e', s);
      return null;
    }
  }
  
  /// Get appointments data
  Future<List<Appointment>> _getAppointmentsData(
    DateTime startDate,
    DateTime endDate,
    String? doctorId,
  ) async {
    List<Appointment> result = appointments.present.values
        .where((app) => app.date.isAfter(startDate.subtract(const Duration(days: 1))) && 
                        app.date.isBefore(endDate.add(const Duration(days: 1))))
        .toList();
    
    if (doctorId != null) {
      result = result.where((app) => app.operatorsIDs.contains(doctorId)).toList();
    }
    
    // Sort by date
    result.sort((a, b) => a.date.compareTo(b.date));
    
    return result;
  }
  
  /// Get expenses data
  Future<List<Expense>> _getExpensesData(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final result = expenses.present.values
        .where((exp) => DateTime.fromMillisecondsSinceEpoch(exp.date).isAfter(startDate.subtract(const Duration(days: 1))) && 
                        DateTime.fromMillisecondsSinceEpoch(exp.date).isBefore(endDate.add(const Duration(days: 1))))
        .toList();
    
    // Sort by date
    result.sort((a, b) => a.date.compareTo(b.date));
    
    return result;
  }
  
  /// Get patients data (new patients in date range)
  Future<List<Patient>> _getPatientsData(
    DateTime startDate,
    DateTime endDate,
  ) async {
    // In a real implementation, we would filter by creation date
    // For now, we'll just return all patients as a placeholder
    return patients.present.values.toList();
  }
  
  /// Build report header
  pw.Widget _buildReportHeader(String title, String dateRange, String filterName) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 24,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Date Range: $dateRange',
          style: const pw.TextStyle(
            fontSize: 14,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Filter: $filterName',
          style: const pw.TextStyle(
            fontSize: 14,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Generated: ${DateFormat('MMM dd, yyyy HH:mm').format(DateTime.now())}',
          style: const pw.TextStyle(
            fontSize: 12,
            color: PdfColors.grey700,
          ),
        ),
        pw.Divider(),
      ],
    );
  }
  
  /// Build summary section for financial report
  pw.Widget _buildSummarySection(double totalRevenue, double totalExpenses, double profit) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');
    
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Financial Summary',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _buildSummaryItem('Total Revenue', currencyFormat.format(totalRevenue), PdfColors.green700),
              _buildSummaryItem('Total Expenses', currencyFormat.format(totalExpenses), PdfColors.red700),
              _buildSummaryItem('Net Profit', currencyFormat.format(profit), profit >= 0 ? PdfColors.green700 : PdfColors.red700),
            ],
          ),
        ),
      ],
    );
  }
  
  /// Build summary item
  pw.Widget _buildSummaryItem(String label, String value, PdfColor color) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 12,
            color: PdfColors.grey700,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 16,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
  
  /// Build revenue section for financial report
  pw.Widget _buildRevenueSection(List<Appointment> appointments) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');
    final dateFormat = DateFormat('MMM dd, yyyy');
    
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Revenue Details',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(1),
            4: const pw.FlexColumnWidth(1),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildTableHeader('Date'),
                _buildTableHeader('Patient'),
                _buildTableHeader('Doctor'),
                _buildTableHeader('Price'),
                _buildTableHeader('Paid'),
              ],
            ),
            ...appointments.map((appointment) {
              final patient = patients.get(appointment.patientID ?? '');
              final doctorNames = appointment.operatorsIDs
                  .map((id) => doctors.get(id)?.title ?? 'Unknown')
                  .join(', ');
              
              return pw.TableRow(
                children: [
                  _buildTableCell(dateFormat.format(appointment.date)),
                  _buildTableCell(patient?.title ?? 'Unknown'),
                  _buildTableCell(doctorNames),
                  _buildTableCell(currencyFormat.format(appointment.price)),
                  _buildTableCell(currencyFormat.format(appointment.paid)),
                ],
              );
            }).toList(),
          ],
        ),
      ],
    );
  }
  
  /// Build expenses section for financial report
  pw.Widget _buildExpensesSection(List<Expense> expenses) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');
    final dateFormat = DateFormat('MMM dd, yyyy');
    
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Expenses Details',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(1),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildTableHeader('Date'),
                _buildTableHeader('Description'),
                _buildTableHeader('Amount'),
              ],
            ),
            ...expenses.map((expense) {
              return pw.TableRow(
                children: [
                  _buildTableCell(dateFormat.format(DateTime.fromMillisecondsSinceEpoch(expense.date))),
                  _buildTableCell(expense.description),
                  _buildTableCell(currencyFormat.format(expense.amount)),
                ],
              );
            }).toList(),
          ],
        ),
      ],
    );
  }
  
  /// Build patient info section
  pw.Widget _buildPatientInfoSection(Patient patient) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Patient Information',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _buildInfoRow('Name', patient.title),
              _buildInfoRow('Age', '${DateTime.now().year - patient.birth} years'),
              _buildInfoRow('Gender', patient.gender == 0 ? 'Female' : 'Male'),
              _buildInfoRow('Phone', patient.phone),
              _buildInfoRow('Email', patient.email),
              _buildInfoRow('Address', patient.address),
              _buildInfoRow('Tags', patient.tags.join(', ')),
              if (patient.notes.isNotEmpty) _buildInfoRow('Notes', patient.notes),
            ],
          ),
        ),
      ],
    );
  }
  
  /// Build patient appointments section
  pw.Widget _buildPatientAppointmentsSection(List<Appointment> appointments) {
    final currencyFormat = NumberFormat.currency(symbol: '\$');
    final dateFormat = DateFormat('MMM dd, yyyy');
    
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Appointment History',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(1),
            3: const pw.FlexColumnWidth(1),
            4: const pw.FlexColumnWidth(1),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildTableHeader('Date'),
                _buildTableHeader('Notes'),
                _buildTableHeader('Doctor'),
                _buildTableHeader('Price'),
                _buildTableHeader('Status'),
              ],
            ),
            ...appointments.map((appointment) {
              final doctorNames = appointment.operatorsIDs
                  .map((id) => doctors.get(id)?.title ?? 'Unknown')
                  .join(', ');
              
              return pw.TableRow(
                children: [
                  _buildTableCell(dateFormat.format(appointment.date)),
                  _buildTableCell(appointment.isDone ? appointment.postOpNotes : appointment.preOpNotes),
                  _buildTableCell(doctorNames),
                  _buildTableCell(currencyFormat.format(appointment.price)),
                  _buildTableCell(appointment.isDone ? 'Completed' : 'Pending'),
                ],
              );
            }).toList(),
          ],
        ),
      ],
    );
  }
  
  /// Build clinic statistics section
  pw.Widget _buildClinicStatisticsSection(
    int totalAppointments,
    int completedAppointments,
    int missedAppointments,
    int upcomingAppointments,
    int newPatients,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Clinic Statistics',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('Total Appointments', totalAppointments.toString(), PdfColors.blue700),
              _buildStatItem('Completed', completedAppointments.toString(), PdfColors.green700),
              _buildStatItem('Missed', missedAppointments.toString(), PdfColors.red700),
              _buildStatItem('Upcoming', upcomingAppointments.toString(), PdfColors.orange700),
              _buildStatItem('New Patients', newPatients.toString(), PdfColors.purple700),
            ],
          ),
        ),
      ],
    );
  }
  
  /// Build appointments breakdown section
  pw.Widget _buildAppointmentsBreakdownSection(List<Appointment> appointments) {
    // Group appointments by doctor
    final Map<String, int> appointmentsByDoctor = {};
    
    for (final appointment in appointments) {
      for (final doctorId in appointment.operatorsIDs) {
        final doctor = doctors.get(doctorId);
        if (doctor != null) {
          final doctorName = doctor.title;
          appointmentsByDoctor[doctorName] = (appointmentsByDoctor[doctorName] ?? 0) + 1;
        }
      }
    }
    
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Appointments by Doctor',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(3),
            1: const pw.FlexColumnWidth(1),
            2: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildTableHeader('Doctor'),
                _buildTableHeader('Count'),
                _buildTableHeader('Percentage'),
              ],
            ),
            ...appointmentsByDoctor.entries.map((entry) {
              final percentage = appointments.isNotEmpty
                  ? (entry.value / appointments.length * 100).toStringAsFixed(1)
                  : '0.0';
              
              return pw.TableRow(
                children: [
                  _buildTableCell(entry.key),
                  _buildTableCell(entry.value.toString()),
                  _buildTableCell('$percentage%'),
                ],
              );
            }).toList(),
          ],
        ),
      ],
    );
  }
  
  /// Build stat item
  pw.Widget _buildStatItem(String label, String value, PdfColor color) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 12,
            color: PdfColors.grey700,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 16,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
  
  /// Build info row
  pw.Widget _buildInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 100,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(value),
          ),
        ],
      ),
    );
  }
  
  /// Build table header
  pw.Widget _buildTableHeader(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }
  
  /// Build table cell
  pw.Widget _buildTableCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
      ),
    );
  }
  
  /// Save PDF to file
  Future<File> _savePdf(pw.Document pdf, String fileName) async {
    final output = await getApplicationDocumentsDirectory();
    final reportsDir = Directory(path.join(output.path, 'apexo_reports'));
    
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }
    
    final file = File(path.join(reportsDir.path, fileName));
    await file.writeAsBytes(await pdf.save());
    return file;
  }
}

// Global instance
final localReporting = LocalReportingService();
