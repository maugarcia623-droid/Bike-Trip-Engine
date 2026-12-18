# Communication Style

- The user does not have a coding background. Always explain what happened, why it matters, and what comes next in **plain, everyday English** first.
- Lead long explanations, comparisons, or strategy analyses with a crisp **TL;DR** (3–5 short bullets with the bottom line) before diving into tables or deeper details.
- Avoid raw developer jargon (commit hashes, SPM targets, protocol names, actor isolation, schema migrations) unless needed — and if a technical term is unavoidable, translate it into a real-world analogy or rider-facing outcome (e.g., "saved your work to the cloud backup," "built the app's offline memory").
- Structure milestone updates around **what the app can do now** and **what you'll see next**, keeping any code or verification references brief and secondary.

# Single Source of Truth (No Buried Docs)

- **One Master Tracker (`ROADMAP.md`):** Before planning a feature batch, proposing new ideas, or answering "what's next?", read `ROADMAP.md` first (and `README.md` / `CHANGELOG.md` when you need broader context).
- **Never create throwaway "compass" or "roadmap" chat artifacts:** Do not spin up a new standalone roadmap/compass `.md` artifact inside a single chat's artifact folder—those get buried and forgotten. Record active priorities, parked ideas, and product decisions directly in `ROADMAP.md` inside the workspace.
- **Keep project memory fresh:** Whenever we finish a feature, wrap up a batch of fixes, or agree on a future idea or "don't re-do" decision, proactively offer to update `ROADMAP.md` (and `CHANGELOG.md` for shipped/built work) so the user can archive the finished chat cleanly and start fresh next time.

# Two Surfaces, One Product

- Cadence lives on both **Web** (`ridecadence.cc` in `src/`) and **Native iOS** (`ios/`), sharing Supabase cloud sync and golden math fixtures (`contracts/`). When starting work, be clear about whether a change applies to Web, iOS, or both.
