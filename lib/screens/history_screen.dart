import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/trip.dart';
import '../services/firebase_service.dart';
import '../services/api_service_node.dart'; // Changed from api_service.dart to api_service_node.dart
import '../config/theme.dart';

class HistoryScreen extends StatefulWidget {
  final String vehicleNumber;

  const HistoryScreen({super.key, required this.vehicleNumber});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  List<TripHistory> _trips = [];
  bool _isLoading = true;
  String? _errorMessage;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _loadTripHistory();
  }

  // Select date for filtering
  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _loadTripHistory();
    }
  }
  
  // Load trip history
  Future<void> _loadTripHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Format selected date if any
      String? dateFilter;
      if (_selectedDate != null) {
        dateFilter = DateFormat('yyyy-MM-dd').format(_selectedDate!);
      }
      
      // Get active trips from Firebase (in-progress trips)
      final firebaseTrips = await _firebaseService.getTripHistory(widget.vehicleNumber);
      
      // Get completed trips from MySQL database
      final mysqlTrips = await ApiService.getTripHistory(widget.vehicleNumber, date: dateFilter);
      
      // Combine both lists
      List<TripHistory> allTrips = [];
      
      // If date filter is applied, filter Firebase trips by the same date
      if (dateFilter != null) {
        allTrips.addAll(firebaseTrips.where((trip) {
          final tripDate = DateFormat('yyyy-MM-dd').format(trip.startTime);
          return tripDate == dateFilter;
        }));
      } else {
        allTrips.addAll(firebaseTrips);
      }
      
      // Add MySQL trips (already filtered by date if needed)
      allTrips.addAll(mysqlTrips);
      
      // Sort by start time (newest first)
      allTrips.sort((a, b) => b.startTime.compareTo(a.startTime));
      
      setState(() {
        _trips = allTrips;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load trip history: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip History'),
        actions: [
          // Date filter button
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: _selectDate,
            tooltip: 'Filter by date',
          ),
          // Clear filter button (only show when filter is active)
          if (_selectedDate != null)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                setState(() {
                  _selectedDate = null;
                });
                _loadTripHistory();
              },
              tooltip: 'Clear date filter',
            ),
          // Refresh button
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTripHistory,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              color: AppTheme.error,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: AppTheme.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadTripHistory,
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (_trips.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.history,
              color: AppTheme.textMuted,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'No trip history found',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.textMuted,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start a journey to record trip history',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textMuted,
                  ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _trips.length,
      itemBuilder: (context, index) {
        final trip = _trips[index];
        return _buildTripCard(trip);
      },
    );
  }

  Widget _buildTripCard(TripHistory trip) {
    // Format date
    final formattedDate = DateFormat('dd MMM yyyy').format(trip.startTime);
    
    // Format time
    final formattedStartTime = DateFormat('HH:mm').format(trip.startTime);
    final formattedEndTime = trip.endTime != null
        ? DateFormat('HH:mm').format(trip.endTime!)
        : 'In Progress';
        
    // Check if trip has location data
    final hasLocationData = trip.locations != null && trip.locations!.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date and route
            Row(
              children: [
                const Icon(
                  Icons.calendar_today,
                  size: 16,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  formattedDate,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textMuted,
                      ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryYellow,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    trip.routeName,
                    style: const TextStyle(
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Source and destination
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: AppTheme.accentGreen,
                ),
                const SizedBox(width: 4),
                Text(
                  trip.source,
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
                  trip.destination,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            
            // Trip details
            Row(
              children: [
                // Start time
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Start Time',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formattedStartTime,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                
                // End time
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'End Time',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formattedEndTime,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: trip.endTime == null
                              ? AppTheme.warning
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Duration
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Duration',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trip.duration.isNotEmpty ? trip.duration : 'In Progress',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: trip.duration.isEmpty
                              ? AppTheme.warning
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            
            // Map button if location data is available
            if (hasLocationData)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ElevatedButton.icon(
                  onPressed: () {
                    // TODO: Navigate to map view with trip locations
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Map view will be available in a future update'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.map, color: AppTheme.accentBlue),
                  label: const Text('View Route on Map'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.accentBlue,
                    elevation: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}