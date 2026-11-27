"""Renders every sound in assets/audio for Burger Bots.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings, no voices), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis. The
four layers, kept soft for young ears: tap (interface, an ingredient picked
up and dropped), success (a right ingredient - its chime rises as the burger
grows - a served burger, a new kitchen), failure (a gentle "boing", never
harsh) and ambience (a bouncy kitchen tune).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 62  # D4
fx = ak.SFX(key=KEY, voice="marimba", scale="major")
hi = ak.SFX(key=KEY + 12, voice="kalimba", scale="major")
low = ak.SFX(key=KEY - 12, voice="pluck", scale="major")
bell = ak.SFX(key=KEY + 12, voice="bell", scale="major")
chip = ak.SFX(key=KEY, voice="chip", scale="major")

SOUNDS = {
    "tap": (low.tap(), dict(loud_db=-22)),
    "back": (low.back(), dict(loud_db=-22)),
    "toggle_on": (low.toggle(True), dict(loud_db=-22, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-22, max_len=0.25)),
    "drop": (low.drop(), dict(loud_db=-20, max_len=0.35)),
    "chime": (hi.pickup(0), dict(loud_db=-21, max_len=0.5, verb=0.15)),
    "boing": (low.boing(), dict(loud_db=-23, max_len=0.45)),
    "zip": (fx.zip(), dict(loud_db=-22, max_len=0.4)),
    "pop": (hi.pop(2), dict(loud_db=-21, max_len=0.3)),
    "win": (bell.win(), dict(loud_db=-18, verb=0.3)),
    "coin": (fx.coin(), dict(loud_db=-20, max_len=0.6, verb=0.15)),
    "unlock": (bell.unlock(), dict(loud_db=-19, max_len=1.2, verb=0.3)),
    "bellring": (bell.bellring(), dict(loud_db=-21, max_len=0.9, verb=0.2)),
    "warning": (chip.warning(), dict(loud_db=-26, max_len=0.6)),
}

THEME = dict(
    bpm=104, root=50, mode="major", bars=16, seed=2020, prog=[0, 4, 5, 3, 0, 4, 3, 4],
    reverb=dict(decay=0.9, bright=0.55, wet_db=-15), peak_db=-7.0,
    tracks=[
        dict(type="pad", gain=-31, send=0.35, kw=dict(cutoff=1300.0)),
        dict(type="bass", pattern="bounce", gain=-18),
        dict(type="arp", inst="xylo", pattern="sparse", gain=-24, oct=1, send=0.2),
        dict(type="melody", inst="kalimba", style="sing", gain=-20, oct=1, send=0.25),
        dict(type="drums", pattern="swing", gain=-28),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    print("theme", ak.stats(song))


if __name__ == "__main__":
    main()
