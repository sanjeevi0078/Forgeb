<![CDATA[<div align="center">

<br />

```
    ╭─────────────────────────────────────────╮
    │                                         │
    │         🌿  F O R G E                  │
    │                                         │
    │   You are what you repeatedly do.       │
    │                                         │
    ╰─────────────────────────────────────────╯
```

<br />

[![Swift](https://img.shields.io/badge/Swift-5.9-FA7343?logo=swift&logoColor=white)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-17+-000000?logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-✓-007AFF?logo=apple&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![SwiftData](https://img.shields.io/badge/SwiftData-✓-34C759?logo=apple&logoColor=white)](https://developer.apple.com/xcode/swiftdata/)
[![HealthKit](https://img.shields.io/badge/HealthKit-✓-FF2D55?logo=apple&logoColor=white)](https://developer.apple.com/health-fitness/)

<br />

**A living organism that grows when you do.**  
Forge tracks your identity habits as a breathing tree — each branch a domain of your life,  
each leaf a habit you chose. Neglect makes limbs sleep. Consistency makes them bloom.

<br />

</div>

---

## What is this?

Most habit apps are scoreboards. Forge is a companion.

It renders your identity as a **living organism** — a tree-like form drawn entirely in `Canvas` using custom Bézier curves. Your domains (Research, Fitness, Reading, etc.) are limbs. Your habits are sub-branches. Every day you log habits, the organism responds: limbs grow, brighten, shimmer. Days you miss, they dim and curl inward — resting, never punishing.

The organism never judges. It waits.

---

## Architecture at a glance

```
Forge/
├── App/
│   ├── ForgeApp.swift          # ModelContainer + health/normalizer injection
│   └── RootView.swift          # Onboarding gate → OrganismHomeView
│
├── Views/
│   ├── Onboarding/             # 3-step builder: name → domains → weights
│   └── IdentityTab/            # Identity settings + Developer tools
│
├── Forms/
│   └── Organism/
│       ├── OrganismHomeView.swift    # Full-screen flagship renderer
│       ├── OrganismGeometry.swift    # Pure Bézier geometry builder
│       ├── OrganismCanvas.swift      # SwiftUI Canvas renderer (Animatable)
│       └── QuickLogSheet.swift       # Focused logging micro-sheet
│
├── Health/
│   ├── HealthKitManager.swift        # HKHealthStore queries (steps, sleep, workouts)
│   ├── LiveHealthProvider.swift      # Foreground-only HK refresh
│   └── MockHealthProvider.swift      # Simulator fallback
│
├── Pipeline/
│   ├── SignalNormalizer.swift         # Sensor → 0–1 signal normalization
│   ├── LiveSensorDataSource.swift     # 30-day HK history queries
│   └── DataSource.swift              # Protocol + active typealias
│
├── Coach/
│   ├── CoachProvider.swift            # Protocol + CoachMessage type
│   ├── TemplateCoachProvider.swift    # Free, always-on; splitmix64 day-stable picker
│   └── CoachProviderStubs.swift       # FoundationModel + ClaudeAPI stubs
│
├── Analytics/
│   ├── AnalyticsEngine.swift          # DomainTrend, BookProjection, IdentityTrend
│   └── NudgeEngine.swift              # Priority-ranked Nudge list
│
└── watchOS/
    └── WatchSender.swift              # WCSession bridge for complication
```

---

## The Organism — how it works

### Geometry

Limbs are **cubic Bézier curves** built in `buildOrganismGeometry()`:

- **Attachment point** — sampled along the trunk curve at a rank-weighted `t`
- **Angle** — alternating left/right fan, 35° wide at bottom narrowing to ~10° at top
- **Length** — scaled by domain weight × height position
- **Ctrl1** — lifted proportionally to consistency (thriving limbs reach up)
- **Ctrl2** — for dormant limbs (vitality < 0.30), pulled inward so the tip curves back toward the trunk, reading as "sleeping, not dead"

### Vitality → Visual

| Vitality | State | Opacity | Geometry |
|----------|-------|---------|----------|
| ≥ 0.70 | Thriving | 0.82 – 1.0 | Full reach + shimmer dot traveling along limb |
| 0.30 – 0.70 | Fading | 0.38 – 0.82 | Amber urgency ring pulses |
| < 0.30 | Dormant | 0.16 – 0.38 | 18% shorter, curled inward, small closed bud |
| Rest day | Resting | 0.42 | Calm, even, breathing slowly |

### Animation layers

```
breathScale     3.2 s easeInOut repeatForever         — organism breathes
swayOffset      5.1 s easeInOut repeatForever          — lateral sway ±2.5 pt
shimmerPhase    TimelineView 15 fps, 8-s cycle         — bright dot along thriving limbs
particleMotes   TimelineView 15 fps, 5 colored motes   — drift up from core, loop
wakeBloom       once on first layout                   — core ring expands + fades
tweenProgress   0.65 s spring on signal change         — limb growth/shrink tween
```

### Touch & haptics

- **Tap limb** → ripple ring expands at bud + `UIImpactFeedbackGenerator(.soft)`
- **Log habit** → 6-dot spark burst at bud in domain color + `UIImpactFeedbackGenerator(.light)`
- **Score hits 100** → `UINotificationFeedbackGenerator(.success)` + warm celebration overlay

---

## Coach system

The coach speaks from **real analytics**, never generic platitudes.

```swift
protocol CoachProvider: AnyObject {
    func dailyMessage(report: AnalyticsReport, nudges: [Nudge], isRestDay: Bool) -> CoachMessage?
}
```

**Priority order:** decline (≥15% drop) → momentum (≥10% gain) → book-pace slip (≥5 days late) → identity trend (±5%)

Templates use a **splitmix64-style day-stable hash** so phrasing varies daily but stays consistent within a day.

Swap `ActiveCoachProvider` in `CoachProvider.swift` to upgrade to on-device Foundation Models or the Claude API — stubs are already in place.

---

## HealthKit integration

Foreground-read only (no background delivery required — works with a free Apple Developer account):

| Signal | Query type | Cadence |
|--------|-----------|---------|
| Steps | `HKStatisticsCollectionQuery` daily buckets | Scene active |
| Workouts | `HKSampleQuery` sum per day | Scene active |
| Sleep | `HKSampleQuery` asleep-value filter | Scene active |
| Heart rate | `HKSampleQuery` latest sample | Scene active |

Simulator → `MockDataSource` fallback (seeded 30-day history).

---

## Getting started

### Requirements

- Xcode 15.2+
- iOS 17+ target or simulator
- Free Apple Developer account (no paid team needed)

### Build

```bash
git clone https://github.com/sanjeevi0078/Forgeb.git
cd Forgeb
xcodegen generate --spec project.yml   # only needed if you add/remove Swift files
open Forge.xcodeproj
```

Select the **Forge** scheme → your device or simulator → Run.

> **First launch:** You'll see the 3-step onboarding flow (name → domains → weights). Real data starts populating once you grant HealthKit permissions.  
> **Developer mode:** Tap _Identity → scroll to bottom_ to load demo data or clear all data.

---

## Phases shipped

| Phase | Theme | Key changes |
|-------|-------|-------------|
| 1–4 | Foundation | Canvas renderer, Bézier geometry, SwiftData schema, analytics engine |
| 5 | Upgrade A+B | Ghost projections (trend forecasts), urgency rings, graph view |
| Make It True | Real product | Real onboarding, HealthKit live data, Coach architecture, rest-day toggle |
| **Phase 7** | **Companion posture** | **Dormant state, wake animation, idle life, completion sparks** |

---

## Roadmap

- [ ] `FoundationModelCoachProvider` — on-device LLM coaching (iOS 18+)
- [ ] `ClaudeAPICoachProvider` — expressive coaching via Anthropic API
- [ ] watchOS complication — score + top nudge on watch face
- [ ] Widget — organism thumbnail + today's score on Home Screen
- [ ] Background delivery — workout auto-log via HealthKit observer (paid team)
- [ ] Social — share a "day snapshot" of your organism

---

<div align="center">

<br />

*Built with SwiftUI · SwiftData · HealthKit · Canvas*

<br />

</div>
]]>