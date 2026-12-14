# Cadence Master Tracker (Roadmap & Decisions)

> **Single Source of Truth for Cadence (`ridecadence.cc` + Native iOS)**
> Last updated: 2026-12-14
>
> **How this file works:** This is the **one and only** place for active work, parked ideas, and past product decisions. Do **not** create separate throwaway "compass" or "roadmap" chat artifacts for feature batches—update this file directly so every new chat starts with the full picture. Finished milestones move to `CHANGELOG.md`.

---

## 1. Right Now (Active Work)

- [ ] **Clear remaining Xcode alerts & warnings (device run)** — Simulator build is verified clean (0 errors, 0 warnings); check for any remaining device-signing or runtime alerts when running on your physical iPhone.
- [ ] **Review old ideas in `Cadence Artifacts Project Ideas`** — Pull any still-relevant parked ideas into this tracker, then archive that older brainstorming chat.
- [x] **Sprint 1 — Growth Telemetry, Viral Marks, iOS Waitlist & 50-Creator Pipeline** — Wired unified Web + iOS analytics (`app_events`), `?ref=` attribution, Web-to-iOS waitlist (`launch_waitlist`), subtle `ridecadence.cc` export marks, and `Weekly_Actuals` + `Creator_CRM` (52 verified EN/FR creators) in the Financial Plan workbook.

---

## 2. Up Next & Parked Ideas

### Integrations & Connectivity
- [ ] **Hammerhead wireless route push** — Backend and UI are structured to keep Hammerhead cleanly hidden until official Hammerhead API approval arrives.
- [ ] **Wahoo Production app promotion** — Once early riders confirm Wahoo Sandbox sync works smoothly, submit a separate Wahoo Production app in Wahoo's developer portal and swap the two Wahoo secrets in Supabase.

### Product & UI Polish Queue
- *(Add upcoming feature batches, small UI fixes, or rider-experience ideas here in plain English—any new chat can pick one up cleanly without needing a long "Master chat.")*

### Growth, Analytics & March 2027 Launch Sprints
- [ ] **Sprint 2 (Jan 2027) — Founding Riders Outreach, Bilingual `/tools` SEO & ASO Kit:**
  - Connect the official Gmail plugin and generate Wave 1 personalized EN/FR Founding Rider drafts (20–30 micro-creators + early Wahoo/Garmin testers to unlock Wahoo Production).
  - Expand `/tools` SEO & AI-search to bilingual EN + FR (`hreflang`, add missing `wind-cost` to `sitemap.xml`, calm below-fold how-to FAQs).
  - Build EN + FR App Store Optimization (ASO) kit and screenshot layouts.
  - Activate the Monday 09:00 AM Paris automated Weekly Growth Pulse (`/automation`).
- [ ] **Sprint 3 (Feb–Mar 2027) — Commercial Launch & Peak Sponsorships:**
  - Execute Financial Plan commercial blockers: wire StoreKit (iOS) + Stripe (Web) paywall for Tier B (€2.99/mo · €24.99/yr · €59.99 Lifetime), upgrade Open-Meteo to Standard and Vercel to Pro, swap Web ArcGIS tiles to OpenFreeMap, remove the `"100% Free — No Pro paywall"` badge in `RideBriefCard.tsx`, and promote the Wahoo Production app.
  - Once March conversion (~3.6–3.9%) is proven in `Weekly_Actuals`, shortlist €150–€250 EN/FR cycling newsletter/creator sponsorships for the April–June peak.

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
- **Cadence Autonomous Growth System (2026-12-14):**
  - **North Star:** Target Sweet Spot growth (~14,000 Year-1 downloads at Tier B €2.99/mo · €24.99/yr · €59.99 Lifetime, launching March 2027) while protecting founder time at ~1.5–2 hrs/week via autonomous back-office agents.
  - **Autonomy Rule (Autopilot Back-Office, Human Front-Door):** Agents handle analytics pulls, Google Sheet updates, parallel creator research, SEO/code builds, and pitch drafts; Mau approves every external send, public community post, and cash spend.
  - **Wave 1 Niche:** Gravel, bikepacking, and long-day road riders in both English and French (`tu`) from day one, in a warm solo-founder voice.
  - **€0-Extra Analytics & Single Workbook:** Unified Web + iOS scoreboard in Supabase (`app_events` + `launch_waitlist`) paired with Vercel Analytics, synced weekly into `Weekly_Actuals` and `Creator_CRM` inside the Financial Plan workbook (leaving all 4 financial model tabs untouched).
  - **Organic Flywheel & Budget Guardrail:** Build durable zero-maintenance loops (viral `ridecadence.cc` export marks, Web-to-iOS waitlist, bilingual `/tools` SEO, ASO). Keep €0 cash spend until March conversion (~3.6–3.9%) is proven; **don't run cold paid Meta or broad Apple Search Ads** (break-even CPI is €0.72 vs. €2–€6 ad auctions).

---

## 4. Recently Shipped (Quick Index)

*Full technical and feature details live in [CHANGELOG.md](./CHANGELOG.md)—keep this section to 3–5 one-line highlights.*

- **2026-12-14:** Growth System Sprint 1: unified Web + iOS scoreboard (`app_events`), Web-to-iOS launch waitlist (`launch_waitlist`), `?ref=` attribution, subtle `ridecadence.cc` viral export marks (Web + iOS), and `Weekly_Actuals` + `Creator_CRM` (52 verified EN/FR creators) added to the Financial Plan workbook.
- **2026-12-12:** Wireless Garmin & Wahoo route push (live on Web + Native iOS), Route Wind Ribbon (Web + iOS), Personalized Pre-Flight Checklist & Readiness Action Cards (Web + iOS), multi-client Cloud Sync upgrade, Native iOS Live Ride Mode, Dynamic Island, Tactile Ride Passport & "Start from Point A" loop builder (verified 0-warning build & backed up), plus single-source-of-truth workspace docs (`ROADMAP.md`, refreshed `README.md`, `GEMINI.md`, and 3 Cadence checklists).
- **2026-12-05:** Native iOS Phase 4 parity (4-section Configurator, Multi-Day GPX Slicer, Print/Stem Sticker PDFs, 9:16 Share Studio, 7-tool Multi-Tool, 1-tap Resupply Splicing, App Icon, foreground Cloud Sync) + self-hosted Allo Variable font on Web + public Privacy Policy.
- **2026-12-02:** Native iOS foundation (Phases 0–4B: frozen math fixtures, Swift core engines, offline persistence, MapLibre cycling maps, Design System, initial app screens).
- **2026-11-25:** Ride Plan information diet, Understated Cadence Intelligence, Guided View "How this ride will feel" story cards, and real-world climbing scale.
- **2026-11-24:** Custom domain (`ridecadence.cc`) launch and 7-Tool Cycling Multi-Tool.
