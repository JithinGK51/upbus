import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/api_service_node.dart'; // Changed from api_service.dart to api_service_node.dart
import 'config/theme.dart';
import 'models/trip.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  try {
    await Firebase.initializeApp();
    print('Firebase initialized successfully');
  } catch (e) {
    print('Failed to initialize Firebase: $e');
    // Continue without Firebase for now
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KSRTC Driver App',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  // Check if user is already logged in
  Future<void> _checkLoginStatus() async {
    // Add a small delay for splash screen
    await Future.delayed(const Duration(seconds: 2));
    
    // Get stored vehicle number
    final prefs = await SharedPreferences.getInstance();
    final vehicleNumber = prefs.getString('vehicle_number');
    
    if (vehicleNumber != null && vehicleNumber.isNotEmpty) {
      // Try to get assigned trip
      final trip = await ApiService.getAssignedTrip(vehicleNumber);
      
      if (trip != null && mounted) {
        // Navigate to home screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(vehicleNumber: vehicleNumber, trip: trip),
          ),
        );
        return;
      }
    }
    
    // Navigate to login screen
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            SizedBox(
              width: 120,
              height: 120,
              child: SvgPicture.asset('assets/images/ksrtc_logo.svg'),
            ),
            const SizedBox(height: 24),
            
            // App name
            Text(
              'KSRTC Driver App',
              style: Theme.of(context).textTheme.displayLarge,
            ),
            const SizedBox(height: 8),
            
            // Tagline
            Text(
              'Real-Time Location Tracker',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
            ),
            const SizedBox(height: 48),
            
            // Loading indicator
            CircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
