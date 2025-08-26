import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/location_data.dart';
import '../models/trip.dart';

class FirebaseService {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  
  // Reference to live locations node
  DatabaseReference getLiveLocationRef(String vehicleNumber) {
    return _database.child('live_locations').child(vehicleNumber);
  }
  
  // Reference to trip history node
  DatabaseReference getTripHistoryRef(String vehicleNumber) {
    return _database.child('trip_history').child(vehicleNumber);
  }
  
  // Update live location
  Future<void> updateLiveLocation(String vehicleNumber, LocationData locationData) async {
    try {
      await getLiveLocationRef(vehicleNumber).set(locationData.toJson());
    } catch (e) {
      print('Error updating live location: $e');
      throw e;
    }
  }
  
  // Start a new trip
  Future<String> startTrip(String vehicleNumber, Trip trip) async {
    try {
      // Create a new trip entry with a unique key
      final tripRef = getTripHistoryRef(vehicleNumber).push();
      final String tripId = tripRef.key!;
      
      // Set initial trip data
      await tripRef.set({
        'route_name': trip.routeName,
        'source': trip.source,
        'destination': trip.destination,
        'start_time': DateTime.now().millisecondsSinceEpoch,
        'vehicle_number': vehicleNumber,
        'date': DateTime.now().toString().split(' ')[0], // YYYY-MM-DD
      });
      
      return tripId;
    } catch (e) {
      print('Error starting trip: $e');
      throw e;
    }
  }
  
  // Start a trip without assignment (for vehicles with no assigned trip)
  Future<String> startTripWithoutAssignment(String vehicleNumber) async {
    try {
      // Create a new trip entry with a unique key
      final tripRef = getTripHistoryRef(vehicleNumber).push();
      final String tripId = tripRef.key!;
      
      // Set initial trip data with minimal information
      await tripRef.set({
        'route_name': 'No Assigned Route',
        'source': 'N/A',
        'destination': 'N/A',
        'start_time': DateTime.now().millisecondsSinceEpoch,
        'vehicle_number': vehicleNumber,
        'date': DateTime.now().toString().split(' ')[0], // YYYY-MM-DD
      });
      
      return tripId;
    } catch (e) {
      print('Error starting unassigned trip: $e');
      throw e;
    }
  }
  
  // End a trip
  Future<void> endTrip(String vehicleNumber, String tripId) async {
    try {
      // Update the trip with end time
      await getTripHistoryRef(vehicleNumber).child(tripId).update({
        'end_time': DateTime.now().millisecondsSinceEpoch,
      });
      
      // Calculate and update duration
      final DataSnapshot snapshot = await getTripHistoryRef(vehicleNumber).child(tripId).get();
      if (snapshot.exists) {
        final Map<dynamic, dynamic> tripData = snapshot.value as Map<dynamic, dynamic>;
        final int startTime = tripData['start_time'] as int;
        final int endTime = tripData['end_time'] as int;
        
        // Calculate duration in minutes
        final int durationMinutes = (endTime - startTime) ~/ (1000 * 60);
        final String duration = '${durationMinutes ~/ 60}h ${durationMinutes % 60}m';
        
        // Update duration
        await getTripHistoryRef(vehicleNumber).child(tripId).update({
          'duration': duration,
        });
        
        // Save completed trip to MySQL database
        await _saveTripHistoryToMySQL(vehicleNumber, tripId, tripData);
      }
    } catch (e) {
      print('Error ending trip: $e');
      throw e;
    }
  }
  
  // Save completed trip history to MySQL database
  Future<void> _saveTripHistoryToMySQL(String vehicleNumber, String tripId, Map<dynamic, dynamic> tripData) async {
    try {
      // Get all location points for this trip
      final DataSnapshot locationsSnapshot = await getTripHistoryRef(vehicleNumber)
          .child(tripId)
          .child('locations')
          .get();
      
      List<Map<String, dynamic>> locationsList = [];
      
      if (locationsSnapshot.exists && locationsSnapshot.value != null) {
        final Map<dynamic, dynamic> locationsData = locationsSnapshot.value as Map<dynamic, dynamic>;
        
        locationsData.forEach((key, value) {
          if (value is Map) {
            locationsList.add({
              'latitude': value['latitude'],
              'longitude': value['longitude'],
              'timestamp': value['timestamp'],
            });
          }
        });
      }
      
      // Prepare data for API
      final Map<String, dynamic> data = {
        'vehicle_number': vehicleNumber,
        'route_name': tripData['route_name'],
        'source': tripData['source'],
        'destination': tripData['destination'],
        'start_time': tripData['start_time'],
        'end_time': tripData['end_time'],
        'locations': locationsList,
      };
      
      // Send data to backend API
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/save-trip-history'), // Changed from PHP endpoint to Node.js endpoint
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['status'] == 'success') {
          print('Trip history saved to MySQL successfully');
        } else {
          print('Error saving trip history to MySQL: ${responseData['message']}');
        }
      } else {
        print('HTTP error saving trip history: ${response.statusCode}');
      }
    } catch (e) {
      print('Error saving trip history to MySQL: $e');
      // Don't throw here to prevent interrupting the trip ending process
    }
  }
  
  // Add location to trip history
  Future<void> addLocationToTrip(String vehicleNumber, String tripId, LocationData locationData) async {
    try {
      final locationRef = getTripHistoryRef(vehicleNumber)
          .child(tripId)
          .child('locations')
          .push();
      
      await locationRef.set(locationData.toJson());
    } catch (e) {
      print('Error adding location to trip: $e');
      // Don't throw here to prevent interrupting the tracking service
    }
  }
  
  // Get trip history from Firebase
  Future<List<TripHistory>> getTripHistory(String vehicleNumber) async {
    try {
      final DataSnapshot snapshot = await getTripHistoryRef(vehicleNumber).get();
      
      if (snapshot.exists) {
        final Map<dynamic, dynamic> tripsData = snapshot.value as Map<dynamic, dynamic>;
        final List<TripHistory> trips = [];
        
        tripsData.forEach((key, value) {
          final Map<String, dynamic> tripData = Map<String, dynamic>.from(value as Map);
          tripData['vehicle_number'] = vehicleNumber;
          trips.add(TripHistory.fromJson(tripData));
        });
        
        // Sort by start time (newest first)
        trips.sort((a, b) => b.startTime.compareTo(a.startTime));
        
        return trips;
      }
      
      return [];
    } catch (e) {
      print('Error getting trip history: $e');
      return [];
    }
  }
}