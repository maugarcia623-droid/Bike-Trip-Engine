# Cadence (`ridecadence.cc`)

Cycling ride planner, weather & headwind intelligence, real-food nutrition engine, wireless bike-computer sync, tactile share & print studio, and native iOS live riding companion—with seamless multi-device cloud sync across Web and iPhone.

---

## Source-of-Truth Map

Everything you (and any AI session) need to stay oriented lives in four files—no digging through old chats:

| File | Purpose |
| :--- | :--- |
| [ROADMAP.md](./ROADMAP.md) | **Master Tracker** — active work, parked ideas, and product decisions ("don't re-do" log) |
| [CHANGELOG.md](./CHANGELOG.md) | **Release History** — dated record of every milestone shipped on Web and iOS |
| [DESIGN_SYSTEM.md](./DESIGN_SYSTEM.md) | **Visual Blueprint** — geometry, color tokens, Allo Variable typography, and Keyline Duotone icon rules |
| [GEMINI.md](./GEMINI.md) & `.agents/skills/` | **Working Rules & Checklists** — plain-English communication, UI polish, Web/iOS parity, and session wrap-up |

---

## Platforms & Architecture

Cadence runs as **one unified product across two surfaces**, backed by shared math contracts and cloud sync:

1. **Web App (`src/`, live at `https://ridecadence.cc`)**
   - Built with React 18, TypeScript, Vite 6, Tailwind CSS, Leaflet maps, `@keyline-icons/react`, and self-hosted **Allo Variable** typography (`allo-font`).
   - Hosted on Vercel with installable PWA support and a public Privacy Policy (`/privacy.html`).
2. **Native iOS App (`ios/`)**
   - Built in Swift 6 / SwiftUI via XcodeGen (`ios/project.yml`), organized into modular packages (`CadenceCore`, `CadenceServices`, `CadenceDesignSystem`, `CadenceMap`) and app targets (`CadenceApp`, `CadenceLiveActivity`).
   - Uses native MapLibre Light Tarmac & OLED Dark cycling maps with offline corridor downloads, SwiftData offline persistence, and 100% golden-fixture parity (`contracts/golden-fixtures/`) with the web physics & nutrition engines.
3. **Cloud Backend (`supabase/functions/` & Supabase DB)**
   - Multi-client v2 sync tables (`rider_profiles`, `rider_bikes`, `user_trips`) with row-level delta reconciliation and deletion tombstones, plus graceful local-first fallback when offline or unauthenticated.
   - Edge Functions for `headunit-auth` (Garmin & Wahoo OAuth 2.0 PKCE), `push-course` (Garmin Courses API 2.0 + Wahoo Cloud Routes `.FIT` upload), `strava-auth`, and `route-proxy`.

---

## What Cadence Can Do Today

### 1. Two-Layer Ride Plan Cockpit (Web & iOS)
- **Layer 1 — Quick Decision Summary:** Full-bleed **Hero Route Card** (map, editable Time / Route / Pace popovers, Fuel Units breakdown) and **Ride Brief Card** with 1-tap tab jumps (`Checklist`, `Weather`, `Fuel`), readiness status, and interactive **Readiness Action Cards** (1-tap fixes to ease effort load or resolve checklist gaps with undo).
- **Layer 2 — 3 Zero-Duplication Tabs (collapsed by default):**
  - *Schedule & Checklist:* Reverse countdown timeline + personalized Pre-Flight Checklist (global custom kit items, per-ride *"Skip for this ride"*, persistent *"I don't own this"* with zero score penalty, and quiet safety notes).
  - *Fuel & Resupply:* Real-food fueling plan, interactive fuel units, and 1-tap Water & Bakery **Resupply Radar** detour splicing directly into the route GPX and elevation profile.
  - *Weather & Effort:* **Route Wind Ribbon** (sector-by-sector headwind/crosswind/tailwind strip synced with route scrubbing), corridor weather & calmer departure recommendations, solar visibility / lighting guidance, and **Guided View** (*"How this ride will feel"*) alongside **Pro mode** raw telemetry.
- **Understated Cadence Intelligence & Real-World Climbing Scale:** Calm, text-only companion notes and intuitive elevation comparisons (flights of stairs up to Mont Ventoux) in both English and warm `tu` French.

### 2. Trip Configurator, Multi-Day Slicer & Rider Garage (Web & iOS)
- **4-Section Trip Configurator:** *Route & Stages* (GPX/TCX/FIT import or inline OSRM routing), *Stops & Rules* (4 ride archetypes + color-coded preset chips), *Fuel & Packing*, and *Advanced Physics*.
- **Multi-Day GPX Slicer:** Automatic (*Cut it for me*) or draggable cut pins (*Fine-tune*) to split long routes into multi-day stages.
- **Onboarding & Bike Garage:** Multi-bike specs ($M_{\text{bike}}$, $C_dA$, $C_{rr}$, tires), rider physiology, dietary filters, Metric/Imperial toggle, and Strava Connect.

### 3. Wireless Bike-Computer Push, Export, Print & Share Studio
- **Unified Export & Send Menu:**
  - **Wireless Route Push (live on Web):** 1-tap connect and wireless course push to **Garmin Connect** (Courses API 2.0 with *Up Ahead* climb & stop markers) and **Wahoo** (Cloud Routes `.FIT`). *(Hammerhead remains hidden until API approval.)*
  - **File Exports:** `.FIT` 2.0 Up Ahead, `.GPX` (single stage & full tour), `.TCX`, and Partner Live ETA (`/p/<code>`) link.
  - **Print & 1:1 Stem Stickers:** A4 ride cue sheets and real-scale handlebar stem sticker PDFs (Road 36 mm / Gravel 46 mm presets with 5 cm verification ruler).
- **9:16 Share Studio:** Tactile thermal-paper *Flight Receipt* and transparent *HUD Sticker* cards for Strava and Instagram Stories.

### 4. Standalone 7-Tool Cycling Multi-Tool (`/tools` & Native iOS)
- Includes **Flip My Loop** (CW vs. CCW wind comparison), standalone **Water & Bakery Resupply Scanner**, **1:1 Stem Sticker** printer, and quick cycling utilities without needing a full trip plan.

### 5. Native iOS Live Ride Mode & Tactile Ride Passport
- **Live Ride Mode & Dynamic Island:** Real-time GPS route-snapped riding cockpit with Lock Screen and Dynamic Island Live Activities, weather-adaptive hydration reminders, and system-wide `.GPX` / `.TCX` / `.FIT` file opening.
- **Tactile Ride Passport:** Collectible vintage rubber-stamp booklet (4 stamp styles, 6 ink palettes for paper and OLED dark mode, press/inspect animations, and shareable stamp postcards).

---

## Core Physics & Solar Models

### Aerodynamic & Mechanical Power
$$\text{Total System Mass } M = M_{\text{rider}} + M_{\text{bike}} + M_{\text{gear}}$$
$$P_{\text{rolling}} = C_{rr} \cdot M \cdot g \cdot v_{\text{ground}}, \quad P_{\text{aero}} = \frac{1}{2} \rho \cdot C_d A \cdot (v_{\text{ground}} + v_{\text{headwind}})^2 \cdot v_{\text{ground}}, \quad P_{\text{gravity}} = M \cdot g \cdot \sin(\arctan(\text{gradient})) \cdot v_{\text{ground}}$$
$$P_{\text{legs}} = \frac{P_{\text{rolling}} + P_{\text{aero}} + P_{\text{gravity}}}{\eta_{\text{drivetrain}}}, \quad \text{Mechanical Work (kJ)} = \frac{P_{\text{legs}} \cdot t_{\text{moving}}}{1000}, \quad \text{kcal} = \frac{\text{Work (kJ)}}{\text{GME} \cdot 4.184}$$

### Reverse Countdown & Solar Visibility
- **Rollout Time:** $\text{Target Arrival} - (t_{\text{move}} + \text{Urban, Security, Wind \& Chip Buffers} + \text{Pre-Ride Staging})$
- **Solar Altitude ($\alpha$):** $\sin(\alpha) = \sin(\phi)\sin(\delta) + \cos(\phi)\cos(\delta)\cos(\omega)$ — drives daylight, twilight (500–700 lm), and night (800–1,000 lm + 360° reflective + cold-battery margin) recommendations.

---

## Local Commands & Verification

```bash
npm install            # Install web dependencies
npm run dev            # Run local web dev server
npm test               # Run web engine & cloud sync unit tests
npm run build          # Typecheck and build production web bundle
npm run export:golden  # Regenerate shared golden math fixtures for iOS parity
npm run export:i18n    # Export EN/FR localization catalog for iOS parity
```

### Environment Variables (`.env`)
Copy `.env.example` to `.env` and provide `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to enable cloud accounts and multi-device sync. Without them, the web app runs cleanly in local-first mode.
