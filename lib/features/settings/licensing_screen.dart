import 'package:apexo/common_widgets/button_styles.dart';
import 'package:apexo/services/licensing.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:apexo/services/localization/locale.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:intl/intl.dart';

/// Licensing Screen for managing software licenses
class LicensingScreen extends StatefulWidget {
  const LicensingScreen({Key? key}) : super(key: key);

  @override
  State<LicensingScreen> createState() => _LicensingScreenState();
}

class _LicensingScreenState extends State<LicensingScreen> {
  final TextEditingController _licenseKeyController = TextEditingController();
  final TextEditingController _clinicNameController = TextEditingController();
  String _activationMessage = '';
  bool _activationSuccess = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _clinicNameController.text = licensing.clinicName;
  }

  @override
  void dispose() {
    _licenseKeyController.dispose();
    _clinicNameController.dispose();
    super.dispose();
  }

  /// Format date from timestamp
  String _formatDate(int timestamp) {
    if (timestamp == 0) return 'Never';
    return DateFormat('MMM dd, yyyy').format(
      DateTime.fromMillisecondsSinceEpoch(timestamp),
    );
  }

  /// Get license type display name
  String _getLicenseTypeDisplay(String type) {
    switch (type) {
      case 'trial':
        return 'Trial';
      case 'single':
        return 'Single Clinic';
      case 'standard':
        return 'Standard';
      case 'professional':
        return 'Professional';
      case 'enterprise':
        return 'Enterprise';
      default:
        return 'Unknown';
    }
  }

  /// Activate license
  Future<void> _activateLicense() async {
    if (_licenseKeyController.text.isEmpty) {
      setState(() {
        _activationMessage = 'Please enter a license key';
        _activationSuccess = false;
      });
      return;
    }

    if (_clinicNameController.text.isEmpty) {
      setState(() {
        _activationMessage = 'Please enter a clinic name';
        _activationSuccess = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _activationMessage = '';
    });

    try {
      final success = await licensing.activateLicense(
        _licenseKeyController.text,
        _clinicNameController.text,
      );

      setState(() {
        _isLoading = false;
        _activationSuccess = success;
        _activationMessage = success
            ? 'License activated successfully'
            : 'Failed to activate license. Please check your license key.';
      });

      if (success) {
        _licenseKeyController.clear();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _activationSuccess = false;
        _activationMessage = 'Error activating license: $e';
      });
    }
  }

  /// Deactivate license
  Future<void> _deactivateLicense() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Deactivate License'),
        content: const Text(
          'Are you sure you want to deactivate your license? '
          'This will revert to trial mode if available.',
        ),
        actions: [
          Button(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          FilledButton(
            child: const Text('Deactivate'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (result == true) {
      setState(() {
        _isLoading = true;
      });

      await licensing.deactivateLicense();

      setState(() {
        _isLoading = false;
        _activationSuccess = true;
        _activationMessage = 'License deactivated successfully';
      });
    }
  }

  /// Generate a demo license for testing
  Future<void> _generateDemoLicense() async {
    if (!localAuth.isAdmin) return;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        String licenseType = LicensingService.typeSingle;
        int duration = 365;
        int maxUsers = 5;

        return ContentDialog(
          title: const Text('Generate Demo License'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This is for demonstration purposes only. '
                'In a production environment, licenses would be issued by a license server.',
              ),
              const SizedBox(height: 20),
              InfoLabel(
                label: 'License Type',
                child: ComboBox<String>(
                  value: licenseType,
                  items: [
                    LicensingService.typeSingle,
                    LicensingService.typeStandard,
                    LicensingService.typeProfessional,
                    LicensingService.typeEnterprise,
                  ].map((type) => ComboBoxItem<String>(
                    value: type,
                    child: Text(_getLicenseTypeDisplay(type)),
                  )).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      licenseType = value;
                    }
                  },
                ),
              ),
              const SizedBox(height: 10),
              InfoLabel(
                label: 'Duration (days)',
                child: NumberBox<int>(
                  value: duration,
                  min: 0,
                  max: 3650,
                  onChanged: (value) {
                    if (value != null) {
                      duration = value;
                    }
                  },
                  mode: SpinButtonPlacementMode.inline,
                ),
              ),
              const SizedBox(height: 10),
              InfoLabel(
                label: 'Max Users',
                child: NumberBox<int>(
                  value: maxUsers,
                  min: 1,
                  max: 100,
                  onChanged: (value) {
                    if (value != null) {
                      maxUsers = value;
                    }
                  },
                  mode: SpinButtonPlacementMode.inline,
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
              child: const Text('Generate'),
              onPressed: () => Navigator.pop(context, {
                'type': licenseType,
                'duration': duration,
                'maxUsers': maxUsers,
              }),
            ),
          ],
        );
      },
    );

    if (result != null) {
      final demoLicense = licensing.generateDemoLicense(
        result['type'],
        result['duration'],
        result['maxUsers'],
      );

      if (demoLicense.isNotEmpty) {
        _licenseKeyController.text = demoLicense;
        _clinicNameController.text = 'Demo Clinic';
        
        setState(() {
          _activationMessage = 'Demo license generated. Click Activate to use it.';
          _activationSuccess = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(
        title: Text(txt('licensing')),
      ),
      content: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // License Status Card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'License Status',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildLicenseStatusInfo(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // License Activation Card
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'License Activation',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildLicenseActivationForm(),
                ],
              ),
            ),

            // Admin Tools (only visible to admins)
            if (localAuth.isAdmin) ...[
              const SizedBox(height: 20),
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Administrator Tools',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    _buildAdminTools(),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Build license status information
  Widget _buildLicenseStatusInfo() {
    final isExpired = licensing.isExpired;
    final isExpiringSoon = licensing.isExpiringSoon;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // License status indicator
        if (!licensing.isActivated)
          const InfoBar(
            title: Text('No License'),
            content: Text('Your software is not licensed. Please activate a license.'),
            severity: InfoBarSeverity.warning,
          )
        else if (isExpired)
          const InfoBar(
            title: Text('License Expired'),
            content: Text('Your license has expired. Please renew your license.'),
            severity: InfoBarSeverity.error,
          )
        else if (isExpiringSoon)
          InfoBar(
            title: const Text('License Expiring Soon'),
            content: Text('Your license will expire in ${licensing.daysRemaining} days.'),
            severity: InfoBarSeverity.warning,
          )
        else
          const InfoBar(
            title: Text('License Active'),
            content: Text('Your software is properly licensed.'),
            severity: InfoBarSeverity.success,
          ),
          
        const SizedBox(height: 20),
        
        // License details
        _buildInfoRow('License Type', _getLicenseTypeDisplay(licensing.licenseType)),
        _buildInfoRow('Clinic Name', licensing.clinicName),
        _buildInfoRow('Expiration Date', _formatDate(licensing.expirationDate)),
        _buildInfoRow('Max Users', licensing.maxUsers > 0 ? licensing.maxUsers.toString() : 'Unlimited'),
        _buildInfoRow('Hardware ID', licensing.hardwareId),
        
        const SizedBox(height: 20),
        
        // Deactivate button
        if (licensing.isActivated)
          Button(
            style: warningButtonStyle,
            onPressed: _deactivateLicense,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(FluentIcons.remove_from_shopping_list),
                SizedBox(width: 8),
                Text('Deactivate License'),
              ],
            ),
          ),
      ],
    );
  }

  /// Build license activation form
  Widget _buildLicenseActivationForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Activation message
        if (_activationMessage.isNotEmpty)
          InfoBar(
            title: Text(_activationSuccess ? 'Success' : 'Error'),
            content: Text(_activationMessage),
            severity: _activationSuccess ? InfoBarSeverity.success : InfoBarSeverity.error,
          ),
          
        const SizedBox(height: 10),
        
        // License key field
        InfoLabel(
          label: 'License Key',
          child: TextBox(
            controller: _licenseKeyController,
            placeholder: 'Enter your license key',
            maxLines: 3,
          ),
        ),
        
        const SizedBox(height: 10),
        
        // Clinic name field
        InfoLabel(
          label: 'Clinic Name',
          child: TextBox(
            controller: _clinicNameController,
            placeholder: 'Enter your clinic name',
          ),
        ),
        
        const SizedBox(height: 20),
        
        // Activate button
        FilledButton(
          onPressed: _isLoading ? null : _activateLicense,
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
                    Text('Activating...'),
                  ],
                )
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.activation),
                    SizedBox(width: 8),
                    Text('Activate License'),
                  ],
                ),
        ),
      ],
    );
  }

  /// Build admin tools section
  Widget _buildAdminTools() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InfoBar(
          title: Text('Administrator Tools'),
          content: Text(
            'These tools are only available to administrators. '
            'Use them for testing and demonstration purposes only.',
          ),
          severity: InfoBarSeverity.info,
        ),
        
        const SizedBox(height: 20),
        
        // Generate demo license button
        Button(
          onPressed: _generateDemoLicense,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(FluentIcons.build_queue),
              SizedBox(width: 8),
              Text('Generate Demo License'),
            ],
          ),
        ),
      ],
    );
  }

  /// Build info row for license details
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
