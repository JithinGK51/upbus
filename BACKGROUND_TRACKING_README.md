# Background Location Tracking - KSRTC Driver App

## Overview
This app now supports background location tracking, allowing the driver's location to be continuously monitored even when the app is closed or in the background.

## How It Works

### 1. Flutter Background Service
- Uses `workmanager` package for periodic background tasks
- Continues location tracking every 1 minute when app is closed
- Maintains trip data and location history

### 2. Android Foreground Service
- Native Android service that runs in the foreground
- Shows persistent notification while tracking
- Continues location updates even when app is killed
- Uses high-accuracy GPS location

### 3. App Lifecycle Management
- Automatically switches to background tracking when app goes to background
- Syncs with background service when app resumes
- Maintains tracking state across app restarts

## Features

✅ **Continuous Tracking**: Location updates every 3 seconds when app is active
✅ **Background Operation**: Continues tracking when app is closed
✅ **Foreground Service**: Android notification shows tracking is active
✅ **Battery Optimization**: Efficient location updates to minimize battery drain
✅ **Auto-Recovery**: Automatically restarts tracking if service is killed
✅ **State Synchronization**: Syncs tracking state between Flutter and Android

## Permissions Required

The app requests these permissions for background tracking:

- `ACCESS_FINE_LOCATION` - High-accuracy GPS location
- `ACCESS_COARSE_LOCATION` - Network-based location
- `ACCESS_BACKGROUND_LOCATION` - Location when app is closed
- `WAKE_LOCK` - Keep device awake for tracking
- `FOREGROUND_SERVICE` - Run service in foreground
- `INTERNET` - Send location data to server

## Usage

### Starting a Journey
1. Driver logs in with vehicle number
2. Clicks "START JOURNEY" button
3. App starts location tracking
4. Background service is activated

### Background Operation
- App continues tracking when minimized
- Persistent notification shows tracking status
- Location data sent to server every 3 seconds
- Trip history maintained automatically

### Stopping a Journey
1. Driver clicks "END JOURNEY" button
2. All tracking services stopped
3. Background service terminated
4. Trip data finalized

## Technical Implementation

### Flutter Side
- `BackgroundLocationService` - Manages background tasks
- `PlatformChannelService` - Communicates with Android
- Lifecycle observers for app state changes
- Automatic service synchronization

### Android Side
- `LocationTrackingService.kt` - Native foreground service
- Method channel for Flutter communication
- High-accuracy location updates
- Persistent notification display

## Battery Considerations

- Location updates optimized for battery life
- Uses high-accuracy GPS only when necessary
- Background tasks run at minimum required frequency
- Service can be manually stopped by user

## Troubleshooting

### If tracking stops unexpectedly:
1. Check if location permissions are granted
2. Ensure battery optimization is disabled for the app
3. Verify internet connectivity
4. Restart the app and journey

### If background service doesn't start:
1. Check Android manifest permissions
2. Verify service registration
3. Ensure app is not force-stopped
4. Check device-specific battery settings

## Security Notes

- Location data is encrypted in transit
- Background service only runs when explicitly started
- User can stop tracking at any time
- No location data stored without user consent

