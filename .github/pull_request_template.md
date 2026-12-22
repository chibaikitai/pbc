## Summary
<!-- What changed and why. Link the issue, e.g. "Related to #5". -->

## Screenshots (required)
<!-- Drag at least one Godot screenshot (or a short GIF) here showing the change running.
     UI / visual changes: show before and after.
     No visual change (CI, docs, scripts): a screenshot of the game running or the clean Godot output. -->

## Notes
<!-- Anything reviewers should know: temporary values, open questions, follow-ups. -->

## Test plan
- [ ] Ran the project in Godot (screenshot attached above)
- [ ] No errors in the Godot output (`SCRIPT ERROR`, `Parse Error`, `ERROR:`)
- [ ] `.uid` / `.import` files for new or moved assets are committed
- [ ] New engine classes or file types (Ogg/MP3, RegEx, navigation, GridMap, 2D physics...) are enabled in `tools/web_template/custom.py`, or not used (the template was rebuilt and the zip committed if `custom.py` changed; see "Custom web export template" in AGENTS.md)
