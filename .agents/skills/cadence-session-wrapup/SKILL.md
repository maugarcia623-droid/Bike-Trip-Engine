---
name: cadence-session-wrapup
description: >-
  Wrap up a finished Cadence feature, UI fix batch, or planning session by
  updating ROADMAP.md, CHANGELOG.md, and (when needed) README.md so the user
  can safely archive the conversation without losing any context. Use when a
  piece of work is complete or when the user asks to wrap up, save progress,
  log a decision, or update the tracker.
---

# Cadence Session Wrap-Up

Follow this checklist whenever a feature, fix batch, or planning decision wraps up so every future conversation starts smart and nothing gets trapped inside chat history.

## Steps

1. **Update `ROADMAP.md` (Single Source of Truth)**
   - Move completed items out of **Right Now** or **Up Next**.
   - Add any newly parked ideas or follow-ups (for example, if a feature shipped on Web and still needs wiring on iOS) under **Up Next & Parked Ideas**.
   - Record any settled product choice or rejected approach under **Product Decisions & "Don't Re-Do This" Log** so future chats never reverse it or suggest the same dead end.
   - Keep **Recently Shipped** to a tight 3–5 line index pointing to `CHANGELOG.md`.

2. **Update `CHANGELOG.md` (When Something Built or Shipped)**
   - Add or extend today's dated section with clear, accurate bullets.
   - Always label clearly whether a change is live on `ridecadence.cc` / Supabase or currently `*(in local iOS workspace)*` until saved/shipped.

3. **Refresh `README.md` Only If a Major Area Changed**
   - Do not churn `README.md` for tiny tweaks. Update it only when a major new feature pillar, platform capability, or architecture shift lands.

4. **Check for Any Unsaved Local Work**
   - Glance at `git status -s` so you can remind the user in plain English if changes still need to be saved to their cloud backup (Git) or pushed live.

5. **Deliver a Plain-English Wrap-Up**
   - Summarize in everyday English:
     - **What Cadence can do now**
     - **What was saved to the Master Tracker / Changelog**
     - **What comes next**
   - Explicitly tell the user that everything is safely recorded in the Cadence folder, so they can **archive this chat** and start a fresh one next time.
