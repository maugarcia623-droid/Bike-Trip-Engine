---
name: cadence-web-ios-parity
description: >-
  Keep Cadence's Web app (ridecadence.cc), Native iOS app (ios/), shared math
  engines, localization catalog, and Supabase cloud sync aligned whenever a
  feature, calculation, data model, or copy change could affect both platforms.
---

# Cadence Web & iOS Parity Check

Cadence is one rider experience across two platforms: Web (`src/`) and Native iOS (`ios/`). Use this checklist whenever touching core logic, data sync, integrations, or cross-platform features.

## Steps

1. **Clarify Scope Upfront**
   - Confirm in plain English whether the change is for **Web only**, **iOS only**, or **both platforms**.
   - Never assume a Web-only fix magically updates the iPhone app (or vice versa).

2. **Protect Shared Cycling Math & Fixtures**
   - If you change physics, nutrition, weather, timeline, checklist, or route-conditions calculations on Web:
     - Run `npm test` to verify all unit tests pass.
     - Run `npm run export:golden` if shared `contracts/golden-fixtures/` expectations changed, and note or update the matching `CadenceCore` Swift engine and tests.

3. **Protect Multi-Client Cloud Sync**
   - Both platforms share Supabase tables (`rider_profiles`, `rider_bikes`, `user_trips`) and Edge Functions (`supabase/functions/`).
   - Keep field names, optional defaults, and tombstone deletion handling backward-compatible so older iOS or Web sessions never break sync.

4. **Protect Bilingual Localization**
   - Update both English (`en`) and informal French (`tu` / `fr`).
   - Run `npm run export:i18n` when syncing Web localization keys toward iOS, or update `Localizable.xcstrings` directly for iOS-specific screens.

5. **Log Intentional Gaps in `ROADMAP.md`**
   - If a feature ships on one surface first (for example, Web first, iOS later), immediately add the companion platform follow-up to **Up Next & Parked Ideas** in `ROADMAP.md` so it never gets forgotten.
