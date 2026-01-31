# Ayy Clay - iPad Pottery Wheel Simulator

A realistic pottery wheel simulator for iPad with Apple Pencil, built with SwiftUI and designed for 120Hz performance.

## Requirements

- **Mac** with Xcode 15.0 or later
- **iPad** (physical device recommended for Apple Pencil support)
  - iPad Pro, iPad Air, or iPad mini with Apple Pencil support
  - iOS/iPadOS 17.0 or later
- **Apple Pencil** (1st or 2nd generation, depending on your iPad)

## Getting Started

### 1. Clone the Repository

```bash
git clone <repository-url>
cd ayyclay
```

### 2. Open in Xcode

```bash
open Ayyclay/Ayyclay.xcodeproj
```

Or manually:
1. Launch Xcode
2. File → Open → Navigate to `ayyclay/Ayyclay/Ayyclay.xcodeproj`

### 3. Configure Signing

1. In Xcode, select the **Ayyclay** project in the navigator (left sidebar)
2. Select the **Ayyclay** target
3. Go to the **Signing & Capabilities** tab
4. Select your **Team** from the dropdown (you'll need an Apple Developer account, free tier works)
5. Xcode will automatically manage signing

### 4. Select Your Device

1. Connect your iPad via USB (or use wireless debugging if configured)
2. In the Xcode toolbar, click the device dropdown (next to the play button)
3. Select your iPad from the list
4. If this is your first time, you may need to trust your Mac on the iPad (Settings → General → Device Management)

### 5. Build and Run

1. Press **Cmd+R** or click the **Play** button
2. Wait for the build to complete and the app to install
3. The app will launch automatically on your iPad

> **Note:** The iOS Simulator works but won't support Apple Pencil input. Use a physical iPad for the full experience.

## Using the App

### Basic Interaction

- **Touch/Pencil on clay**: Deforms the clay profile
- **Pressure**: Harder press = deeper deformation
- **Tilt** (Pencil): Displayed in the touch indicator

### Debug Overlay (Info Button - Top Right)

Toggle the debug overlay to see real-time metrics:
- FPS and frame timing
- Simulation steps per second
- Volume and volume drift percentage
- Pencil latency and input type
- Current tool state

### Debug Panel (Slider Button - Top Right)

Open the debug panel for controls:

**Simulation Controls:**
- **Pause/Resume**: Stop the simulation loop
- **Step**: Advance one simulation frame (when paused)
- **Reset**: Return clay to initial state
- **Undo/Redo**: Navigate through state history
- **Record 5s**: Save a trace file for debugging

**Parameter Sliders:**
- **Wheel Speed**: Rotation speed (cosmetic for now)
- **Water Level**: Affects smoothing and flow (future)
- **Clay Firmness**: Resistance to deformation
- **Compaction Rate**: How clay compresses (future)

**Tools:**
Select different tool types (visual only for now)

**Plots:**
- Volume drift over time (sparkline)
- Current clay profile (r_out vs z)

**Experiments:**
Run automated tests to verify simulation behavior. Each shows pass/fail status.

## Project Structure

```
Ayyclay/
├── Ayyclay.xcodeproj/      # Xcode project file
├── Resources/
│   ├── Assets.xcassets/    # App icons, colors
│   └── Info.plist          # App configuration
└── Sources/
    ├── App/
    │   ├── AyyClayApp.swift      # App entry point
    │   └── ContentView.swift     # Main view composition
    ├── Simulation/
    │   ├── SimulationEngine.swift # Fixed-timestep physics loop
    │   ├── ClayState.swift        # Clay profile data model
    │   └── RingBuffer.swift       # Circular buffer for traces
    ├── Input/
    │   └── PencilInputManager.swift # Apple Pencil handling
    ├── Debug/
    │   ├── DebugState.swift       # Debug UI state
    │   ├── DebugOverlayView.swift # Metrics overlay
    │   ├── DebugPanelView.swift   # Control panel
    │   └── Experiments.swift      # Automated tests
    └── Views/
        └── ClayCanvasView.swift   # 2D clay rendering
```

## Architecture

### Simulation Loop

The simulation runs at a **fixed 120Hz timestep**, decoupled from the display refresh rate:

```
┌─────────────────────────────────────────────────┐
│  Display Link (up to 120Hz)                     │
│  ├─ Accumulate elapsed time                     │
│  ├─ While (accumulated >= 1/120s):              │
│  │   └─ Run simulation step                     │
│  └─ Render current state                        │
└─────────────────────────────────────────────────┘
```

This ensures deterministic physics regardless of frame drops.

### Clay Representation

The clay is modeled as an **axisymmetric solid** - a 1D vertical profile that's rotated around the center axis:

```
     z (height)
     ▲
     │    ╭───╮
     │   ╱     ╲     ← r_out[i] at each height
     │  │       │
     │  │       │
     │   ╲     ╱
     └────┴───┴────▶ r (radius)
         center
```

- **N bins** (default 128) sample the vertical axis
- Each bin stores `r_out[i]` - the outer radius at that height
- Future: `r_in[i]` for hollow forms (walls, bowls)

### Input Pipeline

Apple Pencil events are captured with **coalesced touches** for high-precision tracking:

1. UIKit captures touch events at up to 240Hz
2. Events are coalesced and processed
3. Position is normalized to clay bounds
4. Mapped to a z-index (height bin)
5. Fed to simulation as tool position

## Development Milestones

### Completed

- [x] **M0**: Skeleton app + fixed-timestep loop
- [x] **M1**: Apple Pencil input pipeline
- [x] **M2**: Clay state representation (solid profile)
- [x] **M3**: Tool contact + bounded deformation

### In Progress

- [ ] **M4**: Volume conservation (keep total volume constant)
- [ ] **M5**: Flux redistribution with resistance
- [ ] **M6**: Smoothing that preserves volume

### Future

- [ ] **M7**: Hollow clay (inner radius for throwing)
- [ ] **M8**: Opening/pulling/collaring tools
- [ ] **Metal rendering**: 3D lathe visualization

## Running Experiments

The app includes automated experiments to verify simulation behavior:

1. Open the Debug Panel (slider button)
2. Scroll to the **EXPERIMENTS** section
3. Tap the play button next to any experiment
4. Watch the status update (running → pass/fail)

| Experiment | What it Tests |
|------------|---------------|
| Do Nothing Test | Stable FPS with no input |
| Stress Test | Performance under high bin count |
| Reset Repeatability | Deterministic reset |
| Random Poke | No NaN/negative values under abuse |
| Poke Test | Plastic deformation persists |
| Scribble Test | Fast motion doesn't explode |
| Constant Volume | Volume drift during deformation |

## Troubleshooting

### "Untrusted Developer" on iPad

1. Go to Settings → General → VPN & Device Management
2. Find your developer profile
3. Tap "Trust"

### App crashes on launch

- Check Xcode console for error messages
- Ensure you're running on iPad, not iPhone (target is iPad-only)

### No response to touch

- Make sure you're touching within the clay area (center of screen)
- Check that the simulation isn't paused (Debug Panel)

### Poor performance

- Ensure you're running a Release build for best performance
- Close other apps on the iPad
- Check the FPS in the debug overlay

## Contributing

This is a personal project, but the architecture is designed to be extensible:

1. **Add new tools**: Extend `ToolType` enum and add behavior in `SimulationEngine.applyToolInput()`
2. **Add experiments**: Create a new class conforming to `Experiment` protocol
3. **Modify physics**: Edit `ClayState` for state changes, `SimulationEngine` for behavior

## License

Personal project - not licensed for redistribution.
