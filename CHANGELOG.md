# Changelog

All notable changes to **Cadence** (`ridecadence.cc`) are documented in this file.

## [2026-12-18] — iOS TestFlight Readiness, Live Ride / Passport Upgrades & Production Release

### Added
- **iOS TestFlight Essentials (`PrivacyInfo.xcprivacy`, `Info.plist`, `project.pbxproj`, `ios/project.yml`):** Added Apple's Privacy Manifest (`PrivacyInfo.xcprivacy` declaring `EmailAddress`, `PreciseLocation`, `ProductInteraction`, and `UserDefaults` API reasons), set `ITSAppUsesNonExemptEncryption = false`, and set `COPY_PHASE_STRIP = NO`, verified with a clean 0-error, 0-warning Release device build (`CadenceApp` + `CadenceLiveActivity`).

### Changed & Verified
- **Dec 13–15 Refresh Shipped & Verified:** Verified and committed the iOS Live Ride timeline & checkpoint engines (`LiveActivityPlanEngine`, `LiveRideCheckpointStore`, `LiveTimelineCoordinator`), Ride Passport vintage stamp artwork refinements (`RidePassportEngine`, `VintageStampArtworkView`), and iOS growth telemetry (`AnalyticsService`), alongside publishing the Dec 15 Precision Hairline visual harmonization live to `ridecadence.cc`.
- **Golden Parity Test Fixes (`GpxSlicerTests`, `StationaryRecoveryTests`, `TimelineTests`, `planShare.golden.json`):** Fixed `ISO8601DateFormatter` fractional-second parsing in 3 Swift tests so `frozenNow` never silently falls back to wall-clock `Date()`, and synced the `bp-power` checklist label in `planShare.golden.json` (`CadenceCore` 75/75 passing, `CadenceServices` 109/109 passing).
- **SEO `/tools` & `/fr/outils` Runtime Fix (`api/tools.ts`):** Added `.js` ESM import extensions for `toolFaqs` and `toolCatalog` so Vercel's Node.js ESM runtime serves `/tools` and `/fr/outils` cleanly with HTTP 200.

## [2026-12-15] — Full-App Visual Harmonization (Web & Native iOS)

### Changed
- **Precision Hairline Surface System (`DESIGN_SYSTEM.md`, `src/index.css`, `tailwind.config.js`, `CadenceColors.swift`, `CadenceGeometry.swift`):** Added semantic Light Tarmac & OLED Dark hairline tokens (`--ds-hairline*` / `CadenceColors.hairline*`) so every card, nested pod, Hero map (`HeroRouteCard.tsx` / `HeroMapCardView.swift`), and segmented pill track carries a crisp `1px`/`1pt` machined rim with zero layout shift while preserving Cadence's signature extra-round outer card corners.
- **Shared Controls & Tinted Squircle Badges (`CadenceMicroInteractions.swift`, `CadenceChip.swift`, `MetricPillView.swift`, `IconBadge.tsx`, `Card.tsx`):** Added `compact` mode and outer/active hairline rims to `CadenceSegmentedControl`, added `CadenceSecondaryButton` and `CadenceDestructiveButton` tactile capsule components, refined `CadenceIconBadge` / `IconBadge` rounded-square proportions with subtle unified-hue resting rims, and added a `CadenceCard` convenience initializer for tinted rounded-square Keyline headers.
- **Secondary iOS Screens Elevated to Live Ride Craft:** Harmonized `SettingsView`, `UnifiedExportSheet`, `PrintPreviewSheet`, `RiderBikeSpecsSheet`, `TripSwitcherSheet`, `CyclingMultiToolView`, `OnboardingFlowView`, `QuickRideBuilderSheet`, `WeatherForecastSheet`, `ConfiguratorView` / `ConfiguratorRouteSection`, `LongRouteChoiceSheet`, `GpxStageSlicerView`, `LiveRideModeView`, `HomeView`, and `RidePlan` views — replacing all remaining raw `.pickerStyle(.segmented)`, `.buttonStyle(.bordered)`, `.textFieldStyle(.roundedBorder)`, and monochrome SF Symbol headers with Allo Variable typography, Keyline Duotone icons, and `CadenceDesignSystem` components.
- **Web Modals, Tools & Switchers Harmonized:** Aligned `ModalPortal`, `AuthModal`, `ResetPasswordModal`, `FeedbackModal`, `ConfirmModal`, `OnboardingModal`, `LongRouteChoiceModal`, `RideModeOverlay`, `FreeWebToolsView`, `CompactTripCard`, `TripCard`, `MobileTripsView`, `ElevationTerrainStrip`, `IosLaunchWaitlistStrip`, `ToolFaqSection`, `BentoDashboard`, `ConfiguratorScreen`, and `RiderBikeSpecsModal` to `ring-1 ring-inset ring-hairline` / `ring-hairline-strong`.

## [2026-12-14] — Growth Telemetry, Viral Export Marks, iOS Waitlist, Bilingual `/tools` SEO & Wave 1 Outreach

### Added
- **Bilingual EN/FR `/tools` & `/fr/outils` SEO Engine (`api/tools.ts`, `src/utils/toolCatalog.ts`, `src/data/toolFaqs.ts`, `ToolFaqSection.tsx`, `public/sitemap.xml`, `vercel.json`):** Added full French `/fr/outils/...` routes alongside `/tools/...` with reciprocal `hreflang` tags, `FAQPage` + `WebApplication` JSON-LD, calm below-fold Q&As, and `/tools/wind-cost` in `sitemap.xml`.
- **App Store Optimization (ASO) & TestFlight Kit (`ios/AppStore/APP_STORE_METADATA.md`):** Created verified EN + FR App Store metadata, 6-screenshot storyboard, TestFlight beta notes, and App Review privacy checklist.
- **Wave 1 Founding Rider Gmail Drafts & Weekly Growth Pulse:** Created 15 personalized EN/FR outreach drafts in `mau@ridecadence.cc` (3 early tech/GPS testers + 12 Jan 5–12 sends), updated `Creator_CRM`, and configured the Monday 09:00 AM Paris `Cadence Weekly Growth Pulse` automation.
- **Unified Web + iOS Scoreboard & Attribution (`supabase/migrations/20261214120000_create_growth_telemetry_and_waitlist.sql`, `src/utils/attribution.ts`, `src/utils/analytics.ts`, `AnalyticsService.swift`):** Added privacy-friendly `app_events` and `launch_waitlist` tables with write-only `log_app_event` / `join_launch_waitlist` RPCs and admin-only `v_weekly_growth_summary`, 30-day `?ref=` / UTM attribution capture on Web and iOS, and funnel event tracking across trip creation, Garmin/Wahoo pushes, shares, signups, and Live Ride starts.
- **Calm Bilingual Web-to-iOS Waitlist (`IosLaunchWaitlistStrip.tsx`):** Added an inline March 2027 iPhone TestFlight & Founding Rider early-access strip on `/tools` and `HomeScreen` with optional Garmin/Wahoo tester tagging.
- **Subtle `ridecadence.cc` Viral Export Marks (Web & iOS):** Added understated `ridecadence.cc` attribution on 9:16 Share Studio cards (`renderTelemetryCard.ts`, `ShareTelemetryCardRenderer.swift`), 1:1 Stem Stickers (`TopTubeStickerSheet.tsx`, `CadencePDFRenderer.swift`), A4 Ride Sheets (`PrintFlightSheet.tsx`, `CadencePDFRenderer.swift`), and Ride Passport postcards (`StampPostcardRenderer.swift`).
- **Live Financial Workbook Tabs (`Weekly_Actuals` + `Creator_CRM`):** Added live weekly metrics baseline and a 52-creator EN/FR outreach CRM inside `Cadence — Financial Plan & Growth Dashboard`.

## [2026-12-12] — Wireless Garmin & Wahoo Route Push, Route Wind Ribbon, Personalized Checklists & iOS Live Ride / Passport

### Added
- **Wireless Bike-Computer Route Push (Web `ridecadence.cc`, Native iOS & Supabase):**
  - **1-Tap Garmin & Wahoo Connect & Push on Web (`headUnitIntegration.ts`, `RiderBikeSpecsModal`, `RideBriefCard`):** Enabled connecting/disconnecting **Garmin Connect** and **Wahoo** in Settings and pushing planned routes wirelessly directly from each trip's **Export & send route** menu (keeping Hammerhead hidden cleanly until its API approval arrives).
  - **Native iOS Garmin & Wahoo Parity (`HeadUnitSyncService`, `CadenceAppState`, `SettingsView`, `RiderBikeSpecsSheet`, `UnifiedExportSheet`):** Enabled `enabledProviders = [.garmin, .wahoo]` (keeping Hammerhead gated), added **Bike computers** connect/disconnect controls in Settings and Garage → Apps with `cadence://oauth-callback` deep-link handling and cross-device status refresh, upgraded the **Export & Print** sheet with a 1-tap **Send to Bike Computer** card honoring Climb/Fuel Up Ahead cue settings, and matched Web `routeMeta` (road/gravel/MTB activity type, elevation gain/loss, distance, start coordinates) with full `CadenceServices` unit test coverage.
  - **OAuth 2.0 PKCE & Official Course Formatters (`headunit-auth`, `push-course`, `_shared/security.ts`, `_shared/courseFormat.ts`):** Added AES-256-GCM sealed PKCE verifiers inside signed OAuth state, official **Garmin Courses API 2.0** JSON export (mapping Cadence climb categories and food/water stops to Garmin *Up Ahead* points, downsampling within Garmin's 10,000-point limit, and calling mandatory `/registration` cleanup on disconnect), **Wahoo Cloud Routes API** base64 `.FIT` uploads with route start/distance/ascent metadata, and a server-side `.FIT` binary decoder fallback so iOS and web clients both work seamlessly.
- **Route Wind Ribbon & Corridor Weather Intelligence (Web & iOS):**
  - **Route Conditions Engine (`routeConditions.ts` / `RouteConditionsEngine.swift`):** Detects route geometry (loop, out-and-back, point-to-point), pinpoints the toughest stacked climb + headwind stretch, calculates wind/terrain time deltas, and recommends calmer departure windows, backed by unit tests (`routeConditions.test.ts` / `RouteConditionsTests.swift`).
  - **Interactive Route Wind Ribbon (`RouteWindRibbon.tsx` / `RouteWindRibbonView.swift`):** Color-coded sector-by-sector headwind, crosswind, tailwind, and calm strip synchronized with route scrubbing across Web and iOS.
- **Personalized Pre-Flight Checklist & Interactive Readiness Fixes (Web & iOS):**
  - **Effective Checklist Engine (`effectiveChecklist.ts`, `PreFlightChecklistBento`):** Added global custom kit items, per-ride *"Skip for this ride"* and persistent *"I don't own this"* options with zero readiness-score penalty, non-destructive check resets, and quiet non-blocking safety notes for missing lights, flat kit, or rain shell.
  - **Interactive Readiness Action Cards (`ReadinessActionCard.tsx`, `ReadinessActionCardView.swift`):** Inline 1-tap actions to ease effort load (insert a recovery stop or shorten the route), resolve checklist items, and undo applied changes.
- **Native iOS Live Ride Mode, Live Activities, Ride Passport & "Start from Point A" Loop Builder:**
  - **Live Ride Mode & Dynamic Island (`LiveRideModeView`, `LiveRideSessionManager`, `LiveRouteSnapper`, `LiveTimelineCoordinator`, `CadenceLiveActivity`):** Real-time GPS route-snapped riding cockpit with Lock Screen and Dynamic Island Live Activities, interactive Live Activity intents, weather-adaptive hydration reminders in Settings, and iOS system support for opening `.GPX` / `.TCX` / `.FIT` files directly into Cadence.
  - **Tactile Ride Passport (`RidePassportEngine`, `RidePassportView`, `PassportBookletFlipView`, `VintageStampArtworkView`, `StampPressSheet`, `StampInspectOverlay`, `StampPostcardRenderer`):** Collectible vintage rubber-stamp booklet featuring 4 stamp styles (*Brevet Seal*, *Alpine Col*, *Café Ticket*, *Compass Visa*), 6 ink-pad palettes for paper and OLED dark mode, press/inspect animations, and shareable stamp postcards.
  - **"Start from Point A" Round-Trip Loop Builder & Configurator Parity (`ConfiguratorRouteSection`, `ConfiguratorViewModel`, `RoutingService`):** Restored the 3-way route picker (*Point A → B* | *Start from A* | *Import GPX*), added pass-through stop loop generation, repaired reverse-countdown timing, synced `ios/project.yml` with `CadenceLiveActivity` and the custom App Icon, and verified a clean 0-warning simulator build.

### Changed
- **Upgraded Multi-Client Cloud Sync (`cloudSync.ts`, `cloudSync.test.ts`):** Added row-level trip/bike reconciliation, deletion tombstones, per-entity timestamps, and full unit test coverage to keep Web and iOS reliably in sync.
- **Unified Export & Send Menu & Cockpit Refinements (`RideBriefCard`, `HeroRouteCard`, `BentoDashboard`, `TerrainEffortStory`, `AtmosphereCard`):** Consolidated `.FIT` / `.GPX` / `.TCX` downloads, wireless Garmin/Wahoo sends, A4 ride sheet printing, and group sharing into a single **Export & send route** menu with live connection badges and auto-dismissing toast feedback, alongside streamlined Hero Route and Terrain Effort cards.
- **iOS Visual Assets & Map Polish (`CadenceMap`, `CadenceDesignSystem`):** Refined Light Tarmac and OLED Dark map styles and updated custom App Icon vector assets.

## [2026-12-05] — Native iOS Phase 4 Complete, Visual Polish, App Icon & Live Cloud Sync

### Added
- **Full Native iOS App Parity (`CadenceApp` — Phases 4C & 4D):**
  - **4-Section Trip Configurator:** Replaced the slim setup sheet with a full modular Configurator (*Route & Stages* with GPX/TCX/FIT import, *Stops & Rules*, *Fuel & Packing*, and *Advanced Physics*).
  - **Multi-Day GPX Slicer:** Added `LongRouteChoiceSheet` (`Cut it for me` vs. `Fine-tune`), `GpxStageSlicerView` with draggable cut pins and daily ride settings, and a multi-day stage switcher on the Ride Plan.
  - **Print & Real-Scale Stem Sticker PDFs:** Added `CadencePDFRenderer` and `PrintPreviewSheet` with live PDFKit preview, AirPrint, Share PDF, Road 36 mm / Gravel 46 mm presets, 1×/2× copies, 5 cm verification ruler, fuel/climb toggles, and custom km cue notes.
  - **Native 9:16 Share Studio:** Built tactile thermal-paper Flight Receipt and transparent HUD Sticker story card generation for Strava and Instagram Stories.
  - **Unified Export Sheet:** `.FIT` 2.0 Up Ahead binary export, `.GPX` (single stage & full tour), `.TCX`, Partner Live ETA (`/p/<code>`) link, and Print/PDF shortcuts.
  - **1-Tap Resupply Detour Splicing:** Splice or remove pinned water/bakery stops directly into the route GPX and elevation profile.
  - **Standalone 7-Tool Cycling Multi-Tool Parity:** Added GPX/TCX/FIT import inside Flip My Loop (CW vs. CCW wind analysis), standalone Water & Bakery Overpass corridor scanner with water gaps & opening-hour badges, and 1:1 Stem Sticker printing.
  - **Ride Lifecycle & Account Management:** Swipe/context Delete & Duplicate actions across Home, Rides, and Ride Plan; upcoming planned trips separated from past rides; full Supabase account login, Sign in with Apple, Bike Garage, working dietary filters, and Strava Connect.
  - **Native App Icon:** Integrated the custom `Cadence App Icon.icon` bundle into `CadenceApp`.
  - **Public Privacy Policy:** Added public privacy policy page for third-party API integrations (`https://ridecadence.cc/privacy.html`).

### Changed
- **Self-Hosted Allo Variable Typography (`ridecadence.cc`):** Unified the web app onto the self-hosted Allo Variable font family.
- **Shared Cloud Sync Session & Foreground Refresh (`CadenceServices`, `CadenceApp`):** Unified `AuthService` and `CloudSyncCoordinator` on a single `SharedSupabaseClient` session lifecycle and added automatic sync refresh whenever Cadence returns to the foreground.
- **4-Mission Apple HIG Visual & Motion Polish:**
  - Fixed Light & Dark Mode segmented control contrast, button padding/scaling, bottle size pickers, and Cloud Sync status dot.
  - Matched the Hero Route Card 1:1 to the web blueprint with a full-bleed map, 5-stop dissolve gradient, never-truncated Finish pill, and equalized 2×2 KPI tiles.
  - Fixed Resupply Radar `Splice into route` + `Pinned` horizontal alignment, Stage Slicer chart pin headroom, and live Pantry dietary filtering.
  - Removed the ghost `< Back` bar on Ride Plan, smoothed collapsible drawers (`CadenceCollapsible`) and Multi-Tool transitions, and preserved native iOS Liquid Glass on popovers.

## [2026-12-02] — Native iOS Foundation (Phases 0–4B)

### Added
- **Phase 0 (`web-spec-freeze-v4.1`):** Froze the web app specification, exported 17 deterministic golden JSON fixtures, deployed normalized multi-client v2 Supabase sync tables (`rider_profiles`, `rider_bikes`, `user_trips`), and configured Apple Universal Links (`apple-app-site-association`).
- **Phase 1 & 1.5 (`CadenceCore`):** Ported all 23 pure-Swift 6 cycling math, physics, nutrition, hydration, timeline, weather, GPX/TCX/FIT, and resupply engines with 100% golden fixture parity.
- **Phase 2 (`CadenceServices`):** Built SwiftData offline persistence, row-level delta Cloud Sync, Auth, and 12 typed async network actors.
- **Phase 3 (`CadenceMap` & `CadenceDesignSystem`):** Built native MapLibre Light/OLED Dark cycling maps with offline corridor downloads, bundled Allo Variable dual-voice typography, Keyline Duotone icons, pastel chip palettes, and a 1,172-key EN/FR catalog.
- **Phase 4A & 4B (`CadenceApp`):** Built the XcodeGen project, import-first Home screen, 7-step Onboarding, Bike Garage & Settings, 2-Layer Ride Plan Cockpit, and initial 7-Tool Multi-Tool Hub.

## [2026-11-25] — Ride Plan Information Diet & Cockpit UI Polish

### Changed
- **3-Tab Layer 2 Cockpit (`BentoDashboard`):** Consolidated Layer 2 from 4 tabs (with duplicate `AtmosphereCard` mount and `"Show all cards"` toggle) into **3 zero-duplication tabs**: *Schedule & Checklist*, *Fuel & Resupply*, and *Weather & Effort*.
- **Layer 1 Cockpit Split (`HeroRouteCard`, `RideBriefCard`):** Kept the 3 editable Hero popovers (*Time*, *Route*, *Pace*) and replaced read-only Fuel/Surface popovers with direct Layer 2 tab jumps. Streamlined `RideBriefCard` into a decision summary with 1-to-1 tab-jump pills (`Checklist ↗`, `Weather ↗`, `Fuel ↗`), a non-duplicated collapsed readiness pill, and a bottom-anchored **Trip setup** + **Share with partner** bar.
- **Collapsed-by-Default Layer 2 & Physics Diet (`NutritionBento`, `ReverseTimelineBento`, `AtmosphereCard`, `PhysicsEngineCard`, `TerrainEffortStory`):** Defaulted Layer 2 timelines, nutrition phases, weather details, and climb splits to collapsed on initial load; removed ~16 physics tooltip essays, the `"What are Watts?"` drawer, nested `TerrainEffortStory` sub-tabs, and duplicate fuel/croissant blocks.
- **Home, Configurator & Ride Mode Diet (`HomeScreen`, `UpcomingTripCard`, `TripCard`, `ConfiguratorScreen`, `RideModeOverlay`):** Deduplicated the next-ride card from Saved Trips, trimmed `UpcomingTripCard` to a 1-row strip, slimmed `ConfiguratorScreen`'s sticky sidebar from 6 pods to 2, made `RideModeOverlay`'s top strip hazard-driven, and added horizontal scroll fade masks to `ResupplyRadarOverlay` filters.

### Removed
- Deleted unused `RideBriefModal.tsx` (534 lines), zombie `ResupplyRadarOverlay` mount in `HeroRouteCard.tsx`, and 42 orphaned physics tooltip keys across `en.ts` and `fr.ts`.

## [2026-11-25] — Understated Cadence Intelligence, Human Effort Card & UI Polish

### Added
- **Understated Cadence Intelligence (`CadenceInsight`):** Pure, text-only companion insights (zero boxes, gradients, icons, or loud labels) surfaced across the Home weather widget, Ride Brief, Morning Timeline, Resupply Radar, Effort card, and Fuel popover.
- **Interactive Fuel & Energy Popover (`HeroRouteCard`):** Clicking the `Fuel Units` tile now opens a plain-English breakdown with total kcal burn, croissants earned, eating rhythm, and `"1 unit ≈ 20 g easy carbs"` context, plus fixed singular/plural `1 unit` / `1 unité` copy.
- **Real-World Climbing Scale (`formatElevationRealWorldScale`):** Translates every climbing height from `10 m` upward into immediate real-life comparisons (flights of stairs, Arc de Triomphe, Statue of Liberty, Montmartre, Eiffel Tower, Alpe d'Huez, Mont Ventoux) in both English and French (`tu`), with unit test coverage.
- **Navigation & Command Updates:** Added `QuickCommandModal`, `TripSwitcherPanel`, and canonical SPA routing helpers (`appNavigation.ts`) with unit tests.

### Changed
- **"How this ride will feel" Guided View Rework (`PhysicsEngineCard`):** Replaced raw telemetry KPIs, stacked percentage bars, zone badges, and `Show physics math` in Guided View with a plain-English ride verdict and 3 scannable story cards (*In your legs & lungs*, *Hills & road feel*, *What works you most*). Full telemetry remains intact in **Pro mode (Data)**.
- **Weather & Invisible Hill (`AtmosphereCard`):** Left-justified the `Wind & resistance | Light & visibility` tab switcher, paired every wind level with real-life climbing context, and simplified the Invisible Hill pod into calm neutral surfaces and text.
- **Global Typography (`index.css`, `Badge`, locales):** Added `text-wrap: pretty` / `balance` (`no-orphan`) and tightened wind/status copy in EN and FR (`tu`) to prevent single-word trailing orphan lines.

## [2026-11-24] — Custom Domain (`ridecadence.cc`) & Cycling Multi-Tool Launch

- Configured canonical URLs, `robots.txt`, `sitemap.xml`, `WebApplication` JSON-LD, and GPX branding for `https://ridecadence.cc`.
- Launched the 7-tool Cycling Multi-Tool (`/tools`), companion voice (warm EN + `tu` FR), Invisible Hill wind insights, and cold mobile bundle optimization.
