# Cadence Master Tracker (Roadmap & Decisions)

> **Single Source of Truth for Cadence (`ridecadence.cc` + Native iOS)**
> Last updated: 2026-12-18
>
> **How this file works:** This is the **one and only** place for active work, parked ideas, and past product decisions. Do **not** create separate throwaway "compass" or "roadmap" chat artifacts for feature batches—update this file directly so every new chat starts with the full picture. Finished milestones move to `CHANGELOG.md`.

---

## 1. Right Now (Active Work)

- [ ] **Final physical-iPhone device run & Apple capabilities** — Mac-side Release device build (0 errors, 0 warnings), TestFlight Privacy Manifest (`PrivacyInfo.xcprivacy`), and standard-encryption flag are now verified clean. Remaining when you plug in your iPhone: enable Sign in with Apple, shared App Group (`group.cc.ridecadence.app`), and `ridecadence.cc` Universal Links in Xcode Signing & Capabilities and smoke-test live on-device.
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
- [x] **Sprint 2A (Dec 2026) — Bilingual `/tools` SEO, App Store ASO Kit, 15 Wave 1 Gmail Drafts & Weekly Pulse:**
  - Shipped bilingual EN + FR (`/tools/...` & `/fr/outils/...`) SEO pages with reciprocal `hreflang`, `FAQPage` JSON-LD schema, `wind-cost` in `sitemap.xml`, and calm below-fold Q&As.
  - Created EN + FR App Store Optimization (ASO) & TestFlight kit (`ios/AppStore/APP_STORE_METADATA.md`).
  - Created first 15 personalized Wave 1 Founding Rider drafts in `mau@ridecadence.cc` Gmail Drafts (3 early tech/GPS testers + 12 Jan 5–12 sends) and updated `Creator_CRM`.
  - Upgraded `Creator_CRM` with a 9-stage Status dropdown, pastel color-coding, and 3 auto-tracking columns (`Last Touch`, `Next Follow-Up`, `Tracked Visits & Signups`), and created the Friday 09:00 AM Paris `Cadence Weekly CRM & Inbox Sync` automation.
  - Created `Cadence Weekly Growth Pulse` scheduled automation (Monday 09:00 AM Paris).
- [ ] **Sprint 2B (Dec 2026 – Feb 2027) — 3-Phase TestFlight Founding Riders Campaign (Cap: 50–150 Riders):**
  - **Phase A (Late Dec – Mid Jan, 15–30 riders):** Invite inner circle + first Wahoo/Garmin waitlist signups + 3–5 tech/GPS creators (`Benjamin MT`, `Thierry Crouzet`, `Dave Noakes`, `nakan.ch`, `Outdoor Tech Instructor`) -> stabilize physical iPhone build & apply for Wahoo Production.
  - **Phase B (Jan 6 – Feb 15, 25–75 riders):** Send Wave 1 EN/FR Founding Rider pitches (12 queued in Gmail Drafts + remaining Wave 1 creators) -> collect polish feedback & line up March launch coverage.
  - **Phase C (March 1, 2027 — Graduation Day):** Email all TestFlight Founding Riders from `mau@ridecadence.cc` with the live App Store link, personal Lifetime promo code, and a gentle ask for an honest Launch-Day review.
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
- **Precision Hairline Card System & Full-App Visual Harmonization (2026-12-15):**
  - Keep the signature extra-round outer card corners (`32pt` on iOS / `1.5rem` on Web) while framing every card, nested pod, and segmented track with a subtle, zero-layout-shift machined hairline rim (`--ds-hairline*` on Web, `CadenceColors.hairline*` on iOS).
  - All secondary iOS screens (*Settings*, *Export & Print*, *Your Bike & Specs*, *Your Rides*, *Multi-Tool*, *Onboarding*, *Weather*, *Trip Setup*) use `CadenceSegmentedControl`, `CadenceSecondaryButton` / `CadenceDestructiveButton`, Allo Variable typography, and tinted rounded-square Keyline icon badges instead of raw Apple `.segmented` pickers, `.bordered` buttons, or monochrome SF Symbols.
- **Hammerhead Hidden Until Approved (2026-12-12):**
  - Do not expose Hammerhead connect or route-push buttons in the UI until Hammerhead grants API access.
- **Bilingual Companion Voice:**
  - Always maintain both natural English and warm, informal French (`tu`) across user-facing copy, avoiding awkward trailing single-word lines.
- **Cadence Autonomous Growth System (2026-12-14):**
  - **North Star:** Target Sweet Spot growth (~14,000 Year-1 downloads at Tier B €2.99/mo · €24.99/yr · €59.99 Lifetime, launching March 2027) while protecting founder time at ~1.5–2 hrs/week via autonomous back-office agents.
  - **Autonomy Rule (Autopilot Back-Office, Human Front-Door):** Agents handle analytics pulls, Google Sheet updates, parallel creator research, SEO/code builds, and pitch drafts; Mau approves every external send, public community post, and cash spend.
  - **Wave 1 Niche:** Gravel, bikepacking, and long-day road riders in both English and French (`tu`) from day one, in a warm solo-founder voice.
  - **Strictly First-Person Solo-Maker Voice (No Royal "We" — 2026-12-14):** Never use "we", "our", "us", "nous", "notre", "nos", or team-"on" in outreach emails, waitlist copy, or TestFlight notes. Always write honestly as Mau building Cadence solo ("I / my / me" and "je / mon / me") or refer directly to "Cadence".
  - **€0-Extra Analytics & Single Workbook:** Unified Web + iOS scoreboard in Supabase (`app_events` + `launch_waitlist`) paired with Vercel Analytics, synced weekly into `Weekly_Actuals` and `Creator_CRM` inside the Financial Plan workbook (leaving all 4 financial model tabs untouched).
  - **Organic Flywheel & Budget Guardrail:** Build durable zero-maintenance loops (viral `ridecadence.cc` export marks, Web-to-iOS waitlist, bilingual `/tools` SEO, ASO). Keep €0 cash spend until March conversion (~3.6–3.9%) is proven; **don't run cold paid Meta or broad Apple Search Ads** (break-even CPI is €0.72 vs. €2–€6 ad auctions).
  - **TestFlight Cap Guardrail (50–150 Founding Riders):** Never blast public TestFlight links to thousands before the App Store launch (TestFlight installs don't count toward App Store rankings, can't leave App Store reviews, and force free sandbox purchases). Save the broad public push for the live March 2027 App Store link.

---

## 4. Recently Shipped (Quick Index)

*Full technical and feature details live in [CHANGELOG.md](./CHANGELOG.md)—keep this section to 3–5 one-line highlights.*

- **2026-12-18:** Verified, backed up, and shipped the Dec 13–15 Web + iOS refresh (Precision Hairline visual harmonization live on `ridecadence.cc`, iOS Live Ride/Dynamic Island timeline engine, Ride Passport stamp upgrades, and iOS growth telemetry), fixed two frozen-date/golden-fixture test drifts, and added TestFlight Privacy Manifest (`PrivacyInfo.xcprivacy`) + standard-encryption flag with a clean 0-warning Release device build.

- **2026-12-15:** Full-app visual harmonization (Web + Native iOS): added Precision Hairline surface tokens (`--ds-hairline*` / `CadenceColors.hairline*`), kept signature round card corners with machined `1px`/`1pt` rims across all cards, pods, Hero map, and segmented pill tracks, and elevated secondary iOS screens (*Settings*, *Export & Print*, *Your Bike & Specs*, *Your Rides*, *Multi-Tool*, *Onboarding*, *Weather*, *Configurator*) to Allo + Keyline Duotone parity.
- **2026-12-14:** Growth System Sprint 1: unified Web + iOS scoreboard (`app_events`), Web-to-iOS launch waitlist (`launch_waitlist`), `?ref=` attribution, subtle `ridecadence.cc` viral export marks (Web + iOS), and `Weekly_Actuals` + `Creator_CRM` (52 verified EN/FR creators) added to the Financial Plan workbook.
- **2026-12-12:** Wireless Garmin & Wahoo route push (live on Web + Native iOS), Route Wind Ribbon (Web + iOS), Personalized Pre-Flight Checklist & Readiness Action Cards (Web + iOS), multi-client Cloud Sync upgrade, Native iOS Live Ride Mode, Dynamic Island, Tactile Ride Passport & "Start from Point A" loop builder (verified 0-warning build & backed up), plus single-source-of-truth workspace docs (`ROADMAP.md`, refreshed `README.md`, `GEMINI.md`, and 3 Cadence checklists).
- **2026-12-05:** Native iOS Phase 4 parity (4-section Configurator, Multi-Day GPX Slicer, Print/Stem Sticker PDFs, 9:16 Share Studio, 7-tool Multi-Tool, 1-tap Resupply Splicing, App Icon, foreground Cloud Sync) + self-hosted Allo Variable font on Web + public Privacy Policy.
- **2026-12-02:** Native iOS foundation (Phases 0–4B: frozen math fixtures, Swift core engines, offline persistence, MapLibre cycling maps, Design System, initial app screens).
- **2026-11-25:** Ride Plan information diet, Understated Cadence Intelligence, Guided View "How this ride will feel" story cards, and real-world climbing scale.
- **2026-11-24:** Custom domain (`ridecadence.cc`) launch and 7-Tool Cycling Multi-Tool.
