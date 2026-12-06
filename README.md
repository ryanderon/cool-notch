# CoolNotch

A macOS menu-bar app that turns the MacBook notch into an interactive panel: live activities, widgets,
a file tray, a drop area, a pair of watching eyes, and a Tamagotchi-style pet. Built to cost almost
nothing while idle.

Coding and design rules for contributors and AI sessions are in [`CLAUDE.md`](CLAUDE.md).

## Features

- **Notch shell**: closed / live activity / open states, hover feedback, handler pill on screens without a
  notch, fullscreen rules, fine-tuning of the notch size. Solid, translucent, or Liquid Glass panel.
- **Lofi theme**: four palettes (Rainy window by default), film grain, rain behind the open nook, and a
  glow around the notch when something needs attention.
- **Gestures**: swipe down to open, up to close, left/right to change track (only while hovering the notch).
- **Live activities**: media (with an audio-reactive visualizer), files tray, calendar, app update,
  Bluetooth, battery, timer ended, Claude Code, output volume, brightness. Optionally CoolNotch takes the
  volume, brightness, and keyboard backlight keys so the notch replaces the macOS display for them.
- **Nook widgets**: Media Player, Mirror, Notes, Calendar, Shortcuts, To-dos, Timer, Clipboard, Pulse
  (CPU, memory, network, battery), in a reorderable cell grid.
- **Tray and Drop Area**: drag files, images, links, or text from any app or the desktop onto the notch to
  keep them or AirDrop them; drag them back out, or paste straight into the tray.
- **Teleprompter**: a script that scrolls right under the camera.
- **Claude**: live status of Claude Code sessions through hooks, each session and subagent drawn as a
  pixel character that acts out what it is doing; Allow and Deny for permission requests straight from
  the notch; and a chat that uses your own API key.
- **Eye**: eyes that follow the cursor, blink, get sleepy, and react to Claude and alerts.
- **Pet**: a pixel pet with stats that change over time and never needs a timer; it listens to music,
  watches Claude work, and opens an umbrella when it rains in the nook.

## Requirements

- macOS 26 or later, Apple Silicon
- Xcode 26 or later
- Spotify desktop app for media features

## Building

1. Open `CoolNotch.xcodeproj` in Xcode.
2. Select the **CoolNotch** scheme and press ⌘R.

The app has no Dock icon. Right-click the notch for **Settings…** and **Quit**.

## Permissions

Each permission is requested in context, the first time a feature needs it:

| Permission | Used for |
| --- | --- |
| Automation (Spotify) | Play, pause, next, previous, artwork |
| Audio capture | The visualizer reacting to Spotify's audio (Spotify only, never the microphone) |
| Calendars | Calendar widget and live activity |
| Camera | Mirror widget |
| Bluetooth | Bluetooth live activity |
| Notifications | "Pet is hungry" alerts |
| Accessibility | The eyes reacting to typing, and taking the volume and brightness keys (both optional) |

## Tests

Pure logic (coordinator, live activity rules, layout, gestures, pet stats, calendar rules, parsers) is
covered by Swift Testing suites in `CoolNotchTests`. Run them with ⌘U.

## Releasing updates

Updates use [Sparkle 2](https://sparkle-project.org) with a static appcast attached to GitHub Releases.

1. Raise **Version** and **Build** in the target settings (Sparkle compares Build numbers).
2. Product → Archive → Distribute App → Direct Distribution, then export `CoolNotch.app`.
3. Zip it into a releases folder outside the repo:
   `ditto -c -k --keepParent CoolNotch.app ~/CoolNotchReleases/CoolNotch-X.Y.zip`
4. Generate the signed appcast with Sparkle's `generate_appcast` (found in the Sparkle package artifacts):
   `generate_appcast ~/CoolNotchReleases --download-url-prefix https://github.com/ryanderon/cool-notch/releases/download/vX.Y/`
5. Create the GitHub release `vX.Y` and attach both the zip and `appcast.xml`.

The Sparkle private key lives in the login Keychain. Keep a backup outside the repository and never commit it.

## Privacy

No analytics and no accounts. The only network calls are Spotify artwork downloads and the Sparkle update
check (which can be turned off in About). Notes, to-dos, tray items, and pet data are stored as JSON in
`~/Library/Application Support/CoolNotch/`.
