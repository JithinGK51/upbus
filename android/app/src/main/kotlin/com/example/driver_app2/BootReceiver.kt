package com.example.driver_app2

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    
    companion object {
        private const val TAG = "BootReceiver"
        private const val PREFS_NAME = "driver_app_prefs"
        private const val KEY_BACKGROUND_TRACKING = "background_tracking_enabled"
        private const val KEY_VEHICLE_NUMBER = "vehicle_number"
        private const val KEY_TRIP_ID = "trip_id"
    }
    
    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "BootReceiver received intent: ${intent.action}")
        
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            "android.intent.action.QUICKBOOT_POWERON",
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_PACKAGE_REPLACED -> {
                
                // Check if background tracking was enabled before reboot
                val prefs: SharedPreferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val wasTrackingEnabled = prefs.getBoolean(KEY_BACKGROUND_TRACKING, false)
                val vehicleNumber = prefs.getString(KEY_VEHICLE_NUMBER, null)
                val tripId = prefs.getString(KEY_TRIP_ID, null)
                
                if (wasTrackingEnabled && !vehicleNumber.isNullOrEmpty() && !tripId.isNullOrEmpty()) {
                    Log.d(TAG, "Restarting background tracking after boot for vehicle: $vehicleNumber, trip: $tripId")
                    
                    // Start the location tracking service
                    val serviceIntent = Intent(context, LocationTrackingService::class.java).apply {
                        action = "START_TRACKING"
                        putExtra("vehicle_number", vehicleNumber)
                        putExtra("trip_id", tripId)
                        putExtra("auto_start", true)
                    }
                    
                    try {
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                            context.startForegroundService(serviceIntent)
                        } else {
                            context.startService(serviceIntent)
                        }
                        Log.d(TAG, "Background tracking service started successfully after boot")
                    } catch (e: Exception) {
                        Log.e(TAG, "Failed to start background tracking service after boot", e)
                    }
                } else {
                    Log.d(TAG, "Background tracking not enabled or missing vehicle/trip info, skipping auto-start")
                }
            }
        }
    }
}
