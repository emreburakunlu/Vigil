# Vigil

A native iPhone app that reads Apple Health and turns it into daily Recovery, Sleep and Strain scores, with running and lifting progress. All data stays on the device.

## Screenshots

> Placeholder. Add screenshots to `docs/screenshots/` and link them here.

<!--
| Today | Sleep | Train | Progress |
|---|---|---|---|
| ![Today](docs/screenshots/today.png) | ![Sleep](docs/screenshots/sleep.png) | ![Train](docs/screenshots/train.png) | ![Progress](docs/screenshots/progress.png) |
-->

## Features

- **Today.** Recovery, Sleep and Strain rings for a selected day, with a day strip and vitals compared to a 30-day personal baseline. Detail screens for Recovery, Strain and each metric.
- **Sleep.** Nightly score, sleep stages (hypnogram), a monthly calendar and trends. The tab uses its own night palette.
- **Train.**
  - Runs: distance, pace, heart rate, splits, route map and personal bests.
  - Lifting: strength workouts from Apple Health.
  - Lift logging: start a workout in Vigil and record movements, sets, reps and weight.
- **Progress.** Running, lifting and body trends, including pace at a similar heart rate.
- **Profile.** Units (metric or imperial), appearance (light, dark or system), heart-rate zones, goals, notification settings, and export of all data as CSV and JSON.
- **Onboarding.** Health access, a short profile, goals, and a 90-day history import.
- **Widgets.** Three Home Screen widgets: Recovery, daily scores and weekly progress.
- **Notifications.** A morning summary and a bedtime reminder, scheduled locally.
- **Deep links.** `vigil://` URLs open specific screens, for example a sleep night.
- **Accessibility.** Dynamic Type, VoiceOver labels on rings and charts, and Reduce Motion support.

## Tech stack

- Swift 6 with strict concurrency
- SwiftUI and Swift Charts
- SwiftData for local storage
- HealthKit (read-only)
- WidgetKit and App Groups
- Swift Testing for unit tests
- No third-party dependencies

## Architecture overview

Data flows in one direction. A `HealthDataSource` provides raw health data, the pure `ScoreEngine` computes scores, `VigilRepository` caches daily summaries, and SwiftUI screens read screen models from the repository.

- `HealthDataSource` has two implementations: `LiveHealthDataSource` (HealthKit) and `MockHealthDataSource` (deterministic scenarios).
- `ScoreEngine` is deterministic and side-effect free. Time comes only through its inputs, so it is easy to test.
- The UI layer is `@MainActor`. The data and engine layers use `Sendable` value types.
- The widgets never touch HealthKit. They read a `WidgetSnapshot` that the app writes to a shared App Group container.
- Design tokens for colour, type, spacing and motion live in `Shared/DesignSystem` so the app and the widgets look the same.

See [Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md) for the full document.

## Getting started

### Requirements

- macOS with Xcode 27 or later
- An iOS 27.0+ simulator, or an iPhone running iOS 27.0 or later

### Build and run

1. Clone the repository and open `Vigil.xcodeproj` in Xcode.
2. Select the `Vigil` scheme and an iPhone simulator.
3. Press Run.

The simulator uses generated mock data, so the app is populated without any Health data. To use real HealthKit data, run on a device. This needs your own signing team, and the App Group and HealthKit capabilities.

Useful launch arguments:

| Argument | Effect |
|---|---|
| `-VigilMockData` | Use mock data on a device. |
| `-VigilLiveData` | Use real HealthKit in the simulator. |
| `-VigilMockScenario <name>` | Pick a scenario: `standard`, `newUser`, `healthAccessDenied`, `noSleepLastNight`, `noRunsThisWeek`, `partialData`, `empty`. |
| `-VigilSkipOnboarding` | Skip onboarding. |
| `-VigilResetData` | Wipe the local store at launch. |

### Command line build

```bash
xcodebuild -project Vigil.xcodeproj -scheme Vigil \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO build
```

### Tests

```bash
xcodebuild -project Vigil.xcodeproj -scheme Vigil \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO test
```

Replace the simulator name with one you have installed. The suites cover the score engine, HealthKit mapping, persistence, the data pipeline, formatting, widgets, notifications and the presentation logic of each screen.

## Project structure

```text
Vigil/            App target
  App/            Entry point, dependency container, routing
  Core/           Models, HealthKit, mock data, score engine, persistence, services
  DesignSystem/   Shared SwiftUI components
  Features/       Onboarding, Today, Sleep, Train, Progress, Profile
VigilWidgets/     Widget extension
Shared/           Code used by both targets: design tokens, fonts, formatting, widget snapshot
VigilTests/       Unit tests
Config/           Info.plists and entitlements
Design/           HTML design boards and the logo kit
Docs/             Architecture document
```

## Privacy and data handling

- Vigil reads sleep, heart rate, heart rate variability, workouts, running routes, activity and body weight from Apple Health, only with your permission.
- Vigil does not write to Apple Health.
- Scores, settings and logged lifting sessions are stored on the device. Widgets read a snapshot from a shared App Group container on the same device.
- There are no accounts, servers, analytics, advertising or third-party SDKs. No data leaves the device.
- Notifications are scheduled locally.
- You can revoke Health access in iOS Settings, and delete local data in the app.

The full policy is in [privacy.html](privacy.html).

## Status and roadmap

Version 1.0 is in development. The features above are implemented.

Possible next steps:

- Optionally save logged workouts to Apple Health.
- More widget layouts.
- Localization beyond English.

## Contact

GitHub: [@emreburakunlu](https://github.com/emreburakunlu)

## Licenses

The project license has not been chosen yet. The bundled fonts, Bricolage Grotesque and Figtree, are licensed under the SIL Open Font License. See `Shared/Resources/Fonts/`.
