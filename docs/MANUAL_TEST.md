# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, sound or real (small) fingers. Run this list on real
hardware before publishing. Mark each line PASS / FAIL and note the device.

## First launch

- [ ] A fresh install starts with no network connection and reaches the home screen, in portrait.
- [ ] Nothing important sits under the notch, the camera hole or the rounded corners.
- [ ] Give the phone to three children aged 4 to 7, with a grown-up nearby, and say nothing. Note whether each one drags the patty onto the bun and serves the first burger without help.

## The counter (the blueprint's top risks)

- [ ] Every ingredient on the tray can be told apart at a glance, including tomato, onion, pickles and avocado.
- [ ] Dragging feels easy: the ingredient follows the finger, and its name shows above it.
- [ ] Letting go anywhere over the burger, the robot or the order card adds it. Letting go on the tray puts it back.
- [ ] A wobble on a card adds nothing.
- [ ] A right ingredient gets heart eyes and steam hearts. A wrong one gets a puzzled face straight away.
- [ ] A wrong burger: the reason makes sense to a grown-up reading it aloud, and the red outline points at the right layer.
- [ ] Undo and Fix it are easy to find after a mistake.
- [ ] Swiping the burger up serves it; so does Serve.
- [ ] Two fingers on the tray at once: nothing strange happens.
- [ ] On a 360 px-wide phone in the Toy Factory (12 cards), small fingers grab the card they meant.

## Modes and progress

- [ ] Junior mode: no battery, no hurry.
- [ ] Challenge mode: the battery runs down slowly enough. When it's empty, the robot still waits and the burger earns one star.
- [ ] Six stars open the Rocket Galley, with its announcement, once.
- [ ] The recipe book shows served burgers in colour, the rest in grey, and the right number of stars.

## Interruptions

- [ ] Halfway through a burger, press the home button, then come back: the burger is exactly as it was.
- [ ] Halfway through a shift, swipe the app away and open it again: CONTINUE returns to the same order and burger.
- [ ] Mid-drag, take a phone call (or set an alarm): the ingredient goes back to the tray.
- [ ] Android back button: it pauses the counter, closes dialogs, and leaves from home.
- [ ] The pause menu freezes the challenge battery.

## Grown-ups

- [ ] The settings cog asks a grown-ups question first; a wrong answer goes nowhere.
- [ ] "All sound off" silences everything, music included, even after a restart.
- [ ] Music and sound volumes are separate. Vibration can be switched off.
- [ ] Reset progress asks to confirm, empties the recipe book and keeps the settings.
- [ ] There is no link, store page, share sheet, web view or ad anywhere.

## Sound

- [ ] Listen to every sound on a phone speaker and on headphones: none is harsh or too loud. The wrong-burger "boing" is funny, not scolding.
- [ ] The music loops without a click.

## Performance

- [ ] Smooth on a low-end Android phone (2 GB RAM) while dragging and during the steam hearts.
- [ ] Twenty minutes of play: the phone doesn't get warm, and memory stays flat (Godot profiler, or Android Studio).
