# Background Service Management - KSRTC Driver App

## Overview

This document describes the enhanced background service functionality that has been added to the KSRTC Driver App. The app now includes robust background location tracking that continues to work even when the app is closed, similar to applications like Boat or Termux.

## Features

### 🔄 **Continuous Background Operation**
- Location tracking continues even when the app is closed
- Automatic service restart if killed by the system
- Health monitoring and self-healing capabilities

### 🚀 **Auto-start on Boot**
- Service automatically starts when device reboots
- Remembers tracking state across device restarts
- Handles package updates and replacements

### 🔋 **Battery Optimization Bypass**
- Requests battery optimization exemption
- Uses wake locks to prevent service termination
- Optimized for long-running background tasks

### 📱 **Enhanced Notifications**
- Persistent foreground service notification
- Vehicle and trip information display
- Quick stop action button in notification

### 🛡️ **Service Persistence**
- Multiple service layers for redundancy
- Automatic restart on service failure
- Cross-platform compatibility (Android/iOS)

## Technical Implementation

### Android Components

#### 1. **LocationTrackingService** (`LocationTrackingService.kt`)
- Foreground service with location tracking
- Wake lock management
- Battery optimization handling
- Enhanced notification system

#### 2. **BootReceiver** (`BootReceiver.kt`)
- Handles device boot events
- Auto-starts location tracking if previously enabled
- Manages service state persistence

#### 3. **MainActivity** (`MainActivity.kt`)
- Platform channel communication
- Service lifecycle management
- Status monitoring and control

### Flutter Components

#### 1. **BackgroundLocationService** (`background_location_service.dart`)
- High-level service management
- Health monitoring and auto-restart
- Integration with Android services

#### 2. **PlatformChannelService** (`platform_channel_service.dart`)
- Native Android service communication
- Parameter passing and status retrieval
- Error handling and fallbacks

#### 3. **BackgroundServiceScreen** (`background_service_screen.dart`)
- User interface for service management
- Status monitoring and troubleshooting
- Settings and permissions guidance

## Setup Instructions

### 1. **Permissions Setup**
The app automatically requests the following permissions:
- `ACCESS_FINE_LOCATION` - Precise location access
- `ACCESS_BACKGROUND_LOCATION` - Background location tracking
- `FOREGROUND_SERVICE` - Foreground service capability
- `WAKE_LOCK` - Prevent device sleep
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` - Battery optimization bypass

### 2. **Battery Optimization**
1. Open the app
2. Go to "Background Service Settings"
3. Tap "Open Battery Settings"
4. Disable battery optimization for the app

### 3. **Auto-start Permissions (Device-specific)**
Some devices require manual auto-start permission setup:

#### **Xiaomi/MIUI Devices**
1. Settings → Apps → Manage apps
2. Find "KSRTC Driver App"
3. Enable "Auto-start" and "Allow background activity"

#### **Huawei Devices**
1. Settings → Apps → Apps
2. Find "KSRTC Driver App"
3. Enable "Auto-launch" and "Secondary launch"

#### **Oppo/ColorOS Devices**
1. Settings → Apps → Manage apps
2. Find "KSRTC Driver App"
3. Enable "Auto-start" and "Allow background activity"

#### **Vivo Devices**
1. Settings → Apps → Manage apps
2. Find "KSRTC Driver App"
3. Enable "Auto-start" and "Allow background activity"

#### **Samsung Devices**
1. Settings → Apps → Special access
2. Find "KSRTC Driver App"
3. Enable "Allow background activity"

### 4. **Location Permissions**
1. Grant location permissions when prompted
2. Enable "Allow all the time" for background access
3. Ensure GPS is enabled on the device

## Usage

### Starting Background Tracking
1. Log in to the app with your vehicle number
2. Tap "START JOURNEY" button
3. Background tracking automatically starts
4. Service continues running even when app is closed

### Monitoring Service Status
1. Open the app
2. Go to "Background Service Settings"
3. View real-time service status
4. Check vehicle and trip information

### Stopping Background Tracking
1. Open the app
2. Tap "END JOURNEY" button
3. Background tracking automatically stops
4. All services are properly terminated

## Troubleshooting

### Common Issues

#### **Service Stops Unexpectedly**
- Check battery optimization settings
- Verify auto-start permissions
- Ensure location permissions are granted
- Check if device has aggressive battery saving

#### **Location Not Updating**
- Verify GPS is enabled
- Check location permissions
- Ensure background location access is granted
- Restart the app and try again

#### **High Battery Usage**
- This is normal for continuous location tracking
- Consider reducing update frequency if needed
- Ensure device is not in power saving mode

#### **App Not Starting on Boot**
- Check auto-start permissions for your device
- Verify boot receiver is enabled
- Some devices may require manual permission setup

### Health Check System
The app includes an automatic health monitoring system that:
- Checks service status every 5 minutes
- Automatically restarts failed services
- Logs all service events for debugging
- Provides status information to users

## Development Notes

### Service Architecture
```
Flutter App → BackgroundLocationService → PlatformChannelService → Android Service
     ↓
FlutterBackgroundService (Isolate-based)
     ↓
LocationTrackingService (Native Android)
```

### Key Features
- **Dual Service Layer**: Flutter isolate + Android native service
- **Health Monitoring**: Automatic service status checking
- **Auto-restart**: Service recovery on failure
- **State Persistence**: Tracking state saved across restarts
- **Cross-platform**: Works on both Android and iOS

### Testing
- Test on various Android versions (API 21+)
- Verify on different device manufacturers
- Test battery optimization scenarios
- Verify auto-start functionality

## Security Considerations

- Location data is encrypted in transit
- Service runs with minimal required permissions
- User consent required for background tracking
- Data retention policies enforced
- Secure communication with backend services

## Performance Optimization

- Efficient location update intervals
- Minimal wake lock usage
- Optimized notification system
- Background service lifecycle management
- Memory-efficient data handling

## Support

For technical support or questions about the background service functionality:
1. Check the troubleshooting section above
2. Review device-specific setup instructions
3. Contact the development team
4. Check app logs for error details

---

**Note**: This background service functionality is designed to provide reliable location tracking for professional driver applications. It follows best practices for Android background services and ensures compliance with platform guidelines.
