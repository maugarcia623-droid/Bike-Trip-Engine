# Cadence Master Tracker (Roadmap & Decisions)

> **Single Source of Truth for Cadence (`ridecadence.cc` + Native iOS)**
> Last updated: 2026-12-12
>
> **How this file works:** This is the **one and only** place for active work, parked ideas, and past product decisions. Do **not** create separate throwaway "compass" or "roadmap" chat artifacts for feature batches—update this file directly so every new chat starts with the full picture. Finished milestones move to `CHANGELOG.md`.

---

## 1. Right Now (Active Work)

- [ ] **Clear remaining Xcode alerts & warnings (device run)** — Simulator build is verified clean (0 errors, 0 warnings); check for any remaining device-signing or runtime alerts when running on your physical iPhone.
- [ ] **Verify cross-device sync reliability** — Look deeper into Web ↔ iPhone cloud sync behavior (now that iPhone has the latest checklist/sync updates) to confirm trips never disappear when switching between browser and iPhone.
- [ ] **Review old ideas in `Cadence Artifacts Project Ideas`** — Pull any still-relevant parked ideas into this tracker, then archive that older brainstorming chat.

---

## 2. Up Next & Parked Ideas

### Integrations & Connectivity
- [ ] **Hammerhead wireless route push** — Backend and UI are structured to keep Hammerhead cleanly hidden until official Hammerhead API approval arrives.
- [ ] **Garmin & Wahoo wireless route push on Native iOS** — Already live on Web (`ridecadence.cc`), and the Supabase server already supports the `.FIT` fallback for iOS. Wire the Connect/Disconnect controls in iOS Settings and the wireless push action in the iOS Export sheet when ready.

### Product & UI Polish Queue
- *(Add upcoming feature batches, small UI fixes, or rider-experience ideas here in plain English—any new chat can pick one up cleanly without needing a long "Master chat.")*

---

## 3. Product Decisions & "Don't Re-Do This" Log

*Keep decisions and rejected ideas here so future chats never undo settled choices or re-suggest dead ends.*

- **Two-Layer Ride Plan Cockpit (Information Diet — 2026-11-25):**
  - Layer 1 (`Hero` + `Ride Brief`) is the calm, glanceable decision summary with 1-to-1 jump pills (`Checklist`, `Weather`, `Fuel`).
  - Layer 2 stays **collapsed by default** inside **3 zero-duplication tabs** (*Schedule & Checklist*, *Fuel & Resupply*, *Weather & Effort*).
  - **Don't re-add:** a 4th tab, a `"Show all cards"` toggle, duplicate weather cards, or long physics tooltip essays inside Guided View (full raw telemetry belongs in **Pro mode**).
- **Understated Cadence Intelligence (2026-11-25):**
  - Companion insights stay quiet, plain-text, and calm—no loud boxes, gradients, extra icons, or shouty badges.
- **Zero-Guilt Personalized Checklist (2026-12-12):**
  - *"Skip for this ride"* and *"I don't own this"* never penalize the readiness score.
  - Missing safety essentials (lights, flat kit, rain shell) surface as quiet, non-blocking notes rather than hard blockers.
- **Unified Visual Language Across Web & iOS (2026-12-03):**
  - Typography uses self-hosted **Allo Variable** (Allo Rounded for numbers, headers, badges, and chips; Allo Sharp for prose and inputs) paired with **Keyline Duotone** icons and strict concentric corner geometry (`DESIGN_SYSTEM.md`). Do not drift back to generic system/Nunito/Lucide defaults.
- **Hammerhead Hidden Until Approved (2026-12-12):**
  - Do not expose Hammerhead connect or route-push buttons in the UI until Hammerhead grants API access.
- **Bilingual Companion Voice:**
  - Always maintain both natural English and warm, informal French (`tu`) across user-facing copy, avoiding awkward trailing single-word lines.

---

## 4. Recently Shipped (Quick Index)

*Full technical and feature details live in [CHANGELOG.md](./CHANGELOG.md)—keep this section to 3–5 one-line highlights.*

- **2026-12-12:** Wireless Garmin & Wahoo route push (live on Web), Route Wind Ribbon (Web + iOS), Personalized Pre-Flight Checklist & Readiness Action Cards (Web + iOS), multi-client Cloud Sync upgrade, Native iOS Live Ride Mode, Dynamic Island, Tactile Ride Passport & "Start from Point A" loop builder (verified 0-warning build & backed up), plus single-source-of-truth workspace docs (`ROADMAP.md`, refreshed `README.md`, `GEMINI.md`, and 3 Cadence checklists).
- **2026-12-05:** Native iOS Phase 4 parity (4-section Configurator, Multi-Day GPX Slicer, Print/Stem Sticker PDFs, 9:16 Share Studio, 7-tool Multi-Tool, 1-tap Resupply Splicing, App Icon, foreground Cloud Sync) + self-hosted Allo Variable font on Web + public Privacy Policy.
- **2026-12-02:** Native iOS foundation (Phases 0–4B: frozen math fixtures, Swift core engines, offline persistence, MapLibre cycling maps, Design System, initial app screens).
- **2026-11-25:** Ride Plan information diet, Understated Cadence Intelligence, Guided View "How this ride will feel" story cards, and real-world climbing scale.
- **2026-11-24:** Custom domain (`ridecadence.cc`) launch and 7-Tool Cycling Multi-Tool.
