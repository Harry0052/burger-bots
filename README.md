# Burger Bots

**[Play it in your browser](https://harry0052.github.io/burger-bots/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original cooking game for young children, for phones, built with
**Godot 4.7** and GDScript.

Friendly robots show a picture of the burger they want. Drag ingredients from
the big tray onto the bun, from the bottom up. Each right one makes the
robot's face light up with heart eyes and steam hearts. Then swipe the burger
up to the robot, or tap Serve.

A wrong burger is never a failure. The robot gives a funny reaction and the
exact reason ("Just two Cheeses, please!"), and the burger stays on the plate
to fix. Undo takes the last ingredient off. After two tries, "Fix it" helps.

Five orders make a shift. Stars open three kitchens, with 12 ingredients and 4
robot customers in all. A recipe book keeps every burger served. Junior mode
has no timer. Challenge mode adds a gentle battery that runs down; when it
empties, the robot still waits.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases, links or chat. The settings sit behind a grown-ups gate.

| Burgers for robots | Read the picture | Drag and stack | Steam hearts | Funny mistakes | Recipe book | Three kitchens | Challenge |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_burgers_for_robots.png) | ![](store/screenshots/02_read_the_picture_order.png) | ![](store/screenshots/03_drag_and_stack.png) | ![](store/screenshots/04_happy_steam_hearts.png) | ![](store/screenshots/05_mistakes_are_funny.png) | ![](store/screenshots/06_a_recipe_scrapbook.png) | ![](store/screenshots/07_three_kitchens.png) | ![](store/screenshots/08_rocket_galley_challenge.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - the stack validator checks order and quantity;
    - duplicate ingredients are counted;
    - an accidental drag goes back to the tray;
    - Undo restores the burger exactly;
    - wrong orders always recover;
    - every button and tray card is at least 48 x 48 at six screen sizes and three sets of notch insets;
    - stars and kitchens are given once;
    - the challenge battery;
    - fair shifts, save repair, random stress, no links, mute.
  - A content report covering every recipe, ingredient, kitchen and robot.
  - An automated play-through with real touch input, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - dragging ingredients with a finger;
    - accidental drags;
    - the app sent to the background mid-burger;
    - a wrong burger and its reason, then Undo and the fix;
    - a swipe to serve, and pause;
    - a whole shift, with its new kitchen and results;
    - the recipe book;
    - challenge mode;
    - the grown-ups gate, and "All sound off".

    On every child-facing screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real children on a physical phone or tablet.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **PLAY** starts the first shift straight away. After that it opens the kitchens, where you pick Junior or Challenge. **CONTINUE** returns to a shift in progress, exactly where it was left.
- **Read the order card.** It is a picture of the burger, bottom to top. A green tick appears beside each layer that's already right, and a little arrow points at the next one.
- **Drag** an ingredient from the tray and let go anywhere above the tray: it lands on top of the burger. Let go on the tray, off the screen, or after barely moving, and it goes back.
- **Serve** by swiping the burger up to the robot, or by tapping Serve.
- **Stars.**
  - Right first time earns 2 stars.
  - Fixed after a mistake earns 1.
  - In challenge mode, right first time before the battery runs out earns 2.
  - Each recipe's best counts once in the recipe book.
  - 6 stars open the Rocket Galley, and 14 the Toy Factory. Each brings new food and a new robot.
- **Help.**
  - **Undo** takes the last ingredient off.
  - **Fix it** (after two wrong tries) takes the burger back to the part that's right.
  - In junior mode, the next ingredient's card glows if nothing happens for a while.
- **Settings** (behind a simple grown-ups question):
  - music and sound volumes;
  - "All sound off";
  - vibration;
  - reduce motion;
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/burger-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, kitchens, the counter, the recipe book
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the validator, a shift (orders, undo, serve), progress, the counter layout and drag rules
scripts/ui/             screens, the toy-food layers, the robots
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   kitchen.json (ingredients, kitchens, robots, lines, recipes), tuning.json
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, recipe report, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes:
- `recipe_validator.gd` compares a burger with an order;
- `shift.gd` holds the five orders, the burger, Undo and serving;
- `counter_layout.gd` places every button and decides where a dragged ingredient goes.

The counter screen only draws them and feeds them touches. The tests, the
content report and the bots therefore use exactly the rules a child meets.

## Making recipes

- Recipes are lists of ingredient ids, bottom to top, in `data/kitchen.json`. The buns are added automatically.
- After changing content, check every recipe can still be cooked from its kitchen's tray, that none is a duplicate, and that every kitchen can still be reached:

```bash
godot --headless --path . --script res://tools/recipe_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, recipes, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Nunito and Lilita One fonts under the SIL Open Font
License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
