# Ironmile

**A native iOS app for strength training and running. It logs every set, forecasts your strength and tracks runs with GPS.**

![iOS 18+](https://img.shields.io/badge/iOS-18%2B-000000?logo=apple)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0D96F6)
![SwiftData](https://img.shields.io/badge/Storage-SwiftData-5856D6)
![Dependencies](https://img.shields.io/badge/dependencies-none-34C759)

The name joins the two halves of the app: *iron* for the weights, *mile* for the runs.

<p align="center">
  <img src="docs/screenshots/03-workout.png" width="240" alt="Logging a workout">
  &nbsp;
  <img src="docs/screenshots/05-strength.png" width="240" alt="Strength curve with forecast">
  &nbsp;
  <img src="docs/screenshots/08-run-detail.png" width="240" alt="Run with pace-coloured route">
</p>

## The idea

Most gym apps either log sets well or analyse them well, and the good analysis usually sits behind a subscription. I wanted one app that does both, plus running, without an account or a cloud backend:

- **Fast logging in the gym.** Big tap targets. Each set is prefilled with last time's numbers, and the rest timer starts on its own.
- **Answers, not just charts.** Am I actually getting stronger? Where will my bench press be in 8 weeks? Am I losing or gaining weight?
- **Running in the same app.** GPS tracking with splits, a pace-coloured map and personal bests.
- **Private by design.** All data stays on the phone. JSON/CSV export covers backups.

The interface is in German, my own language. The code, comments on architecture and this README are in English.

## Features

### Strength training
- Start an empty workout or one from a plan (Push/Pull/Legs, Upper/Lower, Full Body templates, or your own)
- Library of 60+ exercises with primary and secondary muscles. You can add your own exercises.
- Every set shows **what you did last time**. Warm-up and working sets are matched separately.
- Set types (warm-up, working, drop set, to failure), supersets, notes, reordering
- **Rest timer**: starts when you tick off a set, adjustable by ±15 s, sends a notification and shows a **Live Activity** on the lock screen and in the Dynamic Island
- **Plate calculator** (which plates per side, based on the plates you own) and **warm-up calculator**
- **Live personal-record detection** while you train: heaviest weight, best estimated 1RM, most reps, best set volume
- **Progression coach** (optional, off by default): suggests the next weight and reps from your last sessions using double progression, and spots stalls with a deload suggestion. One tap fills in the open sets. The card has a slowly rotating gradient border so it stands apart from the rest of the app.

### Muscles
- **Muscle heatmap** on a front and back body diagram: working sets per muscle over the last 7 days (primary muscle counts 1, secondary 0.5) against a 10–20 set target
- **Recovery view**: which muscles are still recovering and which muscle groups are good to train today
- Every exercise shows its primary and secondary muscles on the diagram

### Analytics
- 12-week overview of workouts, sets and volume per week
- **Strength curve per exercise** (estimated 1RM, top weight or volume) over 1M / 3M / 1Y / all
- **Strength forecast** for 4, 8 and 12 weeks, with an uncertainty band
- Trend badge per exercise (rising, flat or falling, in % per week)
- Records feed and a GitHub-style activity heatmap for training and running days

### Body
- **Body-weight tracking** with a smoothed trend line. It shows whether you are losing or gaining, and how fast.
- Weekly rate turned into an estimated daily calorie surplus or deficit
- **Calorie calculator**: BMR, maintenance calories, a target for your goal and a macro split

### Running
- GPS run tracking with start, pause and finish, plus big readouts for time, distance, current and average pace
- Keeps recording with the screen locked, and shows a **Live Activity** with time, distance and pace
- **Spoken announcement every kilometre**: time and pace, while other audio is lowered
- After the run: a **map coloured by pace**, kilometre splits, elevation gain and fastest segments
- Weekly distance, pace trend and **personal bests** for 1 km, 5 km, 10 km and half marathon

### Data
- Everything is stored locally with SwiftData
- Full **JSON backup and restore** and a **CSV export**, both via the share sheet

## Screenshots

| Training | Plan | Workout |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01-training.png" width="230"> | <img src="docs/screenshots/02-plan.png" width="230"> | <img src="docs/screenshots/03-workout.png" width="230"> |
| **Analytics** | **Strength forecast** | **Body weight** |
| <img src="docs/screenshots/04-analytics.png" width="230"> | <img src="docs/screenshots/05-strength.png" width="230"> | <img src="docs/screenshots/06-bodyweight.png" width="230"> |
| **Running** | **Live run** | **Run summary** |
| <img src="docs/screenshots/07-running.png" width="230"> | <img src="docs/screenshots/09-live-run.png" width="230"> | <img src="docs/screenshots/08-run-detail.png" width="230"> |

<p align="center">
  <img src="docs/screenshots/10-live-activity.png" width="230" alt="Live Activity on the lock screen"><br>
  <sub>Live Activity on the lock screen during a run</sub>
</p>

<sub>Screenshots use generated sample data.</sub>

## Tech stack

| Area | Technology |
|---|---|
| Language | Swift 6 (core package), Swift 5 language mode in the app target |
| UI | SwiftUI (iOS 18 tab API, `@Observable`, Liquid Glass on iOS 26+) |
| Persistence | SwiftData, schema kept CloudKit-compatible |
| Charts | Swift Charts |
| Maps & location | MapKit for SwiftUI, Core Location (`CLLocationUpdate.liveUpdates`, `CLBackgroundActivitySession`) |
| Lock screen | ActivityKit + WidgetKit (Live Activities, Dynamic Island) |
| Audio & alerts | AVSpeechSynthesizer, UserNotifications, sensory feedback |
| Tests | Swift Testing |
| Project | XcodeGen (`project.yml`). The `.xcodeproj` is generated, not committed. |
| Dependencies | None |

## Architecture

```
Packages/IronmileCore/   Pure Swift package: all maths and domain logic, no UI, no SwiftData
Ironmile/
  App/                   Entry point, tab navigation, app state
  Models/                SwiftData models
  Services/              Workout, plan, analytics, backup, rest timer, run tracker
  Features/              SwiftUI screens by area (Workout, Plans, Analytics, Body, Run, ...)
  Resources/             Exercise library (JSON), assets
IronmileWidgets/         Live Activities for the rest timer and runs
Shared/                  ActivityKit attributes shared by app and widget extension
project.yml              XcodeGen project definition
```

Key decisions:

- **Logic in a separate package.** 1RM, forecasting, record detection, GPS filtering, splits, best efforts, weight trend, calories and backup encoding all live in `IronmileCore`, a plain Swift package. It runs `swift test` in about a second, with no simulator.
- **SwiftData models that CloudKit can sync later.** Every property has a default, every relationship is optional, and there are no unique constraints. iCloud sync can be switched on later without a migration.
- **Generated Xcode project.** `project.yml` is the single source of truth, which keeps merge conflicts and signing details out of git.

## Under the hood

- **Estimated 1RM**: Epley formula `weight × (1 + reps / 30)`, using only sets with 12 reps or fewer and the best set per session.
- **Strength forecast**: weighted linear regression over the last 12 weeks. Recent sessions count more (half-life of 4 weeks), and growth is capped at 1.5 % per week to stay realistic. The band comes from the spread of the residuals. A forecast is shown only after 4 sessions.
- **Body-weight trend**: time-aware exponential smoothing (10 % per day) filters out daily water swings. The weekly rate is a regression over the last 28 days, converted to kcal/day with 7,700 kcal per kg.
- **Calories**: Mifflin-St Jeor BMR × activity factor. The macro split is protein 2 g/kg, fat at least 0.8 g/kg or 25 %, and carbs for the rest.
- **GPS filtering**: points with more than 20 m accuracy or an implied speed above 12 m/s are dropped. Current pace uses a rolling 30-second window. Pauses split the track into segments, so no false straight lines appear on the map.
- **Personal bests**: a sliding window over every recorded route finds the fastest 1 km, 5 km, 10 km and half marathon, not just whole runs of that length.

## Getting started

Requirements: a Mac with Xcode (iOS 18 SDK or newer) and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
```

```bash
git clone https://github.com/maxipaas/ios-gym-app.git
cd ios-gym-app
xcodegen generate
open Ironmile.xcodeproj
```

Choose a simulator and press ▶.

To install on a real iPhone, add your own development team. The file is git-ignored:

```bash
echo 'DEVELOPMENT_TEAM = YOUR_TEAM_ID' > Config/Local.xcconfig
```

In debug builds, launch with the argument `-sampleData` to fill an empty database with about six months of generated workouts, runs and weigh-ins.

## Tests

```bash
cd Packages/IronmileCore && swift test
```

64 tests cover 1RM, forecasting, records, progression logic, muscle volume, plate and warm-up calculators, run maths (distance, pace, splits, GPS filter, best efforts), weight trend, calories and backup round-trips.

## Roadmap

- [x] Workout logging, history, backup
- [x] Plans, rest timer with Live Activity, plate and warm-up calculators
- [x] Strength analytics, forecasts, records, body weight, calorie calculator
- [x] GPS run tracking with Live Activity, voice feedback and personal bests
- [x] Progression coach with next weight and reps, deload on stalls
- [x] Muscle heatmap with weekly volume and recovery
- [ ] Animated exercise demos, drawn in SwiftUI per movement pattern
- [ ] Apple Health and Apple Watch
- [ ] iCloud sync
