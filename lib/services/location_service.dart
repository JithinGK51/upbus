import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../models/location_data.dart';
import 'firebase_service.dart';

class LocationService {
  final FirebaseService _firebaseService = FirebaseService();
  Timer? _locationTimer;
  String? _currentVehicleNumber;
  String? _currentTripId;
  bool _isTracking = false;
  
  // Get the current position
  Future<Position> _getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied
        return Future.error('Location permissions are denied');
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever
      return Future.error(
        'Location permissions are permanently denied, we cannot request permissions.');
    } 

    // When we reach here, permissions are granted and we can get the position
    return await Geolocator.getCurrentPosition();
  }
  
  // Start location tracking
  Future<void> startTracking(String vehicleNumber, String tripId) async {
    if (_isTracking) {
      await stopTracking();
    }
    
    _currentVehicleNumber = vehicleNumber;
    _currentTripId = tripId;
    _isTracking = true;
    
    // Initial location update
    await _updateLocation();
    
    // Set up periodic location updates (every 3 seconds)
    _locationTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      await _updateLocation();
    });
  }
  
  // Stop location tracking
  Future<void> stopTracking() async {
    _locationTimer?.cancel();
    _locationTimer = null;
    _isTracking = false;
    
    if (_currentVehicleNumber != null && _currentTripId != null) {
      await _firebaseService.endTrip(_currentVehicleNumber!, _currentTripId!);
      _currentVehicleNumber = null;
      _currentTripId = null;
    }
  }
  
  // Update location
  Future<void> _updateLocation() async {
    if (!_isTracking || _currentVehicleNumber == null || _currentTripId == null) {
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
        locationData
      );
    } catch (e) {
      print('Error updating location: $e');
    }
  }
  
  // Check if tracking is active
  bool get isTracking => _isTracking;
  
  // Get current trip ID
  String? get currentTripId => _currentTripId;
}