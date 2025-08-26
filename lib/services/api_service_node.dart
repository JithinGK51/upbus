import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/trip.dart';

class ApiService {
  // Base URL for API - change this to your actual server URL in production
  static const String baseUrl = 'https://driver-app-fcr3.onrender.com/api';
  // Note: 10.0.2.2 is the special IP for Android emulator to access localhost
  // For physical devices or iOS simulator, use your actual IP address

  // Authenticate vehicle number
  static Future<Map<String, dynamic>?> authenticateVehicle(String vehicleNumber) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'vehicleNumber': vehicleNumber}),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        return data['data'];
      } else if (response.statusCode == 401) {
        throw Exception('Vehicle not registered in the system.');
      } else {
        throw Exception('Authentication failed. Please try again.');
      }
    } catch (e) {
      print('Authentication error: $e');
      rethrow;
    }
  }

  // Fetch assigned trip for a vehicle number
  static Future<Trip?> getAssignedTrip(String vehicleNumber) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/assigned-trip?vehicle_number=$vehicleNumber'),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        
        if (data['status'] == 'success' && data['data'] != null) {
          return Trip.fromJson(data['data']);
        } else {
          // No trip assigned or other error
          return null;
        }
      } else {
        // HTTP error
        print('HTTP Error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      // Network or parsing error
      print('Error fetching trip: $e');
      return null;
    }
  }

  // Get trip history from MongoDB database
  static Future<List<TripHistory>> getTripHistory(String vehicleNumber, {String? date}) async {
    try {
      // Build URL with parameters
      String url = '$baseUrl/get-trip-history?vehicle_number=$vehicleNumber';
      if (date != null && date.isNotEmpty) {
        url += '&date=$date';
      }
      
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        
        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> tripsData = data['data'];
          return tripsData.map((tripData) => TripHistory.fromJson(tripData)).toList();
        } else {
          // No trips found or other error
          return [];
        }
      } else {
        // HTTP error
        print('HTTP Error: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      // Network or parsing error
      print('Error fetching trip history: $e');
      return [];
    }
  }
}