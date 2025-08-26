package com.example.driver_app2

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.content.Context
import android.content.SharedPreferences
import android.util.Log

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.driver_app2/location_service"
    
    companion object {
        private const val PREFS_NAME = "driver_app_prefs"
        private const val KEY_BACKGROUND_TRACKING = "background_tracking_enabled"
        private const val KEY_VEHICLE_NUMBER = "vehicle_number"
        private const val KEY_TRIP_ID = "trip_id"
    }
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startLocationService" -> {
                    val vehicleNumber = call.argument<String>("vehicle_number")
                    val tripId = call.argument<String>("trip_id")
                    startLocationService(vehicleNumber, tripId)
                    result.success(null)
                }
                "stopLocationService" -> {
                    stopLocationService()
                    result.success(null)
                }
                "isLocationServiceRunning" -> {
                    val isRunning = isLocationServiceRunning()
                    result.success(isRunning)
                }
                "getBackgroundTrackingStatus" -> {
                    val status = getBackgroundTrackingStatus()
                    result.success(status)
                }
                "requestBatteryOptimizationBypass" -> {
                    requestBatteryOptimizationBypass()
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
    
    private fun startLocationService(vehicleNumber: String?, tripId: String?) {
        val intent = Intent(this, LocationTrackingService::class.java).apply {
            action = "START_TRACKING"
            putExtra("vehicle_number", vehicleNumber ?: "")
            putExtra("trip_id", tripId ?: "")
        }
        
        try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            
            // Save tracking status
            saveTrackingStatus(true, vehicleNumber, tripId)
            
            Log.d("MainActivity", "Location service started for vehicle: $vehicleNumber, trip: $tripId")
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to start location service", e)
        }
    }
    
    private fun stopLocationService() {
        val intent = Intent(this, LocationTrackingService::class.java).apply {
            action = "STOP_TRACKING"
        }
        
        try {
            startService(intent)
            
            // Clear tracking status
            saveTrackingStatus(false, null, null)
            
            Log.d("MainActivity", "Location service stop requested")
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to stop location service", e)
        }
    }
    
    private fun isLocationServiceRunning(): Boolean {
        // Check if the service is running
        val manager = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
        for (service in manager.getRunningServices(Integer.MAX_VALUE)) {
            if (LocationTrackingService::class.java.name == service.service.className) {
                return true
            }
        }
        return false
    }
    
    private fun getBackgroundTrackingStatus(): Map<String, Any> {
        val prefs: SharedPreferences = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val isEnabled = prefs.getBoolean(KEY_BACKGROUND_TRACKING, false)
        val vehicleNumber = prefs.getString(KEY_VEHICLE_NUMBER, null)
        val tripId = prefs.getString(KEY_TRIP_ID, null)
        
        return mapOf(
            "isEnabled" to isEnabled,
            "vehicleNumber" to (vehicleNumber ?: ""),
            "tripId" to (tripId ?: ""),
            "isServiceRunning" to isLocationServiceRunning()
        )
    }
    
    private fun saveTrackingStatus(enabled: Boolean, vehicleNumber: String?, tripId: String?) {
        val prefs: SharedPreferences = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        with(prefs.edit()) {
            putBoolean(KEY_BACKGROUND_TRACKING, enabled)
            putString(KEY_VEHICLE_NUMBER, vehicleNumber ?: "")
            putString(KEY_TRIP_ID, tripId ?: "")
            apply()
        }
    }
    
    private fun requestBatteryOptimizationBypass() {
        try {
            val intent = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = android.net.Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (e: Exception) {
            Log.e("MainActivity", "Failed to request battery optimization bypass", e)
        }
    }
}
