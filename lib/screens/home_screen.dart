import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/firebase_service.dart';
import '../services/location_service.dart';
import '../config/theme.dart';
import 'history_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  final String vehicleNumber;
  final Trip trip;

  const HomeScreen({
    super.key,
    required this.vehicleNumber,
    required this.trip,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final LocationService _locationService = LocationService();
  bool _isJourneyStarted = false;
  String? _tripId;
  bool _isLoading = false;

  @override
  void dispose() {
    if (_isJourneyStarted) {
      _stopJourney();
    }
    super.dispose();
  }

  // Start journey
  Future<void> _startJourney() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Start a new trip in Firebase
      final tripId = await _firebaseService.startTrip(widget.vehicleNumber, widget.trip);
      _tripId = tripId;

      // Start location tracking
      await _locationService.startTracking(widget.vehicleNumber, tripId);

      setState(() {
        _isJourneyStarted = true;
        _isLoading = false;
      });

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Journey started! Location tracking is active.'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to start journey: ${e.toString()}'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  // Stop journey
  Future<void> _stopJourney() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Stop location tracking
      await _locationService.stopTracking();

      setState(() {
        _isJourneyStarted = false;
        _tripId = null;
        _isLoading = false;
      });

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Journey completed! Location tracking stopped.'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to stop journey: ${e.toString()}'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    }
  }

  // Logout
  void _logout() {
    // Stop journey if active
    if (_isJourneyStarted) {
      _stopJourney().then((_) {
        // Navigate to login screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      });
    } else {
      // Navigate to login screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  // View history
  void _viewHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HistoryScreen(vehicleNumber: widget.vehicleNumber),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Format date
    final formattedDate = DateFormat('dd MMM yyyy').format(
      DateTime.parse(widget.trip.assignedDate),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('KSRTC Driver App'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _viewHistory,
            tooltip: 'View History',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Vehicle info
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.directions_bus_rounded,
                            size: 24,
                            color: AppTheme.primaryGreen,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.vehicleNumber,
                            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                      const Divider(),
                      // Trip details
                      Text(
                        widget.trip.routeName,
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              color: AppTheme.primaryYellow,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 20,
                            color: AppTheme.accentGreen,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.trip.source,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.location_on,
                            size: 20,
                            color: AppTheme.error,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.trip.destination,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          // Departure time
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  size: 20,
                                  color: AppTheme.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.trip.departTime,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          // Date
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today,
                                  size: 20,
                                  color: AppTheme.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formattedDate,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              
              // Journey status
              if (_isJourneyStarted) ...[                
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.success),
                  ),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.location_on,
                            color: AppTheme.success,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Journey in Progress',
                            style: TextStyle(
                              color: AppTheme.success,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your location is being tracked and sent to the server every 3 seconds.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
              
              // Start/Stop journey button
              SizedBox(
                height: 50,
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(),
                      )
                    : ElevatedButton(
                        onPressed: _isJourneyStarted ? _stopJourney : _startJourney,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isJourneyStarted
                              ? AppTheme.error
                              : AppTheme.success,
                        ),
                        child: Text(
                          _isJourneyStarted ? 'END JOURNEY' : 'START JOURNEY',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
              ),
              
              const Spacer(),
              
              // Footer
              const Text(
                '© 2023 KSRTC. All rights reserved.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}