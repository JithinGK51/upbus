import 'package:flutter/material.dart';
import '../services/background_location_service.dart';
import '../config/theme.dart';

class BackgroundServiceScreen extends StatefulWidget {
  const BackgroundServiceScreen({super.key});

  @override
  State<BackgroundServiceScreen> createState() => _BackgroundServiceScreenState();
}

class _BackgroundServiceScreenState extends State<BackgroundServiceScreen> {
  final BackgroundLocationService _backgroundLocationService = BackgroundLocationService();
  Map<String, dynamic> _serviceStatus = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadServiceStatus();
  }

  Future<void> _loadServiceStatus() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final status = await _backgroundLocationService.getBackgroundTrackingStatus();
      setState(() {
        _serviceStatus = status;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading service status: ${e.toString()}'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _requestBatteryOptimizationBypass() async {
    try {
      await _backgroundLocationService.requestBatteryOptimizationBypass();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Battery optimization settings opened. Please disable optimization for this app.'),
            backgroundColor: AppTheme.info,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening battery optimization settings: ${e.toString()}'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  Future<void> _refreshStatus() async {
    await _loadServiceStatus();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    final padding = isSmallScreen ? 12.0 : 16.0;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Background Service Management'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshStatus,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Service Status Card
                    _buildStatusCard(),
                    SizedBox(height: padding),
                    
                    // Battery Optimization Card
                    _buildBatteryOptimizationCard(),
                    SizedBox(height: padding),
                    
                    // Auto-start Instructions Card
                    _buildAutoStartInstructionsCard(),
                    SizedBox(height: padding),
                    
                    // Troubleshooting Card
                    _buildTroubleshootingCard(),
                    SizedBox(height: padding),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatusCard() {
    final isEnabled = _serviceStatus['isEnabled'] ?? false;
    final isServiceRunning = _serviceStatus['isServiceRunning'] ?? false;
    final vehicleNumber = _serviceStatus['vehicleNumber'] ?? 'Not assigned';
    final tripId = _serviceStatus['tripId'] ?? 'Not assigned';

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isEnabled ? Icons.check_circle : Icons.cancel,
                  color: isEnabled ? AppTheme.success : AppTheme.error,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Service Status',
                    style: Theme.of(context).textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatusRow('Background Tracking', isEnabled ? 'Active' : 'Inactive', isEnabled),
            _buildStatusRow('Android Service', isServiceRunning ? 'Running' : 'Stopped', isServiceRunning),
            _buildStatusRow('Vehicle Number', vehicleNumber, vehicleNumber != 'Not assigned'),
            _buildStatusRow('Trip ID', tripId, tripId != 'Not assigned'),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String label, String value, bool isPositive) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isPositive ? AppTheme.success : AppTheme.error,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBatteryOptimizationCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.battery_charging_full,
                  color: AppTheme.warning,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Battery Optimization',
                    style: Theme.of(context).textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'To ensure reliable background operation, disable battery optimization for this app.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _requestBatteryOptimizationBypass,
                icon: const Icon(Icons.settings),
                label: const Text('Open Battery Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoStartInstructionsCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.power_settings_new,
                  color: AppTheme.info,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Auto-start Instructions',
                    style: Theme.of(context).textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'For some devices, you may need to manually enable auto-start permissions:',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            _buildInstructionStep('1', 'Go to device Settings > Apps'),
            _buildInstructionStep('2', 'Find "KSRTC Driver App"'),
            _buildInstructionStep('3', 'Enable "Auto-start" or "Allow background activity"'),
            _buildInstructionStep('4', 'Disable battery optimization for the app'),
            _buildInstructionStep('5', 'Allow all permissions when prompted'),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructionStep(String number, String instruction) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppTheme.primaryGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              instruction,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTroubleshootingCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.build,
                  color: AppTheme.primaryYellow,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Troubleshooting',
                    style: Theme.of(context).textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTroubleshootingItem(
              'Service stops unexpectedly',
              'Check battery optimization settings and auto-start permissions',
            ),
            _buildTroubleshootingItem(
              'Location not updating',
              'Ensure location permissions are granted and GPS is enabled',
            ),
            _buildTroubleshootingItem(
              'App not starting on boot',
              'Enable auto-start permissions in device settings',
            ),
            _buildTroubleshootingItem(
              'High battery usage',
              'This is normal for continuous location tracking',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTroubleshootingItem(String issue, String solution) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            issue,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.error,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            solution,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
