---
name: cadence-ui-polish
description: >-
  Apply Cadence's visual design language, typography, layout discipline, and
  bilingual copy standards whenever making UI tweaks, visual polish, layout
  adjustments, or new screens on either Web (ridecadence.cc) or Native iOS.
  Replaces the need for a long-running "Master UI chat".
---

# Cadence UI & Visual Polish

Use this checklist before editing any screen, card, modal, sheet, or visual detail in Cadence.

## Steps

1. **Ground Yourself in Cadence's Design Rules**
   - Read the relevant section of `DESIGN_SYSTEM.md` for tokens, surfaces, concentric radii, and component anatomy.
   - For motion, sheets, gestures, or iOS native feel, also read `.agents/skills/apple-design/SKILL.md`.
   - Check the **Product Decisions & "Don't Re-Do This" Log** in `ROADMAP.md` so you never re-introduce stripped clutter.

2. **Enforce Cadence Visual Non-Negotiables**
   - **Concentric Corner Geometry:** Keep nested curves parallel ($\text{Outer Radius} = \text{Inner Radius} + \text{Padding}$).
   - **Zero Layout Shift:** Never toggle border width on selection/focus; use inset rings (`ring-inset`) or equivalent non-shifting highlights.
   - **Dual-Voice Typography (`Allo Variable`):** Allo Rounded (`ROND 100`) for numbers, headers, badges, and chips; Allo Sharp (`ROND 0`) for prose and form inputs. Keep tabular figures on live metrics.
   - **Keyline Duotone Icons:** Match Cadence's Keyline Duotone icon set rather than mixing in generic icon styles.
   - **Calm, Understated Companion Voice:** Keep Cadence Insights text-only and quiet—no noisy gradient boxes or loud badges.
   - **Both Themes:** Verify contrast and surface separation in both Light Tarmac and OLED Dark modes.
   - **Bilingual Polish:** Update both English and warm `tu`-form French, avoiding awkward trailing single-word lines.

3. **Respect the Ride Plan Information Diet**
   - Keep Layer 1 (`Hero` + `Ride Brief`) crisp and glanceable, and keep Layer 2 collapsed by default inside its 3 zero-duplication tabs (*Schedule & Checklist*, *Fuel & Resupply*, *Weather & Effort*).
   - Keep Guided View plain-English and story-driven; reserve dense raw telemetry for Pro mode.

4. **Verify Before Wrapping Up**
   - Run `npm run build` for Web UI edits (or verify the affected Swift target/tests for iOS edits).
   - If the polish revealed a reusable visual decision or deferred tweak, log it in `ROADMAP.md` via `cadence-session-wrapup`.
