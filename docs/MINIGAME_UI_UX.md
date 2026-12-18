# Minigame UI and UX reference

The gas-valve puzzle is the visual and interaction reference for After The Shake's minigames. Reuse the principles below while adapting the layout and controls to each activity. The current implementation is `scenes/ui/gas_valve_puzzle.tscn` and `scripts/ui/gas_valve_puzzle.gd`; it is a reference, not yet a shared reusable component.

## Player flow

1. The player finds an object in the apartment and presses **E** to interact.
2. A focused full-screen minigame appears over the darkened, blurred apartment. Player movement is disabled while it is open.
3. Show the objective, short control instructions, and the current puzzle state together. Use English throughout.
4. Give immediate, visible feedback for progress. Do not rely on color alone: the gas puzzle also displays `ALIGNED`.
5. Let **Esc** cancel an unfinished activity and return to the apartment without applying success. Restore control on exit.
6. On success, show a large centered **MISSION COMPLETED** message and a short outcome (for example, `Gas valve closed`) for three seconds, then close the overlay, apply the result, and resume gameplay.

## Visual language

- **Backdrop:** Keep the apartment visible as context, but blur and darken it so the activity is the focus. Check performance and readability in the WebGL Compatibility renderer.
- **Composition:** A strong heading and concise instructions, a large central interactive object, and clearly labeled controls/progress nearby. Keep the back action visible.
- **Palette:** Dark charcoal and warm brown foundations; muted steel gray surfaces; brass, amber, and cream highlights; bright blue for player-controlled markers; red for the target and aligned states in the gas puzzle.
- **Mechanical detail:** Layered metal rings, highlights and shadows, bolts, engraved ticks, a mounting plate, and pipework give depth without obscuring the active elements. Adapt the details to the object in each minigame.
- **Text:** High-contrast English labels and plain instructions. Use a large, centered completion message with a dark overlay and warm border. The current reference uses Godot's fallback font.
- **Feedback:** Highlight aligned or completed elements immediately, and pair the color change with a readable state label or another non-color cue.

## Control and integration conventions

- Display the actual controls for the current attempt. If keys are randomized, choose distinct keys and redraw the labels each time.
- In the gas puzzle, hold the assigned key to rotate clockwise and hold **Shift + key** to rotate counterclockwise. This is specific to that puzzle, not a requirement for every minigame.
- Keep modal input separate from the player controller; prevent input from triggering gameplay beneath the overlay. Avoid automatically capturing the mouse when returning unless it follows a direct user gesture for browser pointer-lock compatibility.
- Use the existing `GameState` and named signals to report outcomes; apply the game-state change only after success. Keep cancellation and completion distinct.
- Use a dedicated modal `CanvasLayer` at layer 10, mutually exclusive with the bag UI. Follow `docs/GODOT_RULES.md` for layout, signal, and WebGL rules.

## Before considering a new minigame ready

- Test opening, cancellation, completion, and return to player control, including repeated attempts and randomized controls where applicable.
- Check text, controls, and feedback at different window sizes and in a browser export. The gas puzzle's current custom drawing uses viewport-relative coordinates and should be tested for clipping on smaller screens.
- Verify Godot's import and headless startup output, and playtest the actual rendered UI and input. Record any warnings or limitations.
