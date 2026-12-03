# Vigil architecture

Vigil is a native SwiftUI app for iPhone (iOS 27.0+, portrait). It reads Apple Health and turns the data into
Recovery, Sleep and Strain scores, plus running and lifting progress.

Constraints that shape the design:

- HealthKit is read-only. Nothing is written to Apple Health.
- All data stays on the device. There are no accounts, servers, analytics or CloudKit.
- Lifting sessions can be logged in the app. They are stored locally.
- Units are metric by default and switchable to imperial. Appearance is Light, Dark or System.
- The first launch imports 90 days of history and builds 30-day baselines.

Design reference: `Design/*.dc.html` holds one board per screen, and `Design/canvas.json` lists their titles.
Open the boards in a browser.

## 1. Build and test

```sh
# Build (app and widget extension)
xcodebuild -project Vigil.xcodeproj -scheme Vigil \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO build

# Unit tests (Swift Testing, hosted in Vigil.app)
xcodebuild -project Vigil.xcodeproj -scheme Vigil \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO test
```

Use any installed iPhone simulator for `-destination`. Filter tests with `-only-testing:VigilTests/FormatterTests`.

Launch arguments (see `Vigil/App/LaunchConfiguration.swift`):

| Argument | Effect |
|---|---|
| `-VigilMockData` | Force mock data (device builds). |
| `-VigilLiveData` | Force real HealthKit in the simulator. |
| `-VigilMockScenario <name>` | `standard`, `newUser`, `healthAccessDenied`, `noSleepLastNight`, `noRunsThisWeek`, `partialData`, `empty`. |
| `-VigilSkipOnboarding` | Mark onboarding complete at launch. |
| `-VigilResetData` | Wipe the local SwiftData store at launch. |
| `-VigilInMemoryStore` | Do not touch the on-disk store. |

Deep links can be tested with `xcrun simctl openurl booted 'vigil://sleep/night/2026-10-18'`. The routes are
listed in `Shared/Navigation/DeepLink.swift`.

## 2. Project layout

The project uses file-system synchronized groups (`PBXFileSystemSynchronizedRootGroup`). A file added under a
folder becomes part of that folder's target without editing `project.pbxproj`.

| Folder | Compiled into | Contents |
|---|---|---|
| `Vigil/App/` | app | `VigilApp`, `RootView`, `MainTabView`, `AppContainer` (dependency injection), `LaunchConfiguration`, `AppRouter`, `RouteDestinationView`, preview support |
| `Vigil/Core/Models/` | app | Domain value types |
| `Vigil/Core/HealthKit/` | app | `HealthDataSource` protocol, `LiveHealthDataSource`, HealthKit mapping and series processing |
| `Vigil/Core/Mock/` | app | `MockHealthDataSource` and deterministic scenarios |
| `Vigil/Core/Engine/` | app | `ScoreEngine` protocol, `DefaultScoreEngine`, `SplitCalculator`, `BestEffortFinder` |
| `Vigil/Core/Persistence/` | app | SwiftData schema, `PersistenceController`, `SettingsStore`, `DailySummaryStore`, `LiftLogStore` |
| `Vigil/Core/Services/` | app | `VigilRepository`, screen models, history import, widget snapshot, notifications |
| `Vigil/DesignSystem/` | app | Appearance override and shared components such as `vCard()`, rings and chips |
| `Vigil/Features/` | app | One folder per feature: Onboarding, Today, Sleep, Train, Progress, Profile |
| `Shared/` | app and widget | Design tokens, fonts, `LocalDay`, `WidgetSnapshot` and its store, `DeepLink`, `VigilFormatter`, score bands |
| `VigilWidgets/` | widget | Widget bundle, timeline provider, three widgets |
| `VigilTests/` | tests | Swift Testing suites, named after the unit under test |
| `Config/` | none | Info.plists and entitlements |
| `Design/` | none | HTML design boards and the logo kit |

Notes:

- Feature folders may contain subfolders. Private types are prefixed with the feature name (`TodayVitalRow`)
  because all app code lives in one module.
- `Shared/` is compiled into both the app and the widget. It must not reference app-only types.

## 3. Layers and key types

| Layer | Files | Notes |
|---|---|---|
| Domain models | `Vigil/Core/Models/*.swift`, `Shared/Models/*.swift` | `Sendable`, `Codable`, `Hashable` value types in canonical units. |
| Health data source | `Vigil/Core/HealthKit/HealthDataSource.swift` | Async, throwing, nonisolated. "No data" is an empty result, not an error. |
| Score engine | `Vigil/Core/Engine/ScoreEngine.swift` | Pure and deterministic. Time comes only through inputs. |
| Repository | `Vigil/Core/Services/VigilRepository.swift`, `ScreenModels.swift` | `@MainActor`. Returns screen models such as `DayOverview` and `RunDetail`. |
| Settings | `Vigil/Core/Models/Settings.swift`, `Vigil/Core/Persistence/SettingsStore.swift` | `VigilSettings` is a value type, updated through `SettingsStore`. |
| Navigation | `Vigil/App/AppRouter.swift`, `RouteDestinationView.swift`, `Shared/Navigation/DeepLink.swift` | Each tab owns one `NavigationStack`. Routes are registered once. |
| Formatting | `Shared/Formatting/VigilFormatter.swift` | The only place that handles unit conversion and symbols. |
| Design tokens | `Shared/DesignSystem/*.swift` | Colour, type, spacing, radii and motion tokens. |
| Widget snapshot | `Shared/Models/WidgetSnapshot.swift`, `Shared/Storage/WidgetSnapshotStore.swift` | Written by `WidgetSnapshotService`, read by the widgets. |

Data flows in one direction: `HealthDataSource` feeds `ScoreEngine`, the repository caches the results as daily
summaries, and screens read screen models from the repository.

Canonical units are used everywhere and converted only for display, through `VigilFormatter`: metres,
kilograms, seconds, seconds per km (pace), bpm, ms (HRV), breaths per minute, °C (absolute wrist temperature),
SpO₂ as a percentage from 0 to 100, kcal and mL/kg/min.

`LocalDay` (year, month, day) is the key for all daily data. A sleep night belongs to the day the user woke up.
Feature code uses `LocalDay(date, calendar:)` instead of comparing `Date` values.

## 4. Concurrency

The project uses Swift 6 language mode with strict concurrency and the default (nonisolated) isolation, so
`Shared/` code behaves the same in the app and the widget.

- The UI layer is `@MainActor`. Every `@Observable` class (view models, stores, router, container) is annotated
  `@MainActor`.
- The data and engine layers are `Sendable` value types. `HealthDataSource` implementations run their `async`
  methods off the main actor. `ScoreEngine` is synchronous and pure.
- Persistence (`SettingsStore`, `DailySummaryStore`, `VigilRepository`) is `@MainActor` and uses the container's
  `mainContext`. SwiftData `@Model` objects never leave the persistence layer.
- Views load data with `.task` and `.task(id:)`, which cancel automatically.

## 5. Dependency injection and mock data

`AppContainer` builds the dependency graph once and `VigilApp` injects it:

```swift
@Environment(AppContainer.self) private var container      // repository, importer, data source
@Environment(SettingsStore.self) private var settingsStore // settings, formatter, bindings
@Environment(AppRouter.self) private var router
```

Data source selection (`LaunchConfiguration.resolve`):

- Previews and unit tests use mock data and an in-memory store.
- The simulator uses mock data (store `Vigil-Mock`) unless `-VigilLiveData` is passed.
- A device uses live HealthKit (store `Vigil`) unless `-VigilMockData` is passed.

The mock is deterministic (seeded per day) and anchored to the current date, so the simulator always looks
current.

Every screen file ends with previews that use the mock container:

```swift
#Preview { TodayView().vigilPreview() }
#Preview("Partial data") { TodayView().vigilPreview(.partialData) }
```

`AppContainer` exposes two observable signals:

| Property | Changes when | Use |
|---|---|---|
| `dataVersion: Int` | After a refresh, the history import, a settings change, or "Delete local data" | Use it in `.task(id:)` so the screen reloads. |
| `currentDay: LocalDay` | The scene becomes active, at midnight, or when the time or time zone changes | Move the selection to the new day if the old today was selected. |

Repository calls are cheap to repeat. Today's summary is reused for 10 minutes unless new data arrived. Settled
days come from the cache. Cached summaries are invalidated when a setting that changes scores changes (the
settings fingerprint).

Tests construct containers explicitly with a fixed clock:
`AppContainer(configuration: …, calendar: utc, now: { fixedDate })`. See `VigilTests/CoreTests.swift`.

## 6. Design system

Feature code uses tokens instead of literal values:

- Colour: `Color.vX`, for example `.foregroundStyle(.vInkSecondary)` and `.background(Color.vCard)`.
  Groups: surfaces, ink, scores, training, status, sleep stages, heart-rate zones, activity, chart and night.
  The Sleep tab uses the night palette in both appearances.
- Type: `Text("Vitals").vTextStyle(.headline)` or `.font(.vBody)`. All roles scale with Dynamic Type.
  Fonts are Bricolage Grotesque and Figtree (SIL OFL), registered from `Shared/Resources/Fonts`.
- Layout: `VSpacing`, `VRadius`, `VSize.minTapTarget`. Card surface: `.vCard()`.
- Motion: `view.vRiseIn(delay:)`, `.buttonStyle(.vPress)`, `VMotion.ease(duration:)`. All honour Reduce Motion.
- Rings, usable in widgets: `ScoreRing(kind:progress:)` and `ConcentricRings(recovery:sleep:strain:)`.

Colour tokens are dynamic `UIColor`s. The in-app Appearance setting sets the window's
`overrideUserInterfaceStyle` (`Vigil/DesignSystem/Appearance.swift`), so tokens follow it. The Sleep tab forces
the dark scheme in `MainTabView`.

Shared components in `Vigil/DesignSystem/` include cards, score tiles, stat grids, segmented controls, the
floating tab bar (`VTabBar`), day strip, chips, buttons, skeleton and error cards, and chart styles. Browse them in
`Vigil/DesignSystem/DesignSystemGallery.swift` (DEBUG previews).

Other conventions:

- `MainTabView` adds bottom content margins to each tab root so scroll views clear the floating tab bar. Pushed
  screens hide the bar.
- Dynamic Type is capped at `.xxxLarge` in the tab bar. Labels hide at accessibility sizes and VoiceOver labels
  stay.
- Charts use linear interpolation to match the design boards.

## 7. Units, strings and formatting

- Numbers with units are never formatted by hand. Use `settingsStore.formatter` in the app or
  `VigilFormatter(units:)` in the widget.
- Formatter methods return `FormattedValue(value:unit:)`, so the number and unit can be styled separately.
- Dates use `Date.FormatStyle`, never fixed format strings.
- User-facing copy lives in the view and is extracted for localization.

## 8. Persistence, import and widgets

- SwiftData schema `VigilSchemaV3` holds three record types:
  - `SettingsRecord`: a singleton.
  - `DailySummaryRecord`: one per day, with a JSON `DailySummary` payload plus `computedAt`, `engineVersion` and
    `settingsFingerprint`.
  - `LiftSessionRecord`: one per logged lifting session, with a JSON `LiftSession` payload.
  Schema changes need a new `VersionedSchema` and a migration stage.
- The store lives in the app sandbox, with no App Group and no CloudKit. Personal bests found per run are saved
  separately in `Application Support/PersonalBests.json` (`PersonalBestCache`).
- Summary cache rules in `VigilRepository`: a cached day is used when the engine version and settings
  fingerprint match and the day is settled (computed at least 6 hours after the day ended). Otherwise it is used
  only if it was built in this process since the last `invalidateRecent()` and is under 10 minutes old.
  Every build goes through `VigilRepository.buildSummaries(from:through:data:)`, seeded with the cached strain of
  the 86 days before, so single-day reads, refreshes and the import give identical results. Strength workouts
  that appear twice (a third-party app and Apple Watch, over 50 % overlap) count once.
- `HistoryImportService.importHistory()` runs during onboarding. It fetches 90 + 30 days, builds summaries,
  caches them and refreshes the widget snapshot. `refreshRecent()` recomputes every day since the last settled
  one on launch, on foreground and after HealthKit updates. Updates are observed for the whole process (started
  from the app delegate, so background deliveries work) and are coalesced.
- No refresh, widget snapshot or notification sync runs before onboarding completes.
  `AppContainer.deleteAllLocalData()` stops in-flight builds from writing.
- Widgets read only `WidgetSnapshot` from the App Group (`group.com.emreburakunlu.vigil`) through
  `WidgetSnapshotStore`. The app writes it in `WidgetSnapshotService.refresh()` and reloads timelines. When the
  App Group is unavailable (unsigned builds), both sides fall back to a private directory and the widgets show
  placeholder data.
- Notifications are local only (`NotificationService`): a morning summary and a bedtime reminder.

## 9. Naming conventions

- Types are `UpperCamelCase`, with one primary type per file, named after it.
- Screens end in `View` (`SleepNightView`). View models end in `Model` (`@MainActor @Observable`). Subviews are
  prefixed with their feature.
- Design tokens start with `v` or `V`. The prefix is not used for anything else.
- Durations are `TimeInterval` seconds, distances end in `Meters`, energy in `Kilocalories`, heart rate in
  `HeartRate` (bpm).
- Booleans read as assertions (`isPartial`, `hasRoute`). Abbreviations are limited to HR, HRV, VO₂ max and RHR.

## 10. Screen checklist

A screen is complete when:

1. It builds with no warnings under Swift 6 strict concurrency.
2. It matches the design board and uses only design tokens.
3. It loads data through `VigilRepository` or passed-in values, and shows loading, empty and error states.
4. Previews exist for standard data, relevant state scenarios and dark mode.
5. It is usable at the `.accessibility2` Dynamic Type size, with labels on rings, charts and icon-only buttons,
   headers marked, and tap targets of at least 44 pt.
6. Units come from `VigilFormatter`, so switching units in Profile updates the screen.
7. Non-trivial logic has unit tests.

## 11. Signing notes

- App Groups and HealthKit background delivery need a signing identity that supports them. Without an App Group,
  the widgets show placeholder data. Without background delivery, the app still refreshes on launch and
  foreground.
- HealthKit has no data in the simulator, so the simulator uses the mock unless `-VigilLiveData` is passed.
  Real HealthKit testing needs a signed device build.
