class_name Pal
extends RefCounted
## Burger Bots palette: toy food on a clean counter. The four blueprint tokens
## are BUN, TOMATO, LETTUCE and NAVY (robot navy); everything else is derived.
## Text is dark ink on light, or white on a deep colour - checked for contrast.

const BUN := Color("F3C267")
const TOMATO := Color("DB7150")
const LETTUCE := Color("71B477")
const NAVY := Color("4E617B")

const CREAM := Color("FFF4E2")
const COUNTER := Color("FBE9CB")
const BUN_DEEP := Color("C98B2B")
const TOMATO_DEEP := Color("A8432A")
const LETTUCE_DEEP := Color("3F7D47")
const NAVY_DEEP := Color("33435A")
const INK := Color("2B3445")
const INK_SOFT := Color("4F5B6E")
const HEART := Color("F2668B")
const WHITE := Color("FFFFFF")
const PLATE := Color("F4F6F8")


static func ui() -> Dictionary:
	return {
		"bg": CREAM,
		"surface": WHITE,
		"surface_alt": COUNTER,
		"primary": BUN,
		"on_primary": INK,
		"accent": NAVY,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": TOMATO_DEEP,
		"success": LETTUCE_DEEP,
		"outline": Color(0, 0, 0, 0.14),
	}
