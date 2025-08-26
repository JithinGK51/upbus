import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/api_service_node.dart'; // Changed from api_service.dart to api_service_node.dart
import 'services/background_location_service.dart';
import 'config/theme.dart';

import 'dart:io';

// Helper function to safely delete directories that might be locked
Future<void> _safelyDeleteDirectory(String path) async {
  try {
    final dir = Directory(path);
    if (await dir.exists()) {
      // First try to force garbage collection to release file handles
      await Future.delayed(const Duration(seconds: 3));
      
      // Try to delete individual files first
      try {
        await _deleteFilesRecursively(dir);
        print('Successfully deleted files in directory: $path');
      } catch (e) {
        print('Error deleting files in directory: $path, error: $e');
      }
      
      // Wait a bit more after file deletion
      await Future.delayed(const Duration(seconds: 1));
      
      // Then try to delete the directory
      try {
        await dir.delete(recursive: true);
        print('Successfully deleted directory: $path');
      } catch (e) {
        print('Could not delete directory after file cleanup: $path, error: $e');
        // Try one more time with a different approach
        try {
          // Use synchronous deletion as a last resort
          dir.deleteSync(recursive: true);
          print('Successfully deleted directory using sync method: $path');
        } catch (e2) {
          print('Could not delete directory using sync method: $path, error: $e2');
        }
      }
    }
  } catch (e) {
    print('Could not delete directory: $path, error: $e');
    // Continue despite errors
  }
}

// Helper function to delete files recursively
Future<void> _deleteFilesRecursively(Directory directory) async {
  // List all entities in the directory
  final List<FileSystemEntity> entities = await directory.list().toList();
  
  // Process all files first
  for (final entity in entities) {
    if (entity is File) {
      try {
        await entity.delete();
      } catch (e) {
        print('Could not delete file: ${entity.path}, error: $e');
      }
    }
  }
  
  // Then process subdirectories
  for (final entity in entities) {
    if (entity is Directory) {
      try {
        await _deleteFilesRecursively(entity);
        await entity.delete();
      } catch (e) {
        print('Could not delete subdirectory: ${entity.path}, error: $e');
      }
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Try to clean up problematic directories before starting
  final String currentDir = Directory.current.path;
  
  // Define all directories that need cleanup
  final List<String> dirsToClean = [
    '$currentDir\\build\\app\\intermediates\\flutter\\debug',
    '$currentDir\\build\\app\\intermediates\\flutter',
    '$currentDir\\build\\app\\intermediates',
    '$currentDir\\build\\app',
    '$currentDir\\build'
  ];
  
  // First, try to stop any background services that might be holding file locks
  try {
    print('Stopping any running background services');
    await BackgroundLocationService().stopBackgroundTracking();
    await Future.delayed(const Duration(seconds: 2));
  } catch (e) {
    print('Error stopping background services: $e');
    // Continue despite errors
  }
  
  // Force garbage collection before cleanup
  await Future.delayed(const Duration(seconds: 3));
  
  // Clean each directory with multiple attempts
  for (final dirPath in dirsToClean) {
    print('\nAttempting to clean directory: $dirPath');
    
    // Make multiple attempts to clean up the directory
    for (int i = 0; i < 3; i++) {
      print('Attempt ${i+1} to clean directory: $dirPath');
      await _safelyDeleteDirectory(dirPath);
      
      // Check if directory still exists
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        print('Successfully cleaned directory on attempt ${i+1}: $dirPath');
        break;
      }
      
      // Wait between attempts
      await Future.delayed(const Duration(seconds: 3));
    }
  }
  
  // Force garbage collection after cleanup
  await Future.delayed(const Duration(seconds: 3));
  print('Completed cleanup attempts');
  
  
  // Initialize Firebase
  try {
    await Firebase.initializeApp();
    print('Firebase initialized successfully');
  } catch (e) {
    print('Failed to initialize Firebase: $e');
    // Continue without Firebase for now
  }
  
  // Initialize background location service
  try {
    // First try to stop any existing background services
    try {
      await BackgroundLocationService().stopBackgroundTracking();
    } catch (e) {
      // Ignore errors when stopping non-existent services
    }
    
    // Then initialize the service
    await BackgroundLocationService().initialize();
    print('Background location service initialized successfully');
  } catch (e) {
    print('Failed to initialize background location service: $e');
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
      builder: (context, child) {
        // Add responsive design wrapper
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaleFactor: MediaQuery.of(context).textScaleFactor.clamp(0.8, 1.2),
          ),
          child: child!,
        );
      },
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
