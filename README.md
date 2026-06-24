# Grid Sketch

A tiny iOS proof-of-concept: pick a photo, crop it, and overlay a proportion grid
(2×2, 3×3, or 4×4) to lay out a drawing. Export saves/shares the gridded image.

## Run it

```bash
open GridSketch/GridSketch.xcodeproj
```

In Xcode: pick an iPhone simulator (or your device) in the toolbar and press **⌘R**.

Or from the command line:

```bash
xcodebuild -project GridSketch.xcodeproj -scheme GridSketch \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

## How it works

- **Pick** — `PhotosPicker` (out-of-process, no photo permission prompt).
- **Crop** — pan + pinch the image inside a fixed aspect frame (1:1 / 3:4 / 4:3).
- **Grid** — `GridOverlay` draws evenly spaced lines over the crop frame.
- **Export** — `ImageRenderer` rasterizes the exact on-screen crop, then a share
  sheet lets you Save to Photos or share. Saving needs only
  `NSPhotoLibraryAddUsageDescription` (already set).

| File | Role |
|------|------|
| `GridSketchApp.swift` | App entry + photo-picker home screen |
| `EditorView.swift` | Crop gestures, grid/aspect/color controls, export |
| `Support.swift` | Option enums, grid drawing, image helpers, share sheet |

## Publishing via TestFlight

Requires a paid **Apple Developer Program** membership. Icon and the
`ITSAppUsesNonExemptEncryption = NO` flag are already set.

1. **Sign in:** Xcode → Settings → Accounts → add your Apple ID. Xcode creates
   the signing certificates automatically.
2. **Set the team:** select the **GridSketch** target → **Signing & Capabilities**
   → keep *Automatically manage signing* on → pick your **Team**. This registers
   bundle id `com.willbraden.GridSketch` on the developer portal.
3. **Create the app record:** [App Store Connect](https://appstoreconnect.apple.com)
   → Apps → **+** → New App → iOS, pick the bundle id, give it a name (must be
   globally unique on the App Store) and a SKU (any string).
4. **Archive:** set the run destination to **Any iOS Device (arm64)** (not a
   simulator), then **Product → Archive**.
5. **Upload:** in the Organizer, **Distribute App → App Store Connect → Upload**.
6. **Install:** after ~5–15 min processing, the build appears under the
   **TestFlight** tab. Add yourself to Internal Testing, install the **TestFlight**
   app on your iPhone, and install the build.

Internal TestFlight testing needs no App Review. A full public App Store listing
additionally needs screenshots, description, category, privacy answers, and review.

Minimum iOS 17.0.
