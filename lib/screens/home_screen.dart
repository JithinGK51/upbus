import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/firebase_service.dart';
import '../services/location_service.dart';
import '../services/background_location_service.dart';
import '../services/platform_channel_service.dart';
import '../services/api_service_node.dart';
import '../config/theme.dart';
import 'history_screen.dart';
import 'login_screen.dart';
import 'background_service_screen.dart';
import 'package:flutter/services.dart';

class HomeScreen extends StatefulWidget {
  final String vehicleNumber;
  final Trip? trip;

  const HomeScreen({
    super.key,
    required this.vehicleNumber,
    required this.trip,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final FirebaseService _firebaseService = FirebaseService();
  final LocationService _locationService = LocationService();
  final BackgroundLocationService _backgroundLocationService = BackgroundLocationService();
  bool _isJourneyStarted = false;
  String? _tripId;
  bool _isLoading = false;
  static const MethodChannel _channel = MethodChannel('com.example.driver_app2/notification_receiver');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // Clear any stale background tracking state on fresh app start
    _clearStaleBackgroundState();
    
    // Check if background tracking is already active
    _checkBackgroundTrackingStatus();
    
    // Set up notification receiver
    _setupNotificationReceiver();
  }
  
  // Clear stale background tracking state
  Future<void> _clearStaleBackgroundState() async {
    try {
      // Check if this is a fresh app start (no current journey)
      if (!_isJourneyStarted) {
        // Clear any existing background tracking that might be stale
        await _backgroundLocationService.stopBackgroundTracking();
        print('Cleared stale background tracking state');
      }
    } catch (e) {
      print('Error clearing stale background state: $e');
    }
  }
  
  void _setupNotificationReceiver() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'journeyStopped') {
        // Handle journey stopped from notification
        if (mounted && _isJourneyStarted) {
          setState(() {
            _isJourneyStarted = false;
            _tripId = null;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Journey stopped from notification'),
              backgroundColor: AppTheme.info,
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_isJourneyStarted) {
      _stopJourney();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        // App is going to background, ensure background tracking is active
        if (_isJourneyStarted && _tripId != null) {
          _startBackgroundTracking();
        }
        break;
      case AppLifecycleState.resumed:
        // App is back to foreground, sync with background service
        if (_isJourneyStarted && _tripId != null) {
          _syncWithBackgroundService();
        }
        break;
      case AppLifecycleState.detached:
        // App is being terminated, ensure background tracking continues
        if (_isJourneyStarted && _tripId != null) {
          _startBackgroundTracking();
        }
        break;
      default:
        break;
    }
  }

  // Start journey
  Future<void> _startJourney() async {
    try {
      // First, show background permission dialog
      bool? shouldContinue = await _showBackgroundPermissionDialog();
      if (shouldContinue != true) {
        return;
      }

      setState(() {
        _isLoading = true;
      });

      // Generate a unique trip ID first
      String tripId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Start a new trip in Firebase - only if trip is assigned
      try {
        if (widget.trip != null) {
          final firebaseTripId = await _firebaseService.startTrip(widget.vehicleNumber, widget.trip!);
          if (firebaseTripId != null && firebaseTripId.isNotEmpty) {
            tripId = firebaseTripId;
          }
        } else {
          // Just create a record with vehicle number if no trip assigned
          final firebaseTripId = await _firebaseService.startTripWithoutAssignment(widget.vehicleNumber);
          if (firebaseTripId != null && firebaseTripId.isNotEmpty) {
            tripId = firebaseTripId;
          }
        }
      } catch (firebaseError) {
        print('Firebase error: $firebaseError');
        // Continue with generated trip ID if Firebase fails
      }
      
      _tripId = tripId;
      print('Using trip ID: $tripId');

      // Start location tracking with error handling
      try {
        await _locationService.startTracking(widget.vehicleNumber, tripId);
        print('Location service started successfully');
      } catch (locationError) {
        print('Location service error: $locationError');
        // Continue even if location service fails
      }
      
      // Start background location tracking with error handling
      try {
        await _backgroundLocationService.startBackgroundTracking(widget.vehicleNumber, tripId);
        print('Background service started successfully');
      } catch (backgroundError) {
        print('Background service error: $backgroundError');
        // Continue even if background service fails
      }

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
      
      print('Journey started successfully');
    } catch (e) {
      print('General error in _startJourney: $e');
      setState(() {
        _isLoading = false;
      });

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to start journey: ${e.toString()}'),
            backgroundColor: AppTheme.error,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _startJourney(),
            ),
          ),
        );
      }
    }
  }

  // Show background permission dialog
  Future<bool?> _showBackgroundPermissionDialog() async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Background Permission Required'),
          content: const Text(
            'This app needs to run in the background to track your location during the journey. '
            'Please allow background activity and disable battery optimization for reliable tracking.\n\n'
            'You can also access these settings later from the Background Service Settings screen.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
  }

  // Stop journey - Optimized for faster performance
  Future<void> _stopJourney() async {
    // Add haptic feedback for better user experience
    HapticFeedback.mediumImpact();
    
    setState(() {
      _isLoading = true;
    });

    // Immediately update UI to show journey ending
    setState(() {
      _isJourneyStarted = false;
      _tripId = null;
    });

    try {
      // Stop all services concurrently for faster performance
      await Future.wait([
        // Stop location tracking
        _locationService.stopTracking().catchError((e) {
          print('Error stopping location service: $e');
          return null;
        }),
        
        // Stop background location tracking
        _backgroundLocationService.stopBackgroundTracking().catchError((e) {
          print('Error stopping background service: $e');
          return null;
        }),
        
        // Stop Android foreground service
        PlatformChannelService.stopLocationService().catchError((e) {
          print('Error stopping platform service: $e');
          return null;
        }),
      ], eagerError: false); // Don't stop on first error

      setState(() {
        _isLoading = false;
      });

      // Show completion notification immediately
      if (mounted) {
        _showJourneyCompletionNotification();
        
        // Also show success snackbar
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Journey completed successfully! 🎉'),
            backgroundColor: AppTheme.success,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('General error in _stopJourney: $e');
      setState(() {
        _isLoading = false;
      });

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to stop journey: ${e.toString()}'),
            backgroundColor: AppTheme.error,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _stopJourney(),
            ),
          ),
        );
      }
    }
  }

  // Show journey completion notification
  void _showJourneyCompletionNotification() {
    // Create a beautiful completion notification
    final notification = Material(
      color: AppTheme.success,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.check_circle,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Journey Completed! 🎉',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your trip has been successfully completed and location tracking has stopped.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // Show the notification overlay
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 20,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: notification,
        ),
      ),
    );

    Overlay.of(context).insert(overlayEntry);

    // Auto-remove after 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      overlayEntry?.remove();
    });
  }

  // Logout
  void _logout() async {
    // Stop journey if active
    if (_isJourneyStarted) {
      await _stopJourney();
    }
    
    // Stop background tracking
    if (_backgroundLocationService.isBackgroundTracking) {
      await _backgroundLocationService.stopBackgroundTracking();
    }
    
    // Stop Android service
    await PlatformChannelService.stopLocationService();
    
    // Navigate to login screen
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  // Check background tracking status
  Future<void> _checkBackgroundTrackingStatus() async {
    try {
      // Only check if we're not already in a journey
      if (!_isJourneyStarted) {
        // Check if background tracking is active
        if (_backgroundLocationService.isBackgroundTracking) {
          // Background tracking is active, sync with it
          await _syncWithBackgroundService();
        }
        
        // Also check Android service status
        final bool isAndroidServiceRunning = await PlatformChannelService.isLocationServiceRunning();
        if (isAndroidServiceRunning && !_isJourneyStarted) {
          // Android service is running but Flutter state is not synced
          // Only auto-start if there's a valid trip ID
          final status = await _backgroundLocationService.getBackgroundTrackingStatus();
          if (status['tripId'] != null && status['tripId'].toString().isNotEmpty) {
            setState(() {
              _isJourneyStarted = true;
              _tripId = status['tripId'];
            });
            print('Auto-synced with Android service for existing trip: ${status['tripId']}');
          } else {
            print('Android service running but no valid trip ID, not auto-starting');
          }
        }
      }
    } catch (e) {
      print('Error checking background tracking status: $e');
      // Don't auto-start on error
    }
  }

  // Start background tracking
  Future<void> _startBackgroundTracking() async {
    if (_tripId != null) {
      try {
        // Start Flutter background service
        await _backgroundLocationService.startBackgroundTracking(
          widget.vehicleNumber, 
          _tripId!
        );
        
        // Android foreground service is now started automatically by BackgroundLocationService
        
        print('Background tracking started');
      } catch (e) {
        print('Failed to start background tracking: $e');
      }
    }
  }

  // Sync with background service
  Future<void> _syncWithBackgroundService() async {
    try {
      // Only sync if we're not already in a journey
      if (!_isJourneyStarted) {
        // Get current status from background service
        final bool isTracking = _backgroundLocationService.isBackgroundTracking;
        final String? currentTripId = _backgroundLocationService.currentTripId;
        
        // Also check Android service status
        final status = await _backgroundLocationService.getBackgroundTrackingStatus();
        
        // Only auto-start if there's a valid trip ID and the user explicitly started it before
        if ((isTracking || status['isEnabled'] == true) && 
            (currentTripId != null || status['tripId'] != null)) {
          
          final tripId = currentTripId ?? status['tripId'];
          
          // Check if this is a valid, user-initiated trip (not auto-started)
          if (tripId != null && tripId.toString().isNotEmpty) {
            setState(() {
              _isJourneyStarted = true;
              _tripId = tripId;
            });
            print('Synced with background service for existing user trip: $tripId');
          } else {
            print('Background service running but no valid trip ID, not auto-starting');
          }
        } else {
          print('Background service not running or no valid trip, not auto-starting');
        }
      }
    } catch (e) {
      print('Error syncing with background service: $e');
      // Don't auto-start on error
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
    // Format date if trip is available and has a valid date
    final String formattedDate = (widget.trip != null && widget.trip!.assignedDate.isNotEmpty) 
      ? DateFormat('dd MMM yyyy').format(DateTime.parse(widget.trip!.assignedDate))
      : '';

    // Get screen dimensions for responsive design
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    final isMediumScreen = screenSize.width >= 600 && screenSize.width < 1200;
    final isVerySmallScreen = screenSize.width < 400;
    final padding = isVerySmallScreen ? 12.0 : (isSmallScreen ? 16.0 : (isMediumScreen ? 20.0 : 24.0));
    final cardPadding = isVerySmallScreen ? 12.0 : (isSmallScreen ? 16.0 : (isMediumScreen ? 20.0 : 24.0));
    final titleSize = isVerySmallScreen ? 16.0 : (isSmallScreen ? 18.0 : (isMediumScreen ? 20.0 : 22.0));
    final bodySize = isVerySmallScreen ? 12.0 : (isSmallScreen ? 14.0 : (isMediumScreen ? 15.0 : 16.0));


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
        child: SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: screenSize.height - MediaQuery.of(context).padding.top - MediaQuery.of(context).padding.bottom - 56, // 56 is AppBar height
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Vehicle info
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.primaryGreen, Color(0xFF689F38)],
                  ),
                  borderRadius: BorderRadius.circular(16.0),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryGreen.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.all(cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vehicle number
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.vehicleNumber,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: titleSize,
                          ),
                        ),
                      ),
                      SizedBox(height: isVerySmallScreen ? 12.0 : 16.0),
                      
                      // Trip details
                      if (widget.trip != null) ...[
                        // Route name
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.route,
                                color: Colors.white,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Route Name',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.trip!.routeName,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: bodySize,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Source and destination
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Source
                              Row(
                                children: [
                                  const Icon(
                                    Icons.trip_origin,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'From',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          widget.trip!.source,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Destination
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'To',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          widget.trip!.destination,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Depart time and date
                        Row(
                          children: [
                            // Depart time
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Depart Time',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.trip!.departTime,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            
                            // Date
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Date',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      formattedDate,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else 
                        FutureBuilder<Trip?>(
                          future: ApiService.getAssignedTrip(widget.vehicleNumber),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(color: Colors.white),
                              );
                            } else if (snapshot.hasData && snapshot.data != null) {
                              final trip = snapshot.data!;
                              return Column(
                                children: [
                                  // Route name
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.route,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Route Name',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                trip.routeName,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Source and destination
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Source
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.trip_origin,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'From',
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    trip.source,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w500,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        // Destination
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'To',
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    trip.destination,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w500,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Depart time and date
                                  Row(
                                    children: [
                                      // Depart time
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Depart Time',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                trip.departTime,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      
                                      // Date
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Date',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                DateFormat('dd MMM yyyy').format(DateTime.parse(trip.assignedDate)),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            } else {
                              return Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.directions_bus_outlined,
                                    color: Colors.white,
                                    size: 48,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Vehicle: ${widget.vehicleNumber}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'No assignment data available',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: isVerySmallScreen ? 16.0 : 24.0),
              
              // Journey status
              if (_isJourneyStarted) ...[
                Container(
                  padding: EdgeInsets.all(cardPadding),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppTheme.success, Color(0xFF388E3C)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.success.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_on,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Journey in Progress',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your location is being tracked and sent to the server every 3 seconds.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.access_time,
                              color: Colors.white,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Live Tracking',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: isVerySmallScreen ? 16.0 : 24.0),
              ],
              
              // Start/Stop journey button
              Container(
                height: isVerySmallScreen ? 48.0 : 56.0,
                child: _isLoading
                    ? Container(
                        decoration: BoxDecoration(
                          color: _isJourneyStarted ? AppTheme.error : AppTheme.success,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _isJourneyStarted ? 'ENDING JOURNEY...' : 'STARTING JOURNEY...',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ElevatedButton(
                        onPressed: _isJourneyStarted ? _stopJourney : _startJourney,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isJourneyStarted
                              ? AppTheme.error
                              : AppTheme.success,
                          foregroundColor: Colors.white,
                          elevation: 4,
                          shadowColor: _isJourneyStarted
                              ? AppTheme.error.withOpacity(0.4)
                              : AppTheme.success.withOpacity(0.4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _isJourneyStarted ? Icons.stop_circle : Icons.play_circle,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _isJourneyStarted ? 'END JOURNEY' : 'START JOURNEY',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              
              SizedBox(height: isVerySmallScreen ? 16.0 : 24.0),
              
              // Background Service Management Button
              Container(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BackgroundServiceScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.settings),
                  label: const Text('Background Service Settings'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryGreen,
                    side: BorderSide(color: AppTheme.primaryGreen),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              
              SizedBox(height: isVerySmallScreen ? 16.0 : 24.0),
              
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
      ),
    );
  }
}