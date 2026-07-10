# RideGuard 🛡️

**A passenger-safety co-pilot for cab rides that lives on your Lock Screen.**

When you take an Uber/Ola alone — especially at night — you end up repeatedly
unlocking your phone, opening Maps, and checking "is the driver still going the
right way?". RideGuard removes that friction. It passively monitors your ride
against the expected route and surfaces a **glanceable status on the Lock Screen
and Dynamic Island** (via iOS Live Activities) — so you *never have to open an
app to feel safe*.

Crucially, it's **smart about deviations**: taking a different-but-valid road
(traffic, a faster route) is shown calmly as "New route", while genuinely
*heading away* from your destination or *stopping somewhere odd* escalates to a
check-in and, if unanswered, an emergency.

> Built as a portfolio project to show off ActivityKit (Live Activities +
> Dynamic Island), MapKit, CoreLocation, and a real geospatial deviation engine
> with a clean escalation state machine.

---

## The core idea: a 4-tier escalation ladder

| Tier | When | What the user sees | Sound? |
|------|------|--------------------|--------|
| 🟢 **Normal** | On the expected route | ETA + "on track" on the Lock Screen | silent |
| 🔵 **Alternate** | Off the drawn line **but still progressing** to the destination | "Driver took a different route — heavier traffic / faster" | silent |
| 🟡 **Check-in** | Off-route **and not getting closer**, or an odd sustained stop | "Are you okay?" with a countdown | buzzes |
| 🔴 **Emergency** | Countdown expires **or** manual SOS | Live location + audio shared with guardians, one-tap *Call Police* | alerts |

The magic is in tier 🔵 vs 🟡. A naïve "you left the route!" alert fires every
time a driver takes a legit shortcut and quickly gets ignored (alert fatigue).
RideGuard only alarms when you're off-corridor **and** the distance to your
destination is *not* shrinking.

---

## Live ride vs demo

| Mode | What it does |
|------|----------------|
| **Live ride** | You search a destination → Apple MapKit builds the expected driving route → phone GPS feeds the same `DeviationEngine`. Optional **Open in Uber** / **Google Maps** deep links (same dropoff; they don't feed RideGuard). |
| **Demo** | Scripted GPS scenarios so you can show every alert branch at your desk. |

Uber/Google Maps cannot hand RideGuard a live trip. RideGuard always watches **your** GPS against **your** planned route.

---

## How the engine decides (the interesting part)

`DeviationEngine` consumes a stream of `LocationSample`s and, for each one,
produces a `DeviationAssessment` (tier + ETA + reason). The logic, in order:

1. **Almost there?** Near the destination → `normal` ("Arriving").
2. **Odd stop?** Stationary for longer than a threshold *and* far from the
   destination → `checkIn`.
3. **On corridor?** Within ~55 m of the planned polyline → `normal`.
4. **Off corridor (>130 m)?** Look at progress over a short window:
   - still closing the gap to the destination → `alternate` (reassure)
   - not getting closer → `checkIn` (the real worry)
5. Otherwise a small detour → stay `normal`.

Geospatial math (`GeoMath`) is a small, pure, unit-tested library: haversine
distance, initial bearing, and clamped point-to-segment (cross-track) distance,
plus remaining-distance-along-route.

```
LocationSample ─▶ DeviationEngine.assess() ─▶ DeviationAssessment(tier, eta, …)
                                                     │
TripViewModel (state machine) ◀──────────────────────┘
      │  ├─ starts/stops the check-in countdown
      │  ├─ begins rolling audio capture on concern
      │  ├─ escalates to emergency (guardians + audio + Call Police)
      │  └─ pushes updates to the Live Activity
      ▼
Lock Screen / Dynamic Island  (RideGuardWidget)
```

---

## Safety features

- **Smart route-deviation detection** (the engine above).
- **"Are you okay?" check-in** with a configurable countdown before anything is
  sent — so a scared or incapacitated passenger is still protected.
- **Trusted guardians** get your **live location + a rolling audio clip** if it
  escalates (audio starts capturing the moment we're *concerned*, so guardians
  get context from *before* the alert).
- **One-tap Call Police** (opt-in). iOS never lets an app silently place an
  emergency call, so this pre-fills the dialer for a single tap — the correct,
  honest behavior.
- **Manual SOS** any time.
- **"I'm safe"** stands everything down and tells guardians it was a false alarm.

---

## Project structure

```
RideGuard/
├─ project.yml                 # XcodeGen spec (app + widget + tests)
├─ Shared/
│  └─ RideActivityAttributes   # ActivityKit contract + RideAlertTier (shared app⇄widget)
├─ RideGuard/                  # app target
│  ├─ App/                     # @main + ContentView (dashboard, overlays)
│  ├─ Engine/                  # GeoMath + DeviationEngine  ← the brains
│  ├─ Models/                  # Place, PlannedRoute, Guardian, scenarios, sample data
│  ├─ Services/                # LiveActivity, Location, RideSimulator, Audio, GuardianAlerts
│  ├─ ViewModels/              # TripViewModel — the escalation state machine
│  ├─ Views/                   # map, status card, check-in, emergency, settings
│  └─ Resources/               # Info.plist, Assets
├─ RideGuardWidget/            # widget extension: Lock Screen + Dynamic Island
└─ RideGuardTests/             # unit tests for GeoMath + DeviationEngine
```

---

## Running it

> **Requires full Xcode (not just Command Line Tools).** Live Activities need the
> iOS SDK + a Simulator/device. Install Xcode from the Mac App Store first.

```bash
# 1. Install the project generator (once)
brew install xcodegen

# 2. Generate the Xcode project
cd RideGuard
xcodegen generate

# 3. Open and run
open RideGuard.xcodeproj
# Select the "RideGuard" scheme → an iPhone 15 Pro simulator → Run (⌘R)
```

Because you can't always drive around while developing, the app also ships with a
**Demo** tab of scripted scenarios:

- **On route** — stays 🟢.
- **Alternate route** — leaves the line but keeps progressing → 🔵 with a reason.
- **Wrong turn** — heads away from the destination → 🟡 check-in → 🔴 if you
  don't tap "I'm safe".
- **Odd stop** — the car parks somewhere random → 🟡 check-in.

For a **real** test: use **Live ride**, allow Location, search a nearby place,
tap **Start live monitoring**, then optionally **Open in Uber**. Lock the phone
(**⌘L** on Simulator) to watch the Live Activity. On Simulator, set a custom
location (Features → Location) or use Freeway Drive to move the GPS.

Run the tests with **⌘U**.

### Live Activities notes
- Enable *Settings → Face ID & Passcode → Live Activities* (and per-app) in the
  simulator/device.
- Live Activities require **iOS 16.2+** (the deployment target).
- The app icon is an intentional placeholder — drop in a 1024×1024 PNG at
  `RideGuard/Resources/Assets.xcassets/AppIcon.appiconset` to brand it.

---

## Honest limitations (by design)

This is a demo of the *experience and engineering*, not a shipping product:

- **No Uber/Ola trip feed.** Those apps don't expose your live route to third
  parties. Live mode uses a destination you set + MapKit Directions + your GPS.
  **Open in Uber / Google Maps** only deep-links the same destination.
- **Guardian alerts and audio delivery are simulated** — the *logic and UX* are
  real (who is told what, in what order), but there's no backend sending SMS or
  streaming audio. `GuardianAlertService` is where a real backend would plug in.
- **Background GPS** works best with Always location permission; When In Use
  still works while the app is open / briefly in background.
