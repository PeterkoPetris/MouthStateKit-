# MouthStateKit

OPEN/CLOSED mouth detection from ARKit. iOS 15+, Swift 5.9+. The model is included.

## Add to Xcode

Choose **File → Add Package Dependency…**, paste this repository URL and select **MouthStateKit**, version **1.0.1** or later, for your app target.

Add **Privacy - Camera Usage Description** (`NSCameraUsageDescription`) to your app. Run on a physical device supporting ARKit face tracking.

## Use in code

Create the detector once. In your existing `ARSessionDelegate` frame callback:

```swift
import ARKit
import MouthStateKit

let detector = try MouthStateDetector()

func session(_ session: ARSession, didUpdate frame: ARFrame) {
    guard let result = detector.predict(in: frame) else { return }
    let pedalOn = result.isOpen
    // Connect pedalOn to your app. Update UI on the main actor.
}
```

A `nil` result means tracking is unavailable; handle it in your app.

## SwiftUI

Copy `Examples/ContentView.swift` into your SwiftUI app for a camera preview and OPEN/CLOSED circle.

Or open `Examples/MouthStateDemo.xcodeproj`, select your team in **Signing & Capabilities**, choose a compatible iPhone and run. The demo already uses this package locally.

MIT license: see `Package.swift`.
