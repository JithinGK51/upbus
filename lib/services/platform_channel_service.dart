import 'package:flutter/services.dart';

class PlatformChannelService {
  static const MethodChannel _channel = MethodChannel('com.example.driver_app2/location_service');
  
  // Start the Android foreground service with vehicle and trip information
  static Future<void> startLocationService({
    required String vehicleNumber,
    required String tripId,
  }) async {
    try {
      await _channel.invokeMethod('startLocationService', {
        'vehicle_number': vehicleNumber,
        'trip_id': tripId,
      });
      print('Android location service started for vehicle: $vehicleNumber, trip: $tripId');
    } catch (e) {
      print('Failed to start Android location service: $e');
    }
  }
  
  // Stop the Android foreground service
  static Future<void> stopLocationService() async {
    try {
      await _channel.invokeMethod('stopLocationService');
      print('Android location service stopped');
    } catch (e) {
      print('Failed to stop Android location service: $e');
    }
  }
  
  // Check if the Android service is running
  static Future<bool> isLocationServiceRunning() async {
    try {
      final bool isRunning = await _channel.invokeMethod('isLocationServiceRunning');
      return isRunning;
    } catch (e) {
      print('Failed to check Android service status: $e');
      return false;
    }
  }
  
  // Get background tracking status from Android
  static Future<Map<String, dynamic>> getBackgroundTrackingStatus() async {
    try {
      final Map<dynamic, dynamic> status = await _channel.invokeMethod('getBackgroundTrackingStatus');
      return Map<String, dynamic>.from(status);
    } catch (e) {
      print('Failed to get background tracking status: $e');
      return {
        'isEnabled': false,
        'vehicleNumber': '',
        'tripId': '',
        'isServiceRunning': false,
      };
    }
  }
  
  // Request battery optimization bypass
  static Future<void> requestBatteryOptimizationBypass() async {
    try {
      await _channel.invokeMethod('requestBatteryOptimizationBypass');
      print('Battery optimization bypass requested');
    } catch (e) {
      print('Failed to request battery optimization bypass: $e');
    }
  }
}

