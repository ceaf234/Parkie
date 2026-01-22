# Parkie

A simple iOS + watchOS app for saving parking validation locations with photos. Take a photo of parking validation info on your iPhone, then quickly access it on your Apple Watch when you need to validate your parking ticket.

## Features

### iOS App
- **Dashboard**: View all saved parking locations in a list
- **Add Location**: Save new parking spots with:
  - Name (required)
  - Free hours (optional)
  - Notes (optional)
  - Photo from camera or photo library
- **Detail View**: View full-size photo and location details
- **Edit/Delete**: Modify or remove existing locations
- **Automatic Sync**: Changes sync to Watch automatically

### watchOS App
- **Location List**: Browse all synced parking locations
- **Detail View**: View validation photo full-screen
- **Sync on Open**: Automatically syncs when you open the app
- **Hourly Background Refresh**: Keeps data up-to-date (best effort)
- **Offline Support**: Shows cached data when iPhone is not reachable

## Requirements

- iOS 17.0+
- watchOS 10.0+
- Xcode 15.0+
- Swift 5.9+

## Project Structure

```
Parkie/
├── Shared/                    # Shared code between iOS and watchOS
│   ├── ParkingLocationDTO.swift    # Data transfer object for sync
│   ├── SyncMessage.swift           # WatchConnectivity message types
│   ├── ImageCompressor.swift       # Image resize/compress utilities
│   └── DateFormatting.swift        # Date formatting helpers
├── iOS/                       # iPhone app
│   ├── ParkieApp.swift             # App entry point
│   ├── Models/
│   │   └── ParkingLocation.swift   # SwiftData model
│   ├── Services/
│   │   ├── PersistenceService.swift    # SwiftData persistence
│   │   ├── ImageStorageService.swift   # Local image storage
│   │   └── WatchSyncService.swift      # WatchConnectivity (iOS side)
│   └── Views/
│       ├── DashboardView.swift         # Main list view
│       ├── AddLocationView.swift       # Add/edit form
│       ├── LocationDetailView.swift    # Detail view
│       ├── LocationRowView.swift       # List row
│       └── ImagePicker.swift           # Camera/photo library picker
└── Watch/                     # Apple Watch app
    ├── ParkieWatchApp.swift        # App entry point
    ├── Services/
    │   ├── WatchCacheService.swift     # Local cache storage
    │   ├── WatchImageStorage.swift     # Image cache
    │   └── WatchSyncManager.swift      # WatchConnectivity (Watch side)
    └── Views/
        ├── LocationListView.swift      # Main list view
        └── WatchDetailView.swift       # Photo detail view
```

## How to Run

### iOS Simulator

1. Open `Parkie.xcodeproj` in Xcode
2. Select the "Parkie" scheme and an iPhone simulator
3. Press `Cmd+R` to build and run

### Watch Simulator

1. Open `Parkie.xcodeproj` in Xcode
2. Select the "Parkie Watch App" scheme
3. Choose a Watch + iPhone simulator pair (e.g., "Apple Watch Series 9 (45mm) + iPhone 15 Pro")
4. Press `Cmd+R` to build and run

**Note**: Both simulators should be running for WatchConnectivity to work. The iOS app will launch automatically when you run the Watch app.

### Testing Sync

1. Run both iOS and Watch apps in simulators
2. On iPhone: Add a new parking location with a photo
3. On Watch: The location should appear in the list
4. Tap on the Watch to view the synced photo

## How Sync Works

### Architecture
- **iPhone is the source of truth**: All data originates from iPhone
- **Watch maintains a cache**: Receives full data set on each sync
- **WatchConnectivity**: Uses `WCSession` for communication

### Sync Flow

1. **On iPhone save/edit/delete**:
   - iPhone sends `syncPayload` message to Watch
   - Payload contains all locations with compressed photos
   - If Watch not reachable, uses `transferUserInfo` for background delivery

2. **On Watch app open**:
   - Watch sends `requestSync` message to iPhone
   - iPhone replies with full `syncPayload`
   - Watch replaces its entire cache

3. **Hourly background refresh** (best effort):
   - Watch schedules `WKApplication.scheduleBackgroundRefresh`
   - When triggered, requests sync if iPhone is reachable
   - If not reachable, shows cached data

### Image Handling
- **Full-size images**: Stored on iPhone (max 1200px wide, 80% quality)
- **Watch-optimized images**: Stored separately (max 600px wide, 60% quality)
- **Sync transfers**: Only watch-optimized images are sent to reduce payload size

### Message Types

| Type | Direction | Purpose |
|------|-----------|---------|
| `requestSync` | Watch → iPhone | Request full data sync |
| `syncPayload` | iPhone → Watch | Full location list with photos |
| `syncComplete` | Watch → iPhone | Acknowledgment |
| `error` | Either | Error response |

## Limitations

### Background Refresh
- watchOS background refresh is **best-effort** and not guaranteed
- The system may delay or skip refreshes based on:
  - Battery level
  - App usage patterns
  - System resources
- For reliable sync, open the Watch app when iPhone is nearby

### Sync Reliability
- Large payloads (many photos) may take time to transfer
- If Watch goes out of range during sync, it will retry on next opportunity
- Cached data is always available offline

### Image Size
- Photos are compressed for efficient transfer
- Watch displays lower-resolution versions optimized for small screen
- Full-resolution photos are only on iPhone

### Known Issues
- First sync after app install may take longer
- Very large photos may cause sync timeouts (photos are limited to 600px for Watch)

## Data Storage

### iPhone
- **SwiftData**: `ParkingLocation` model in app's container
- **Documents/ParkingImages/**: Full-size JPEG images
- **Documents/WatchImages/**: Watch-optimized JPEG images

### Watch
- **Documents/locations_cache.json**: Cached location metadata
- **Documents/last_sync.txt**: Last sync timestamp
- **Documents/CachedImages/**: Cached JPEG images

## Privacy

- All data stored locally on device
- No network requests to external servers
- No authentication required
- Camera/photo library access required for adding photos

## License

MIT License
