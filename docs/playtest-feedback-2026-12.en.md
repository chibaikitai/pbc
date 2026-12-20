# Playtest Feedback (2026-12)

Feedback and impressions from SANAKO, AIDAN and KONATSU, sorted by category.
`[S]` = SANAKO, `[A]` = AIDAN, `[K]` = KONATSU. The original wording is kept as closely as possible; notes whose meaning is unclear are listed under "Needs clarification".
Japanese version: [playtest-feedback-2026-12.md](playtest-feedback-2026-12.md)

## Legend

### Categories

| Category | Meaning |
|---|---|
| 🐞 Bug | Something behaves wrongly or is broken |
| ⚠️ Problem (confusing / balance) | Works, but players get lost or feel uncomfortable |
| 💡 Suggestion | A concrete improvement that can be implemented as is |
| ✨ New idea | A larger addition such as a new feature or stage |
| 🗣 Needs discussion | The team should decide the direction before work starts |
| ❓ Needs clarification | We want to ask the author what they meant |
| 😊 Impression | What people liked, overall feeling |

### Status (at the start of each item)

| Status | Meaning |
|---|---|
| `Not started` | No issue yet and nobody is working on it |
| `Needs discussion` | Decide the direction as a team first |
| `Issue created` | There is an issue but no assignee |
| `Assigned` | There is an issue and an assignee |
| `PR open` | A PR is open (not merged) |
| `Resolved` | Merged, or confirmed as not needed |
| `On hold` | Paused for now, e.g. hard to reproduce |

> Statuses are inferred from the GitHub issues / PRs and the code as of 2026-12-20. Edit them directly if they are off.
> Related issues / PRs are written as `#number`.

---

## 🐞 Bugs

- [ ] `Issue created` [K] Mission 2 appears too early (#241)
- [ ] `On hold` [K] Pedestrians walk into cars
- [ ] `Not started` [K] The bag's "Back" action does not show [B] (the bag screen will be reworked in #215)
- [ ] `Issue created` [K] Duplicate [E] prompts (shelves, objects): several [E] menus show at once (#242)
- [ ] `Issue created` [S] The elevator stays open (#236)
- [ ] `Needs discussion` [S] "People bug" (details unknown; pedestrians or the player? needs clarification)
- [ ] `Needs clarification` [A] The Gas / Breaker guide seems to have disappeared?

## ⚠️ Problems (confusing / balance)

### Controls and display
- [ ] `Issue created` [K] Switching the language is hard to understand (the switch button itself was added in #226) (#239)
- [ ] `Issue created` [K] It is unclear that finishing the backpack moves the game to the next stage (#216: replace "READY TO SLEEP" with a popup)
- [ ] `Assigned` [S] The display shown while putting items in the bag is in the middle of the screen (#215 bag packing rework, assignee ai-davinci)
- [ ] `Assigned` [K] Plastic bottles are hard to put back (will change with the #215 rework; also consider allowing only one bottle)

### Mini-games
- [ ] `Issue created` [K] The breaker game is hard to understand (#219)
- [ ] `Issue created` [S] The breaker is hard to understand when it ends after one try (#219)

### Balance and presentation
- [ ] `Needs discussion` [S] It is still bright after the lights are turned off, but too dark is hard to play (find the right darkness)
- [ ] `Issue created` [K] The GAME CLEAR screen appears too late (#238)
- [ ] `Needs discussion` [A] Items are scattered too widely?

## 💡 Suggestions

### Controls
- [ ] `Resolved` [S] Make crouching a toggle (crouching itself was replaced with [E]: #210, #225)
- [ ] `Needs discussion` [K] Let players drag items out of the bag to put them back (the bag screen changes in #215, so decide after that)
- [ ] `Issue created` [K] Let Backspace also go back to the previous screen / close overlays (#237)
- [ ] `Needs discussion` [K] The "Ready" button is not needed (the preparation score screen was removed in #211; decide the button together with #215)
- [ ] `Needs clarification` [S] After putting items in the bag, press something to finish preparing (may be the opposite of the item above)

### Display and UI
- [ ] `Needs discussion` [K][A][Impression] Make the crosshair a "+" instead of a "." (three people said the same)
- [ ] `Issue created` [K] "^" is clearer than the word "Up" (#240)
- [ ] `Not started` [K] Let players look at the floor plan of the flat
- [ ] `Not started` [A] Give hints on unessential items
- [ ] `Not started` [S] Introduce what the bag is (the emergency go-bag)

### Stage and flow
- [ ] `Assigned` [K] Put the backpack right in front of the player when they enter the flat (same direction as the open bag in the room in #215)
- [ ] `Needs discussion` [K] An automatic door feels more natural than an auto-lock when leaving the building
- [ ] `Needs discussion` [S] Make the door automatic when leaving the home (same as above)
- [ ] `Resolved` [A] Build the outside map (the outside start and the town are already in; ask what else is wanted)

## ✨ New ideas

- [ ] `Needs discussion` [K] Keep a disaster-prevention map in the flat so that carrying it shows where the shelter is
- [ ] `Needs discussion` [K][S] After the quake the entrance auto door does not open, so the player leaves the building through the emergency exit
- [ ] `Needs discussion` [K] Always play BGM (for now there are only sound effects such as the city and the heartbeat)
- [ ] `Needs discussion` [A][Impression] Add a time limit, or a stressful time-pressure event
- [ ] `Needs discussion` [Impression] Make more stages (related: #122 #123 #124 ending collection)

## 🗣 Needs discussion

Discussion items also appear in the categories above. These are the **policy questions** themselves.

- [ ] `Needs discussion` [K] How many minutes should a play-through take (target play time)
- [ ] `Needs discussion` [K] Should items be in the inventory from the start (decide together with #215)
- [ ] `Needs discussion` [K] Open the bag by pointing at it and pressing [E] "Open bag" instead of [B] (#215)
- [ ] `Needs discussion` [A] If a time limit is added, how strong it should be (stress versus ease of play)

## ❓ Needs clarification (ask the author)

- `Needs clarification` [S] "Put the bag in, and press when preparation is done": is this about the Ready button? (may contradict K's "the Ready button is not needed")
- `Needs clarification` [S] "Pick up the bag": do they want an action to pick up the bag?
- `Needs clarification` [S] "Put shoes in the bag": put shoes into the bag?
- `Needs clarification` [S] "Emergency go-bag": about the name, or about an item?
- `Needs clarification` [S] "Start Screen": what about the title screen?
- `Needs clarification` [S] "People bug": what kind of bug?
- `Needs clarification` [A] "Build the outside": the game already starts outside; is there something more to add?

---

## 😊 Impressions

- "more interesting than GTA 6. After playing this It reminds me to check where's my gas."
- [S] The gas valve is really good
- "So, immersible! Love it. Need some stressful event with time."
- You can feel the care put into the small props, and it was fun
- A "+" may be easier to aim with than a "."
- It would be nice to have many different stages

---

## Items raised by several people (rough priority)

| Item | Raised by | Status |
|---|---|---|
| Crosshair as "+" | K, A, impression | `Needs discussion` |
| Leave through the emergency exit / automatic door | K, S | `Needs discussion` |
| Time limit / time stress | A, impression | `Needs discussion` |
| Breaker is hard to understand | K, S | `Issue created` (#219) |
| Confusion around the bag / Ready step | K, S | `Assigned` (#215) |

## Status totals

| Status | Count |
|---|---|
| `Not started` | 4 |
| `Needs discussion` | 17 |
| `Issue created` | 10 |
| `Assigned` | 3 |
| `PR open` | 0 |
| `Resolved` | 2 |
| `On hold` | 1 |
| `Needs clarification` | 9 |
