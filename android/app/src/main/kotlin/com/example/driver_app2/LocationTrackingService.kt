package com.example.driver_app2

import android.app.*
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.location.Location
import android.location.LocationManager
import android.os.Looper
import android.os.PowerManager
import android.content.pm.PackageManager
import android.provider.Settings
import android.content.IntentFilter
import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.SharedPreferences
import com.google.android.gms.location.*

class LocationTrackingService : Service() {
    
    private lateinit var fusedLocationClient: FusedLocationProviderClient
    private lateinit var locationCallback: LocationCallback
    private var isTracking = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var vehicleNumber: String? = null
    private var tripId: String? = null
    private var isAutoStart = false
    
    companion object {
        private const val NOTIFICATION_ID = 1001
        private const val BATTERY_NOTIFICATION_ID = 1002
        private const val CHANNEL_ID = "location_tracking_channel"
        private const val CHANNEL_NAME = "Location Tracking"
        private const val LOCATION_UPDATE_INTERVAL = 5000L // 5 seconds
        private const val FASTEST_LOCATION_UPDATE_INTERVAL = 3000L // 3 seconds
        private const val PREFS_NAME = "driver_app_prefs"
        private const val KEY_BACKGROUND_TRACKING = "background_tracking_enabled"
        private const val KEY_VEHICLE_NUMBER = "vehicle_number"
        private const val KEY_TRIP_ID = "trip_id"
    }
    
    override fun onCreate() {
        super.onCreate()
        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
        createLocationCallback()
        createNotificationChannel()
        acquireWakeLock()
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            "START_TRACKING" -> {
                vehicleNumber = intent.getStringExtra("vehicle_number")
                tripId = intent.getStringExtra("trip_id")
                isAutoStart = intent.getBooleanExtra("auto_start", false)
                startLocationTracking()
            }
            "STOP_TRACKING" -> {
                stopLocationTracking()
                sendStopBroadcast()
            }
        }
        return START_STICKY
    }
    
    private fun sendStopBroadcast() {
        try {
            val stopIntent = Intent("com.example.driver_app2.JOURNEY_STOPPED")
            stopIntent.putExtra("vehicle_number", vehicleNumber)
            stopIntent.putExtra("trip_id", tripId)
            sendBroadcast(stopIntent)
        } catch (e: Exception) {
            // Ignore broadcast errors
        }
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    private fun createLocationCallback() {
        locationCallback = object : LocationCallback() {
            override fun onLocationResult(locationResult: LocationResult) {
                locationResult.lastLocation?.let { location ->
                    updateLocationInPreferences(location)
                    updateTrackingStatus(true)
                }
            }
        }
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Location tracking service"
                    setShowBadge(false)
                    enableLights(false)
                    enableVibration(false)
                    setSound(null, null)
                    setBypassDnd(false)
                    lockscreenVisibility = Notification.VISIBILITY_PRIVATE
                    setAllowBubbles(false)
                }
                
                val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                notificationManager.createNotificationChannel(channel)
                print("Notification channel created successfully")
            } catch (e: Exception) {
                print("Failed to create notification channel: ${e.message}")
            }
        }
    }
    
    private fun startLocationTracking() {
        if (isTracking) return
        
        try {
            val locationRequest = LocationRequest.Builder(LOCATION_UPDATE_INTERVAL)
                .setPriority(Priority.PRIORITY_HIGH_ACCURACY)
                .setMinUpdateIntervalMillis(FASTEST_LOCATION_UPDATE_INTERVAL)
                .build()
            
            fusedLocationClient.requestLocationUpdates(
                locationRequest,
                locationCallback,
                Looper.getMainLooper()
            )
            
            isTracking = true
            
            // Start foreground service with notification
            try {
                val notification = createSimpleNotification()
                startForeground(NOTIFICATION_ID, notification)
                print("Foreground service started successfully")
            } catch (e: Exception) {
                print("Failed to start foreground service: ${e.message}")
                // Continue without foreground service if it fails
            }
            
            updateTrackingStatus(true)
            
        } catch (e: SecurityException) {
            print("Security exception in location tracking: ${e.message}")
            stopSelf()
        } catch (e: Exception) {
            print("General exception in location tracking: ${e.message}")
            stopSelf()
        }
    }
    
    private fun createSimpleNotification(): Notification {
        try {
            // Create a basic notification with minimal requirements
            val builder = NotificationCompat.Builder(this, CHANNEL_ID)
                .setContentTitle("KSRTC Driver App")
                .setContentText("Location tracking active")
                .setSmallIcon(R.mipmap.ic_launcher)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)
                .setCategory(NotificationCompat.CATEGORY_SERVICE)
            
            // Add a simple action to stop tracking
            try {
                val stopIntent = Intent(this, LocationTrackingService::class.java).apply {
                    action = "STOP_TRACKING"
                }
                
                val stopPendingIntent = PendingIntent.getService(
                    this, 0, stopIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                
                builder.addAction(
                    android.R.drawable.ic_menu_close_clear_cancel,
                    "Stop Tracking",
                    stopPendingIntent
                )
            } catch (e: Exception) {
                print("Failed to add stop action: ${e.message}")
                // Continue without action button
            }
            
            return builder.build()
        } catch (e: Exception) {
            print("Failed to create notification: ${e.message}")
            // Return a fallback notification
            return NotificationCompat.Builder(this, CHANNEL_ID)
                .setContentTitle("KSRTC Driver App")
                .setContentText("Location tracking active")
                .setSmallIcon(R.mipmap.ic_launcher)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .build()
        }
    }
    
    private fun stopLocationTracking() {
        if (!isTracking) return
        
        fusedLocationClient.removeLocationUpdates(locationCallback)
        isTracking = false
        stopForeground(true)
        updateTrackingStatus(false)
        releaseWakeLock()
        stopSelf()
    }
    
    private fun updateLocationInPreferences(location: Location) {
        val sharedPrefs = getSharedPreferences("location_prefs", Context.MODE_PRIVATE)
        with(sharedPrefs.edit()) {
            putFloat("last_latitude", location.latitude.toFloat())
            putFloat("last_longitude", location.longitude.toFloat())
            putLong("last_timestamp", System.currentTimeMillis())
            putString("vehicle_number", vehicleNumber)
            putString("trip_id", tripId)
            apply()
        }
    }
    
    private fun updateTrackingStatus(enabled: Boolean) {
        val sharedPrefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        with(sharedPrefs.edit()) {
            putBoolean(KEY_BACKGROUND_TRACKING, enabled)
            putString(KEY_VEHICLE_NUMBER, vehicleNumber)
            putString(KEY_TRIP_ID, tripId)
            apply()
        }
    }
    
    private fun acquireWakeLock() {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "LocationTrackingService::WakeLock"
        )
        wakeLock?.acquire()
    }
    
    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }
    
    override fun onDestroy() {
        super.onDestroy()
        if (isTracking) {
            stopLocationTracking()
        }
        releaseWakeLock()
    }
    
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (isTracking) {
            val restartServiceIntent = Intent(applicationContext, LocationTrackingService::class.java)
            restartServiceIntent.setPackage(packageName)
            restartServiceIntent.action = "START_TRACKING"
            restartServiceIntent.putExtra("vehicle_number", vehicleNumber)
            restartServiceIntent.putExtra("trip_id", tripId)
            
            startService(restartServiceIntent)
        }
    }
}

