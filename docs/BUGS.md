# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a child. | The blueprint's top risks are ambiguous toppings, overly strict drop targets, punitive timers and clutter. Each ingredient has its own silhouette. The drop target is everything above the tray. Junior mode has no timer, and the challenge battery never sends a robot away. But only scripted touches have tested this. | Run `docs/MANUAL_TEST.md` with real children (with their grown-ups), on a small phone and a tablet. |
| 2 | On the smallest phones with all 12 ingredients, tray cards are about 49 px wide. | The Toy Factory tray has two rows of six. That's above the 48 dp minimum, and the whole card is the target, but small fingers may find it tight on a 360 px-wide phone. | Watch for mis-grabs in the manual test. If needed, use three rows on narrow screens in `scripts/game/counter_layout.gd`. |
| 3 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.burgerbots`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |
| 6 | Kids-category compliance is not certified. | There are no ads, analytics, network use, links or purchases, and settings are behind a grown-ups gate. Apple's Kids category and Google's Designed for Families each have their own review. | Answer the store questionnaires from `docs/STORE_LISTING.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | "2.5D" is drawn: layers seen side-on, with a little top light, and a burger that flies to the robot. | There are no 3D assets, which keeps the APK small. |
| 8 | Robots speak in text only; there is no voice. | The picture order card, the ticks beside each right layer, and the robot's faces carry the meaning for pre-readers. The red outline and "?" point at the wrong layer. |
| 9 | Undo can take off as many layers as were added (up to 20 steps), not just one. | The blueprint says "tap Undo once". Unlimited is friendlier: a child can always get back to the right part. |
| 10 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 11 | Food drawings and robot faces are not checked by the text audit. | Only labels and buttons are audited for size and contrast. |
| 12 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 13 | English only. | All text is in `data/kitchen.json` or the screen scripts. |
| 14 | The grown-ups gate is a times-table question. | It's a common pattern, but not proof of age. It guards only the settings. |
