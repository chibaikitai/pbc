# Disaster Game: GitHub Issue Drafts and `CLAUDE.md` Guidance

This document turns the requirements in `防災ゲーム仕様書.rtf` into draft GitHub issues and proposed development guidance. All player-facing game text must be in English.

## A. GitHub Issue Drafts

Each issue below is scoped to one specified screen. Shared systems are referenced where needed; implementation should preserve the existing phase flow and project rules.

### Issue 01 — Screen 01: Title Screen

- **Assignee:** AIDAN
- **Category:** UI / Entry flow
- **Specification:** Create the title screen with the game title `Disaster in Japan`, subtitle, `Game Start`, and `How to Play Guide` actions. Connect the actions to Screen 03 and Screen 02 respectively.
- **Acceptance Criteria:**
  - Title, subtitle, and both actions are visible and readable at supported viewport sizes.
  - `Game Start` starts a new run and opens Screen 03.
  - `How to Play Guide` opens Screen 02; returning from the guide restores the title screen.
  - All player-facing text is English.

### Issue 02 — Screen 02: How to Play Guide

- **Assignee:** KONATSU
- **Category:** UI / Help
- **Specification:** Present the WASD, E, P, O, and Space controls and their actions in an English guide. Provide a clear route back to the title screen.
- **Acceptance Criteria:**
  - Every specified key and its function is listed.
  - The guide can be opened from Screen 01 and closed without starting or resetting a run.
  - Layout remains legible at supported viewport sizes.

### Issue 03 — Screen 03: Mission 1 Introduction

- **Assignee:** KONATSU
- **Category:** Gameplay flow / Mission UI
- **Specification:** Show the preparation mission: search the room for disaster supplies and prepare the 5×6 emergency bag. Start the preparation timer and transition into Screen 04.
- **Acceptance Criteria:**
  - Mission objective is shown in English before exploration begins.
  - Timer starts once per new run at the defined mission start point.
  - Continue action enters Screen 04 and sets the game to `PREP`.

### Issue 04 — Screen 04: Preparation Room Exploration

- **Assignee:** KONATSU
- **Category:** Gameplay / Interaction
- **Specification:** Support first-person exploration of the 1K room and inspection of furniture to find the 29 candidate disaster items. Show English interaction prompts and persistent Profile, Bag, and Guide shortcuts.
- **Acceptance Criteria:**
  - WASD movement and E interaction work with the existing raycast interaction contract.
  - Inspectable furniture shows a contextual English prompt.
  - Discovered items are recorded once and are available in Screen 06.
  - P, O, and Space open their intended overlays without breaking the current phase.

### Issue 05 — Screen 05: Profile Overlay

- **Assignee:** KONATSU
- **Category:** UI / Player information
- **Specification:** Show the player profile as an international student living alone in Tokyo, current mission, and evacuation-area information. P or Esc closes the overlay.
- **Acceptance Criteria:**
  - Profile, current mission, and area information are displayed in English.
  - P and Esc open/close the overlay without advancing time or changing mission state unexpectedly.
  - Overlay follows HUD layer and input-capture rules.

### Issue 06 — Screen 06: 5×6 Bag Packing

- **Assignee:** HARU
- **Category:** Inventory / Puzzle UI
- **Specification:** Show discovered items with their footprint sizes and a 5-column × 6-row packing grid. Allow placement, removal, and rotation where supported by the item rules. Do not reveal item priority in this UI. Include used-cell count and `Finish Preparation`.
- **Acceptance Criteria:**
  - Only discovered items can be packed; item placement is in bounds and non-overlapping.
  - Used cells never exceed 30 and the displayed count matches placements.
  - Packed item IDs are saved to `GameState.packed_items`.
  - `Finish Preparation` confirms the selection and proceeds to Screen 07.
  - O or Esc closes the UI without discarding the current arrangement.

### Issue 07 — Screen 07: Preparation Score Result

- **Assignee:** HARU
- **Category:** Scoring / Learning feedback
- **Specification:** Calculate and show the Preparation Score from the packed items, give feedback on selected items, and provide a `Next` action to Screen 08.
- **Acceptance Criteria:**
  - Score is computed from item data and documented scoring values, not UI labels.
  - Feedback explains useful omissions or choices in concise English without exposing hidden priority labels in Screen 06.
  - `Next` records the result and opens Screen 08.

### Issue 08 — Screen 08: Bed Cutscene

- **Assignee:** SANAKO
- **Category:** Cutscene / Transition
- **Specification:** Present the player going to bed, then fade to black to transition into the earthquake event.
- **Acceptance Criteria:**
  - Cutscene plays once after Screen 07 and has a clear end state.
  - Fade completes before Screen 09 begins.
  - Cutscene does not leave player movement or input enabled during the transition.

### Issue 09 — Screen 09: Earthquake Event and Initial Response

- **Assignee:** KONATSU
- **Category:** Gameplay / Hazard
- **Specification:** Trigger the earthquake alert, camera/scene shake, and falling shelf hazard. Allow the player to respond and avoid the falling furniture; a hit causes Game Over.
- **Acceptance Criteria:**
  - Event begins after Screen 08 and enters the `QUAKE` phase.
  - Hazard timing and collision provide a fair opportunity to react.
  - Collision with the defined hazard triggers the Game Over outcome exactly once.
  - Surviving the event advances to Screen 10.

### Issue 10 — Screen 10: Safety Check

- **Assignee:** KONATSU
- **Category:** Narrative / Safety guidance
- **Specification:** After shaking stops, show a confirmation that the earthquake has subsided and the player appears uninjured. Provide a continue action.
- **Acceptance Criteria:**
  - Screen appears only after surviving Screen 09.
  - Confirmation is concise English and does not imply certainty beyond the scenario.
  - Continue opens Screen 11 without resetting the run.

### Issue 11 — Screen 11: Smartphone Alert

- **Assignee:** KONATSU
- **Category:** UI / Scenario information
- **Specification:** Show the smartphone alert with the specified scenario facts: seismic intensity 5-upper, no evacuation-area designation, and no tsunami information. Include the phone/arm presentation described in the specification.
- **Acceptance Criteria:**
  - All three scenario facts are visible in English.
  - Information is presented consistently and can be dismissed to continue.
  - Continue opens Screen 12.

### Issue 12 — Screen 12: Nearby Fire Alarm Event

- **Assignee:** KONATSU
- **Category:** Audio / Narrative event
- **Specification:** Present the apartment building's nearby-fire announcement with subtitle text. Audio playback must be initiated or resumed in a WebGL-compatible way.
- **Acceptance Criteria:**
  - Fire announcement and subtitle communicate the nearby fire in English.
  - Subtitle remains readable and synchronized with the event.
  - Event concludes by opening Screen 13 and does not skip the mission briefing.

### Issue 13 — Screen 13: Mission 2 Introduction

- **Assignee:** KONATSU
- **Category:** Gameplay flow / Mission UI
- **Specification:** Display Mission 2, “Prepare to Evacuate,” and transition to evacuation exploration.
- **Acceptance Criteria:**
  - Mission objective is displayed in English.
  - Game enters the appropriate mitigation/evacuation progression without changing the established phase contract.
  - Continue opens Screen 14.

### Issue 14 — Screen 14: Evacuation Room Exploration

- **Assignee:** KONATSU
- **Category:** Gameplay / Interaction
- **Specification:** Let the player prepare to leave the room and interact with the gas valve, breaker, and entrance door. Keep exploration HUD available and record response actions for scoring.
- **Acceptance Criteria:**
  - Relevant interactables show contextual English prompts and work through the existing interaction system.
  - Gas valve interaction opens Screen 15; breaker interaction opens Screen 16; door interaction opens Screen 17 according to scenario rules.
  - Completed actions update `GameState` and response-action data exactly once.

### Issue 15 — Screen 15: Close Gas Valve Mini-Game

- **Assignee:** AIDAN
- **Category:** 2D Mini-game / Safety action
- **Specification:** Open a dedicated 2D dial/number puzzle when the player uses E on the gas valve. On success, close the gas valve and return to evacuation flow.
- **Acceptance Criteria:**
  - Puzzle logic and presentation are isolated from the 3D room scene.
  - Puzzle has clear English instructions, success feedback, and a cancel/retry path.
  - Success sets `GameState.gas_shut_off` and records the response action once.
  - Returning to the room restores the expected player and phase state.

### Issue 16 — Screen 16: Turn Off Breaker Mini-Game

- **Assignee:** AIDAN
- **Category:** 2D Mini-game / Safety action
- **Specification:** Open a dedicated 2D switch/voltage puzzle when the player uses E on the breaker. On success, turn off the breaker and return to evacuation flow.
- **Acceptance Criteria:**
  - Puzzle logic and presentation are isolated from the 3D room scene.
  - Puzzle has clear English instructions, success feedback, and a cancel/retry path.
  - Success sets `GameState.breaker_shut_off` and records the response action once.
  - Returning to the room restores the expected player and phase state.

### Issue 17 — Screen 17: Open Entrance Door

- **Assignee:** SANAKO
- **Category:** Gameplay / Transition
- **Specification:** Show `[E] Open the Door` at the entrance. E opens the door and transitions the player to the shared corridor, where the elevator and stairs routes are available.
- **Acceptance Criteria:**
  - Door prompt is shown only when the player can interact with the door.
  - E opens the door once and moves the flow to the corridor without a scene/state duplication.
  - Both elevator and staircase routes can be selected from the corridor.

### Issue 18 — Screen 18: Elevator Trap / Game Over

- **Assignee:** SANAKO
- **Category:** Branch / Game Over
- **Specification:** If the player chooses the elevator, show the elevator interface and first-floor button. After the doors close, trigger entrapment and display `TRAPPED IN ELEVATOR! GAME OVER`.
- **Acceptance Criteria:**
  - Elevator choice always reaches the trap outcome under this scenario.
  - Game Over is terminal for the current run and cannot continue evacuation.
  - Outcome and response actions are retained for result/review data.
  - All player-facing text is in English.

### Issue 19 — Screen 19: Staircase Evacuation

- **Assignee:** SANAKO
- **Category:** Gameplay / Game Clear
- **Specification:** Let the player use the emergency stairs, adopt a low posture as directed, and descend to the first-floor exterior to complete evacuation.
- **Acceptance Criteria:**
  - Stair route is available from the corridor and does not use the elevator.
  - Instructions are clear and in English; the player reaches the ground-level exit through the staircase route.
  - Successful exit triggers Game Clear once and records the evacuation response.

### Issue 20 — Screen 20: Final Result and Education Review

- **Assignee:** HARU
- **Category:** Scoring / Learning review
- **Specification:** Show `GAME CLEAR!` on successful evacuation, Preparation Score, Response Score, overall evaluation, and explanations of the player's choices, including gas/breaker actions and when urgent evacuation takes priority. Provide `Play Again` and `Return to Title`.
- **Acceptance Criteria:**
  - Scores are computed by shared scoring logic and match recorded run data.
  - Educational feedback reflects the actions taken and explains relevant safety reasoning in English.
  - `Play Again` starts a clean run; `Return to Title` opens Screen 01.
  - A prior run's flags, packed items, and score data do not leak into a new run.

## B. Proposed `CLAUDE.md` Additions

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
