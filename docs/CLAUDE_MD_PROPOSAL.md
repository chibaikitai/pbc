# Proposed `CLAUDE.md` Additions

Guidance derived from `防災ゲーム仕様書.rtf` and the issue drafts in `docs/ISSUE_PROPOSAL.md`. The accepted items live in the root `CLAUDE.md`.


### Screen flow and mini-game boundaries

- Keep screen transitions in a gameplay flow controller or clearly defined state transitions. Screens must not directly load unrelated screens or modify unrelated game state.
- Keep each 2D puzzle in its own scene and controller. Give it a small interface for starting, completing, cancelling, and retrying.
- Mini-games report results through named methods or signals. The flow controller updates `GameState` and chooses the next screen.
- Separate puzzle presentation and input handling from puzzle rules.
- Map screens to the existing `PREP`, `QUAKE`, `MITIGATION`, and `EVACUATION` phases; do not create a phase for every screen.

### 5×6 inventory data

- Represent each item as typed data containing a stable ID, English display name, grid width and height, and priority category. Keep item definitions separate from UI and packing logic.
- Represent the bag as a 5-column × 6-row grid with one source of truth for occupied cells and item placements.
- Validate that placements are in bounds and do not overlap. Total occupied area must not exceed 30 cells.
- Keep priority data available to scoring logic, but do not show priority labels in the packing UI unless the specification changes.
- Store selected item IDs in `GameState.packed_items`. Derive usage count and score from placements and item definitions.

### English UI and text management

- All player-facing text, prompts, labels, alerts, and learning explanations must be in English.
- Keep player-facing strings in a central text resource or similarly discoverable location instead of scattering repeated strings across scripts.
- Use stable keys for shared text and keep localization text out of gameplay logic.
- Review text for consistent terminology, concise prompts, and legibility in the game UI.

### Game Over, Clear, and scoring

- Route terminal outcomes through explicit Game Over and Game Clear states or screens so terminal results cannot continue the active mission.
- Define outcome triggers centrally: earthquake hazard impact and elevator entrapment cause Game Over; successful staircase evacuation causes Game Clear.
- Calculate `Preparation Score` from packed items and configured values; calculate `Response Score` from recorded response actions. Document weights and outcome rules alongside the score implementation.
- Keep score calculation separate from result-screen presentation. The result screen displays scores, outcome, and relevant educational feedback.
- Record score-relevant actions in a typed, reviewable data structure. Do not derive results from UI text or node names.
- Explain when optional gas or breaker actions should be skipped in favor of immediate evacuation due to danger or urgency.
