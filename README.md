<p align="center">
  <img src="Resources/AppIcon-1024.png" width="160" alt="Rim icon">
</p>

<h1 align="center">Rim</h1>

<p align="center">Turn your MacBook trackpad edges into volume and brightness sliders.</p>

---

Rim is a small menu bar app for macOS. Press down on the edge of your trackpad and drag up or down:

- **Right edge** changes the volume
- **Left edge** changes the built-in display brightness
- **Double-tap the top of the right edge** to mute or unmute

A glass level indicator slides in on the matching side of the screen and fills as you drag. The pointer stays put while you slide, and the trackpad gives a light haptic tick every 10%.

Normal use is unaffected. A slide only starts when you physically press at the edge and drag, so moving the pointer, scrolling and multi-finger gestures behave as usual. A click at the edge without a drag goes through as a normal click.

## Requirements

- macOS 13 Ventura or later
- A built-in trackpad or Magic Trackpad
- Xcode Command Line Tools (`xcode-select --install`) to build

## Install

```sh
git clone https://github.com/hs487667/rim.git
cd rim
./build.sh --install
open ~/Applications/Rim.app
```

`./build.sh` alone builds `build/Rim.app` without installing it.

On first launch macOS asks for **Accessibility** access. Rim needs it to detect the press at the edge and to keep the pointer still while you slide. Grant it in System Settings → Privacy & Security → Accessibility. Without it, Rim falls back to sliding without a press.

The build is ad-hoc signed, so macOS treats every rebuild as a new app. After rebuilding, remove Rim from the Accessibility list and add it again.

## Settings

Everything lives in the menu bar icon:

| Setting | Options |
| --- | --- |
| Left Edge / Right Edge | Volume, Brightness, Off |
| Edge Width | Narrow, Normal, Wide |
| Sensitivity | Low, Normal, High |
| Press and Drag to Slide | On (default) or slide without pressing |
| Double-Tap Top Corner to Mute | On / Off |
| Haptic Ticks | On / Off |
| Launch at Login | On / Off |

## Limitations

- Brightness works on the built-in display only. External monitors need DDC, which Rim doesn't support.
- Outputs without a software volume (some HDMI and DisplayPort audio) can't be adjusted; the indicator shows "Fixed".
- Rim reads touches through Apple's private MultitouchSupport framework and sets brightness through the private DisplayServices framework. A future macOS update could break either.

## How it works

| File | Role |
| --- | --- |
| `Sources/CShim/shim.c` | Loads MultitouchSupport and DisplayServices at runtime and forwards raw touch frames |
| `Sources/RimCore/GestureTracker.swift` | Turns touch frames into edge-slide events; pure Swift, fully unit tested |
| `Sources/Rim/CursorLock.swift` | Event tap that holds back edge clicks and freezes the pointer during a slide |
| `Sources/Rim/Controls.swift` | Volume through CoreAudio, brightness through DisplayServices |
| `Sources/Rim/HUD.swift` | The level indicator |
| `scripts/make-icon.swift` | Renders the app icon |

Check what your trackpad reports with:

```sh
swift build && .build/debug/Rim --probe 10
```

Run the tests with:

```sh
swift test
```

## License

[MIT](LICENSE)
