extends RefCounted
## Campaign data. The sling sits at the origin and fires toward -Z.
## Piece format: [template, x, z, options]. See fort_builder.gd for templates and options.

const CHAPTERS := [
	{"id": "hearth", "name": "I · The Hearth", "beacon": "hearth", "env": "village",
	 "blurb": "Where the valley's last candles still burn."},
	{"id": "pines", "name": "II · The Pines", "beacon": "pines", "env": "forest",
	 "blurb": "Ten thousand frozen trees, and something moving between them."},
	{"id": "peak", "name": "III · The Peak", "beacon": "peak", "env": "peak",
	 "blurb": "Perchta's citadel. The Star burns at the top."},
]

const HEROES := {
	"santa": {"name": "Santa", "ability": "Yule Slam", "hint": "Slam straight down with a shockwave", "mass": 4.0, "radius": 0.62, "color": Color(0.85, 0.12, 0.1)},
	"elf": {"name": "Tinker", "ability": "Split", "hint": "Split into three elves", "mass": 1.4, "radius": 0.45, "color": Color(0.2, 0.75, 0.3)},
	"reindeer": {"name": "Blitzen", "ability": "Comet Dash", "hint": "Burst forward at double speed", "mass": 2.4, "radius": 0.55, "color": Color(1.0, 0.25, 0.2)},
	"gingerbread": {"name": "Ginger", "ability": "Spice Burst", "hint": "Explode in a fiery burst", "mass": 1.8, "radius": 0.48, "color": Color(1.0, 0.6, 0.2)},
	"snowman": {"name": "Frostbert", "ability": "Flash Freeze", "hint": "Freeze everything nearby, then shatter it", "mass": 3.0, "radius": 0.58, "color": Color(0.6, 0.85, 1.0)},
}

const LEVELS := [
	# ---------------------------------------------------------------- Chapter I
	{"id": "1-1", "chapter": "hearth", "name": "First Light", "env": "village",
	 "story": "The sun did not rise this morning. Perchta's shades are already at the woodpile.",
	 "tip": "Point at a shade. Press, drag down to pull the sling, and let go.",
	 "heroes": ["santa", "santa", "santa"], "stars": [5000, 8500, 11000],
	 "pieces": [["hut", 0, -40, {"floors": 1, "mat": "wood", "inner": "shade"}],
				["crate_stack", -5, -42, {"top": "shade"}]]},
	{"id": "1-2", "chapter": "hearth", "name": "Woodpile Watch", "env": "village",
	 "story": "Tinker the elf joins you. Mid-flight, click again to split.",
	 "tip": "Click while an elf is flying to split it into three.",
	 "heroes": ["elf", "santa", "elf", "santa"], "stars": [10500, 19000, 26000],
	 "pieces": [["hut", -4, -42, {"floors": 2, "mat": "wood", "inner": "shade", "top": "shade"}],
				["hut", 4, -44, {"floors": 1, "mat": "wood", "inner": "shade"}],
				["wall", 0, -36, {"len": 5, "height": 2, "mat": "wood"}],
				["keg", 0, -43, {}]]},
	{"id": "1-3", "chapter": "hearth", "name": "Candle Market", "env": "village",
	 "story": "The market square is dark. Shades are hiding behind the stalls, guarding a cellar of cider kegs.",
	 "tip": "Hit a keg and it explodes. Hit one next to another and the blast chains.",
	 "heroes": ["santa", "elf", "santa", "elf"], "stars": [13000, 22500, 31000],
	 "pieces": [["crate_stack", -6, -40, {"top": "shade"}], ["crate_stack", 6, -40, {"top": "shade"}],
				["hut", 0, -46, {"floors": 2, "mat": "wood", "inner": "shade", "top": "shade"}],
				["keg", -2.2, -42, {}], ["keg", 2.2, -42, {}], ["keg", 0, -41, {}]]},
	{"id": "1-4", "chapter": "hearth", "name": "The Hearth Beacon", "env": "village", "lights_beacon": "hearth",
	 "story": "Blitzen has come home. Break the watchtower and the first beacon will burn again.",
	 "tip": "Blitzen's Comet Dash punches straight through towers.",
	 "heroes": ["reindeer", "santa", "elf", "reindeer", "reindeer"], "stars": [15000, 26000, 36000],
	 "pieces": [["tower", 0, -48, {"floors": 3, "mat": "wood", "inner": "shade", "top": "shade"}],
				["hut", -7, -45, {"floors": 1, "mat": "stone", "inner": "shade"}],
				["hut", 7, -45, {"floors": 1, "mat": "stone", "inner": "shade"}],
				["keg", -3, -46, {}], ["keg", 3, -46, {}],
				["wall", 0, -40, {"len": 7, "height": 1, "mat": "stone"}]]},
	# ---------------------------------------------------------------- Chapter II
	{"id": "2-1", "chapter": "pines", "name": "Frostbitten Grove", "env": "forest",
	 "story": "Out in the pines the shades build with ice. Ice shatters, but it hits back hard.",
	 "tip": "Ginger's Spice Burst blows ice apart. Click to detonate.",
	 "heroes": ["gingerbread", "elf", "gingerbread", "santa"], "stars": [14000, 24500, 34000],
	 "pieces": [["hut", -5, -46, {"floors": 2, "mat": "ice", "inner": "shade", "top": "shade"}],
				["hut", 5, -46, {"floors": 2, "mat": "ice", "inner": "shade"}],
				["pyramid", 0, -52, {"size": 3, "mat": "ice", "top": "golem"}]]},
	{"id": "2-2", "chapter": "pines", "name": "Hollow Bridge", "env": "forest",
	 "story": "A bridge of black ice between two towers, and the golems are guarding it.",
	 "tip": "Knock out the supports and the whole bridge comes down.",
	 "heroes": ["reindeer", "gingerbread", "elf", "santa", "elf"], "stars": [16500, 29500, 40500],
	 "pieces": [["bridge", 0, -50, {"mat": "ice", "span": 9, "top": "golem", "inner": "shade"}],
				["tower", 0, -58, {"floors": 2, "mat": "wood", "top": "shade"}],
				["keg", -2, -50, {}], ["keg", 2, -50, {}]]},
	{"id": "2-3", "chapter": "pines", "name": "Golem Hollow", "env": "forest",
	 "story": "Something huge sleeps in the hollow. Two frost golems guard a ring of ice towers.",
	 "tip": "Golems are tough. Drop the towers on them, or slam them with Santa.",
	 "heroes": ["santa", "gingerbread", "reindeer", "santa", "elf", "gingerbread"], "stars": [16000, 28500, 39500],
	 "pieces": [["tower", -6, -48, {"floors": 2, "mat": "ice", "top": "golem", "inner": "shade"}],
				["tower", 6, -48, {"floors": 2, "mat": "ice", "top": "golem"}],
				["pyramid", 0, -54, {"size": 3, "mat": "wood", "top": "shade"}],
				["keg", 0, -48, {}]]},
	{"id": "2-4", "chapter": "pines", "name": "The Pine Beacon", "env": "forest", "lights_beacon": "pines",
	 "story": "The second beacon is frozen inside a fortress of ice. Shatter it.",
	 "tip": "Chain the kegs. One spark can bring down everything.",
	 "heroes": ["santa", "gingerbread", "reindeer", "elf", "gingerbread"], "stars": [27500, 48500, 66500],
	 "pieces": [["tower", -7, -50, {"floors": 3, "mat": "ice", "inner": "shade", "top": "shade"}],
				["tower", 7, -50, {"floors": 3, "mat": "ice", "inner": "shade", "top": "shade"}],
				["hut", 0, -54, {"floors": 2, "mat": "stone", "inner": "golem", "top": "shade"}],
				["wall", 0, -44, {"len": 9, "height": 2, "mat": "ice"}],
				["keg", -3.5, -50, {}], ["keg", 3.5, -50, {}], ["keg", 0, -47, {}]]},
	# ---------------------------------------------------------------- Chapter III
	{"id": "3-1", "chapter": "peak", "name": "Shattered Pass", "env": "peak",
	 "story": "Frostbert found you on the pass. 'Leave the cold to me,' he says.",
	 "tip": "Flash Freeze turns stone brittle. Hit it again and it shatters.",
	 "heroes": ["snowman", "santa", "snowman", "reindeer", "gingerbread", "elf"], "stars": [25000, 44500, 61000],
	 "pieces": [["castle", 0, -54, {"width": 10, "height": 3, "mat": "stone", "top": "shade"}],
				["tower", -8, -60, {"floors": 3, "mat": "stone", "top": "golem", "inner": "shade"}],
				["tower", 8, -60, {"floors": 3, "mat": "ice", "top": "golem", "inner": "shade"}],
				["keg", -5, -57, {}], ["keg", 5, -57, {}]]},
	{"id": "3-2", "chapter": "peak", "name": "Citadel Gate", "env": "peak",
	 "story": "The gate of the citadel is stone, but the frost has got into it. Freeze it, then break it.",
	 "tip": "Freeze a stone wall with Frostbert, then send Santa through it.",
	 "heroes": ["snowman", "santa", "reindeer", "snowman", "gingerbread", "santa", "snowman"], "stars": [22000, 38500, 53000],
	 "pieces": [["castle", 0, -50, {"width": 12, "height": 2, "mat": "stone", "top": "shade"}],
				["hut", -4, -57, {"floors": 1, "mat": "ice", "inner": "golem", "top": "shade"}],
				["hut", 4, -57, {"floors": 2, "mat": "ice", "inner": "shade", "top": "shade"}],
				["keg", 0, -55, {}]]},
	{"id": "3-3", "chapter": "peak", "name": "The Peak Beacon", "env": "peak", "lights_beacon": "peak",
	 "story": "Light the last beacon and Perchta will have to come out and face you.",
	 "tip": "Use the whole team. Every hero has a job.",
	 "heroes": ["reindeer", "snowman", "gingerbread", "santa", "elf", "snowman", "santa"], "stars": [30000, 53000, 73000],
	 "pieces": [["castle", 0, -50, {"width": 12, "height": 2, "mat": "stone", "top": "shade"}],
				["tower", 0, -60, {"floors": 3, "mat": "stone", "inner": "golem", "top": "shade"}],
				["keg", 0, -56, {}],
				["hut", -9, -58, {"floors": 2, "mat": "ice", "inner": "shade", "top": "shade"}],
				["hut", 9, -58, {"floors": 2, "mat": "ice", "inner": "shade", "top": "shade"}],
				["keg", -4, -55, {}], ["keg", 4, -55, {}]]},
	{"id": "3-4", "chapter": "peak", "name": "The Long Night", "env": "citadel", "boss": "perchta",
	 "story": "Perchta waits on her throne of ice with the Solstice Star in her hand. This is the last fight.",
	 "tip": "Hit Perchta hard. Her walls grow back between shots, so keep the pressure on.",
	 "heroes": ["reindeer", "santa", "snowman", "gingerbread", "elf", "santa", "reindeer", "snowman"], "stars": [24500, 43500, 59500],
	 "pieces": [["throne", 0, -58, {}],
				["wall", 0, -48, {"len": 9, "height": 2, "mat": "ice"}],
				["tower", -9, -55, {"floors": 2, "mat": "stone", "top": "shade"}],
				["tower", 9, -55, {"floors": 2, "mat": "stone", "top": "shade"}],
				["keg", -4, -53, {}], ["keg", 4, -53, {}]]},
]

static func order() -> Array:
	var o := []
	for l in LEVELS: o.append(l.id)
	return o

static func get_level(id: String) -> Dictionary:
	for l in LEVELS:
		if l.id == id: return l
	return {}

static func chapter(id: String) -> Dictionary:
	for c in CHAPTERS:
		if c.id == id: return c
	return {}

static func levels_in(chapter_id: String) -> Array:
	return LEVELS.filter(func(l): return l.chapter == chapter_id)
