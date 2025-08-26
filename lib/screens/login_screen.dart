import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service_node.dart'; // Changed from api_service.dart to api_service_node.dart
import '../config/theme.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _vehicleNumberController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _vehicleNumberController.dispose();
    super.dispose();
  }

  // Validate vehicle number format (e.g., KA09B1234)
  String? _validateVehicleNumber(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter vehicle number';
    }
    
    // Basic validation for Karnataka vehicle number format
    // Can be adjusted based on specific requirements
    final RegExp regex = RegExp(r'^[A-Z]{2}\d{2}[A-Z]\d{4}$');
    if (!regex.hasMatch(value)) {
      return 'Enter valid format (e.g., KA09B1234)';
    }
    
    return null;
  }

  // Handle login
  Future<void> _login() async {
    // Validate form
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final vehicleNumber = _vehicleNumberController.text.trim();
      
      // First authenticate the vehicle number
      final busInfo = await ApiService.authenticateVehicle(vehicleNumber);
      
      // Save vehicle number and bus info to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('vehicle_number', vehicleNumber);
      await prefs.setString('route_name', busInfo?['routeName'] ?? '');
      await prefs.setString('route_number', busInfo?['routeNumber'] ?? '');
      await prefs.setString('bus_name', busInfo?['name'] ?? '');
      
      // Now try to get assigned trip
      final trip = await ApiService.getAssignedTrip(vehicleNumber);
      
      // Navigate to home screen with or without trip
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(vehicleNumber: vehicleNumber, trip: trip),
          ),
        );
      }
    } catch (e) {
      // Error occurred
      setState(() {
        if (e.toString().contains('Vehicle not registered')) {
          _errorMessage = 'Vehicle not registered in the system.';
        } else {
          _errorMessage = 'Failed to connect to server. Please try again.';
        }
        _isLoading = false;
      });
      print('Login error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo and title
                  Icon(
                    Icons.directions_bus_rounded,
                    size: 80,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'KSRTC Driver App',
                    style: Theme.of(context).textTheme.displayLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Real-Time Location Tracker',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  
                  // Vehicle number input
                  TextFormField(
                    controller: _vehicleNumberController,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Number',
                      hintText: 'Enter vehicle number (e.g., KA09B1234)',
                      prefixIcon: Icon(Icons.directions_bus_outlined),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: _validateVehicleNumber,
                    enabled: !_isLoading,
                    onFieldSubmitted: (_) => _login(),
                  ),
                  const SizedBox(height: 24),
                  
                  // Error message
                  if (_errorMessage != null) ...[                    
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.error.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: AppTheme.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  
                  // Login button
                  SizedBox(
                    height: 50,
                    child: _isLoading
                        ? Center(
                            child: SpinKitCircle(
                              color: Theme.of(context).colorScheme.primary,
                              size: 40.0,
                            ),
                          )
                        : ElevatedButton(
                            onPressed: _login,
                            child: const Text('LOGIN'),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}