import 'location_data.dart';

class Trip {
  final String routeName;
  final String source;
  final String destination;
  final String departTime;
  final String assignedDate;

  Trip({
    required this.routeName,
    required this.source,
    required this.destination,
    required this.departTime,
    required this.assignedDate,
  });

  factory Trip.fromJson(Map<String, dynamic> json) {
    return Trip(
      routeName: json['route_name'] ?? '',
      source: json['source'] ?? '',
      destination: json['destination'] ?? '',
      departTime: json['depart_time'] ?? '',
      assignedDate: json['assigned_date'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'route_name': routeName,
      'source': source,
      'destination': destination,
      'depart_time': departTime,
      'assigned_date': assignedDate,
    };
  }
}

class TripHistory {
  final int? id;
  final String routeName;
  final String source;
  final String destination;
  final DateTime startTime;
  final DateTime? endTime;
  final String vehicleNumber;
  final String date;
  final String duration;
  final List<LocationData>? locations;

  TripHistory({
    this.id,
    required this.routeName,
    required this.source,
    required this.destination,
    required this.startTime,
    this.endTime,
    required this.vehicleNumber,
    required this.date,
    required this.duration,
    this.locations,
  });

  factory TripHistory.fromJson(Map<String, dynamic> json) {
    // Handle id field from MySQL
    int? id;
    if (json['id'] != null) {
      id = int.tryParse(json['id'].toString());
    }
    
    // Handle different date formats
    DateTime startTime;
    DateTime? endTime;
    
    // Check if start_time is a timestamp (Firebase) or a date string (MySQL)
    if (json['start_time'] is int || (json['start_time'] is String && int.tryParse(json['start_time']) != null)) {
      // Firebase format (milliseconds since epoch)
      startTime = DateTime.fromMillisecondsSinceEpoch(int.parse(json['start_time'].toString()));
    } else if (json['start_time'] is String) {
      // MySQL format (date string)
      startTime = DateTime.parse(json['start_time']);
    } else {
      startTime = DateTime.now(); // Fallback
    }
    
    // Same for end_time
    if (json['end_time'] != null) {
      if (json['end_time'] is int || (json['end_time'] is String && int.tryParse(json['end_time']) != null)) {
        endTime = DateTime.fromMillisecondsSinceEpoch(int.parse(json['end_time'].toString()));
      } else if (json['end_time'] is String) {
        endTime = DateTime.parse(json['end_time']);
      }
    }
    
    // Handle locations if present
    List<LocationData>? locations;
    if (json['locations'] != null && json['locations'] is List) {
      locations = (json['locations'] as List)
          .map((location) => LocationData.fromJson(
              location is Map<String, dynamic> 
                  ? location 
                  : Map<String, dynamic>.from(location)))
          .toList();
    }
    
    return TripHistory(
      id: id,
      routeName: json['route_name'] ?? '',
      source: json['source'] ?? '',
      destination: json['destination'] ?? '',
      startTime: startTime,
      endTime: endTime,
      vehicleNumber: json['vehicle_number'] ?? '',
      date: json['trip_date'] ?? json['date'] ?? '',
      duration: json['duration'] ?? '',
      locations: locations,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'route_name': routeName,
      'source': source,
      'destination': destination,
      'start_time': startTime.millisecondsSinceEpoch,
      'end_time': endTime?.millisecondsSinceEpoch,
      'vehicle_number': vehicleNumber,
      'date': date,
      'duration': duration,
    };
  }
}