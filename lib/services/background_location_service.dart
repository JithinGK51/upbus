import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import '../models/location_data.dart';
import 'firebase_service.dart';
import 'platform_channel_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackgroundLocationService {
  static final BackgroundLocationService _instance = BackgroundLocationService._internal();
  factory BackgroundLocationService() => _instance;
  BackgroundLocationService._internal();

  final FirebaseService _firebaseService = FirebaseService();
  String? _currentVehicleNumber;
  String? _currentTripId;
  bool _isBackgroundTracking = false;
  Timer? _locationTimer;
  Timer? _healthCheckTimer;

  // Initialize background location service
  Future<void> initialize() async {
    print('Initializing native background location service');
    
    try {
      // Start health check timer
      _startHealthCheckTimer();
      print('Native background service initialized successfully');
    } catch (e) {
      print('Error initializing native background service: $e');
    }
  }

  // Start background location tracking
  Future<bool> startBackgroundTracking(String vehicleNumber, String tripId) async {
    print('Starting native background tracking for vehicle: $vehicleNumber, trip: $tripId');
    
    try {
      // Stop any existing tracking first
      await stopBackgroundTracking();
      
      _currentVehicleNumber = vehicleNumber;
      _currentTripId = tripId;
      _isBackgroundTracking = true;

      // Start Android native service
      await PlatformChannelService.startLocationService(
        vehicleNumber: vehicleNumber,
        tripId: tripId,
      );
      
      // Start periodic location updates
      _locationTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
        if (_isBackgroundTracking) {
          _updateLocation();
        }
      });
      
      // Start immediate tracking
      await _updateLocation();
      
      // Save tracking state
      await _saveTrackingState(true, vehicleNumber, tripId);
      
      print('Successfully started native background tracking');
      return true;
    } catch (e) {
      print('Error starting native background tracking: $e');
      return false;
    }
  }

  // Stop background location tracking - Optimized for faster stopping
  Future<void> stopBackgroundTracking() async {
    print('Stopping native background tracking');
    
    // Immediately stop timers and update state
    _isBackgroundTracking = false;
    _locationTimer?.cancel();
    _locationTimer = null;
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
    
          try {
        // Stop services concurrently for faster performance
        final futures = <Future>[];
        
        // Stop Android native service
        futures.add(PlatformChannelService.stopLocationService().catchError((e) {
          print('Error stopping platform service: $e');
          return null;
        }));
        
        // End trip in Firebase if we have vehicle and trip info
        if (_currentVehicleNumber != null && _currentTripId != null) {
          futures.add(_firebaseService.endTrip(_currentVehicleNumber!, _currentTripId!).catchError((e) {
            print('Error ending trip in Firebase: $e');
            return null;
          }));
        }
        
        // Clear tracking state
        futures.add(_saveTrackingState(false, null, null).catchError((e) {
          print('Error saving tracking state: $e');
          return null;
        }));
        
        // Wait for all operations to complete
        await Future.wait(futures, eagerError: false);
      
      // Clear current tracking info
      _currentVehicleNumber = null;
      _currentTripId = null;
      
      print('Native background tracking stopped successfully');
    } catch (e) {
      print('Error stopping native background tracking: $e');
    }
  }
  
  // Update location
  Future<void> _updateLocation() async {
    if (!_isBackgroundTracking || _currentVehicleNumber == null || _currentTripId == null) {
      return;
    }

    try {
      final Position position = await _getCurrentPosition();
      final LocationData locationData = LocationData(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      );

      // Update live location
      await _firebaseService.updateLiveLocation(_currentVehicleNumber!, locationData);

      // Add to trip history
      await _firebaseService.addLocationToTrip(
        _currentVehicleNumber!,
        _currentTripId!,
        locationData,
      );

      print('Native background location updated: ${locationData.latitude}, ${locationData.longitude}');
    } catch (e) {
      print('Error updating native background location: $e');
    }
  }

  // Get current position with proper permissions
  Future<Position> _getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error(
        'Location permissions are permanently denied, we cannot request permissions.');
    }

    // When we reach here, permissions are granted and we can get the position
    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 10),
    );
  }

  // Start health check timer
  void _startHealthCheckTimer() {
    _healthCheckTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      if (_isBackgroundTracking) {
        await _performHealthCheck();
      }
    });
  }

  // Perform health check
  Future<void> _performHealthCheck() async {
    try {
      // Check if Android service is still running
      final bool isServiceRunning = await PlatformChannelService.isLocationServiceRunning();
      
      if (!isServiceRunning && _isBackgroundTracking) {
        print('Android service stopped unexpectedly, restarting...');
        await _restartAndroidService();
      }
      
    } catch (e) {
      print('Error during health check: $e');
    }
  }

  // Restart Android service
  Future<void> _restartAndroidService() async {
    try {
      if (_currentVehicleNumber != null && _currentTripId != null) {
        await PlatformChannelService.startLocationService(
          vehicleNumber: _currentVehicleNumber!,
          tripId: _currentTripId!,
        );
        print('Android service restarted successfully');
      }
    } catch (e) {
      print('Error restarting Android service: $e');
    }
  }

  // Save tracking state
  Future<void> _saveTrackingState(bool enabled, String? vehicleNumber, String? tripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('background_tracking_enabled', enabled);
      await prefs.setString('vehicle_number', vehicleNumber ?? '');
      await prefs.setString('trip_id', tripId ?? '');
    } catch (e) {
      print('Error saving tracking state: $e');
    }
  }

  // Check if background tracking is active
  bool get isBackgroundTracking => _isBackgroundTracking;

  // Get current trip ID
  String? get currentTripId => _currentTripId;

  // Get current vehicle number
  String? get currentVehicleNumber => _currentVehicleNumber;

  // Request battery optimization bypass
  Future<void> requestBatteryOptimizationBypass() async {
    try {
      await PlatformChannelService.requestBatteryOptimizationBypass();
    } catch (e) {
      print('Error requesting battery optimization bypass: $e');
    }
  }

  // Get background tracking status
  Future<Map<String, dynamic>> getBackgroundTrackingStatus() async {
    try {
      final status = await PlatformChannelService.getBackgroundTrackingStatus();
      return status;
    } catch (e) {
      print('Error getting background tracking status: $e');
      return {
        'isEnabled': _isBackgroundTracking,
        'vehicleNumber': _currentVehicleNumber ?? '',
        'tripId': _currentTripId ?? '',
        'isServiceRunning': false,
      };
    }
  }

  // Dispose resources
  void dispose() {
    _locationTimer?.cancel();
    _healthCheckTimer?.cancel();
  }
}

