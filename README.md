# Habit Three

Freemium habit tracker with iPhone + Apple Watch real-time sync and interactive widgets.

## Architecture
- `HabitCore` framework:
  - SwiftData model (`Habit`)
  - Freemium gate (`HabitFreemiumGate`) with strict free-tier limit of 3 habits
  - StoreKit 2 purchase/entitlement manager (`StoreManager`)
  - WatchConnectivity bridge (`WatchSyncManager`) using `transferUserInfo` for guaranteed background delivery
  - Shared toggle `AppIntent` (`ToggleHabitIntent`)
  - LiquidGlass fallback modifier (`habitGlassCard`)
- iOS app target (`HabitThree`)
- watchOS app target (`HabitThreeWatchApp`)
- Widget extension target (`HabitThreeWidgetExtension`)

## Generate Project
```bash
xcodegen generate
open HabitThree.xcodeproj
```

## Required Xcode Capability Setup
Update these identifiers before signing:
- App Group: `group.com.habitthree.app`
- iCloud Container: `iCloud.com.habitthree.app`
- Product ID: `com.habitthree.premium.lifetime`

Enable in Signing & Capabilities:
- `HabitThree` target: App Groups, iCloud
- `HabitThreeWidgetExtension` target: App Groups
- `HabitThreeWatchApp` target: iCloud

## Sync Rules
- Phone <-> Watch uses `WatchConnectivity` only.
- App Groups are used only for iOS app <-> widget persistence sharing.
