class_name Data
## Tuning constants, teams, arenas and difficulty levels.

const W := 760.0        # pitch width
const H := 400.0        # pitch height
const MOUTH := 56.0     # half the goal mouth height
const BAR := 28.0       # ball must be lower than this to score
const NET := 26.0       # goal depth
const MX := 44          # art margin left/right of the pitch
const TOP := 70         # art margin above the pitch (crowd + wall)
const BOT := 60         # art margin below the pitch (deep enough to keep the HUD off the field)
const GRAVITY := 320.0
## Overall game speed: everything on the pitch runs at this fraction of real time.
## The match clock still counts real seconds.
const GAME_SPEED := 0.9
const CHARGE_TIME := 0.9
const PERFECT_LO := 0.78
const PERFECT_HI := 0.92

enum Item { NONE = -1, BOMB, SNOW, SODA, SPRING }
const ITEM_NAMES := ["BOMB", "SNOWBALL", "TURBO SODA", "SPRING PAD"]

static var TEAMS: Array = [
	{
		"name": "BOG HOPPERS", "short": "BOG", "species": "frog",
		"kit": [Color("#d9378f"), Color("#ffd23f")],
		"alt": [Color("#f2f2f2"), Color("#d9378f")],
		"gk": [Color("#ffb03a"), Color("#6b3fa0")],
		"speed": 1.12, "power": 0.92, "tackle": 0.95,
		"comet": "LEAP", "comet_name": "LEAP COMET",
		"blurb": "FAST. COMET HOPS OVER DEFENDERS.",
		"celebrations": [["LILY PAD LEAP", "wave", "splash"], ["CROAK CHOIR", "bounce", "notes"], ["BELLY FLOP", "slide", "splash"], ["FLY SNATCH", "spin", "flies"], ["POND CONGA", "conga", "bubbles"]],
	},
	{
		"name": "RUST FOXES", "short": "FOX", "species": "fox",
		"kit": [Color("#1fa8a0"), Color("#f4ecd0")],
		"alt": [Color("#23306b"), Color("#f4ecd0")],
		"gk": [Color("#c8e04a"), Color("#2a4a2a")],
		"speed": 1.06, "power": 1.02, "tackle": 1.02,
		"comet": "ZIGZAG", "comet_name": "ZIGZAG COMET",
		"blurb": "BALANCED. COMET SWERVES WILDLY.",
		"celebrations": [["TAIL CHASE", "orbit", "leaves"], ["MOON HOWL", "freeze", "notes", "cheer", "back"], ["POUNCE PILE", "pile", "stars"], ["SLY SHUFFLE", "shake", "confetti"], ["DEN DASH", "conga", "dust"]],
	},
	{
		"name": "BOLT BOTS", "short": "BOT", "species": "bot",
		"kit": [Color("#d7402f"), Color("#2b2d42")],
		"alt": [Color("#f0a02c"), Color("#2b2d42")],
		"gk": [Color("#54c6eb"), Color("#2b2d42")],
		"speed": 0.98, "power": 1.14, "tackle": 1.05,
		"comet": "OVERCLOCK", "comet_name": "OVERCLOCK COMET",
		"blurb": "HEAVY SHOTS. COMET IS PURE SPEED.",
		"celebrations": [["ROBOT DANCE", "robot", "sparks"], ["STACK ATTACK", "tower", "sparks"], ["SYSTEM REBOOT", "reboot", "smoke"], ["LASER SHOW", "laser", "lasers", "cheer", "front"], ["OVERHEAT", "shake", "smoke"]],
	},
	{
		"name": "DIG DOZERS", "short": "DIG", "species": "mole",
		"kit": [Color("#3467c9"), Color("#ffcf33")],
		"alt": [Color("#7ccf5a"), Color("#26331f")],
		"gk": [Color("#ef6b6b"), Color("#3a1d1d")],
		"speed": 1.03, "power": 1.04, "tackle": 1.18,
		"comet": "DIVER", "comet_name": "DIRT DIVER",
		"blurb": "BIG TACKLES. COMET TUNNELS UNDERGROUND.",
		"celebrations": [["DIG DIG DIG", "dig", "dirt"], ["HARD HAT HOP", "wave", "stars"], ["TUNNEL TRAIN", "conga", "dirt"], ["DRILL SPIN", "fastspin", "dirt"], ["MOLE PILE", "pile", "dirt"]],
	},
	{
		"name": "CHEESE HEADS", "short": "CHZ", "species": "cheese",
		"kit": [Color("#c8323c"), Color("#fff1c1")],
		"alt": [Color("#3d3a8f"), Color("#fff1c1")],
		"gk": [Color("#5fd0a8"), Color("#1f3d33")],
		"speed": 0.97, "power": 1.06, "tackle": 1.08,
		"comet": "FONDUE", "comet_name": "FONDUE COMET",
		"blurb": "STICKY. COMET LEAVES DEFENDERS STUCK.",
		"celebrations": [["SAY CHEESE", "freeze", "flash", "cheer", "front"], ["CHEESE WHEEL", "orbit", "crumbs"], ["FONDUE FALLS", "tower", "drips"], ["GRATE SHAKE", "shake", "crumbs"], ["BIG CHEESE", "lift", "confetti"]],
	},
	{
		# The special team: every player is their own character. "squad" overrides the
		# team's species and stats slot by slot (forward, top wing, bottom wing, back, keeper).
		"name": "BACKYARD KIDS", "short": "KID", "species": "girl",
		"kit": [Color("#ff7a2f"), Color("#23306b")],
		"alt": [Color("#f2f2f2"), Color("#ff7a2f")],
		"gk": [Color("#9fd8ff"), Color("#ffffff")],
		"speed": 1.04, "power": 1.04, "tackle": 1.04,
		"squad": [
			{"name": "LINNAEA", "species": "girl", "style": "", "speed": 1.22, "power": 1.25, "tackle": 1.15},
			{"name": "LIAM", "species": "batboy", "style": "bat", "speed": 1.0, "power": 1.12, "tackle": 1.05},
			{"name": "JACE", "species": "goofy", "style": "racket", "speed": 1.08, "power": 0.95, "tackle": 1.0},
			{"name": "JARED", "species": "brawler", "style": "brawler", "speed": 0.98, "power": 1.0, "tackle": 1.25},
			{"name": "BIG BABY", "species": "baby", "style": "baby", "speed": 0.8, "power": 1.1, "tackle": 1.0},
		],
		"comet": "LEAP", "comet_name": "HOME RUN COMET",
		"blurb": "A STAR STRIKER, A BAT, A RACKET AND A GIANT BABY.",
		"celebrations": [["HOME RUN TROT", "orbit", "dust"], ["AIR GUITAR", "bounce", "notes"], ["BACKYARD PILE", "pile", "stars"], ["VICTORY LAP", "conga", "confetti"], ["SHOW OFF", "lift", "confetti"]],
	},
]

static var ARENAS: Array = [
	{
		"name": "MOSSY YARD",
		"grass": [Color("#3f9b4c"), Color("#378a44")], "speck": Color("#2f7a3b"),
		"line": Color("#e9f5df"), "wall": Color("#6b4a32"), "wall2": Color("#4d3524"),
		"stand": Color("#2c2438"), "sign": Color("#ffd23f"), "bumper": Color("#ffb03a"),
		"bumpers": [],
	},
	{
		"name": "NEON DOCK",
		"grass": [Color("#2a3f7a"), Color("#243668")], "speck": Color("#1d2c58"),
		"line": Color("#5ff5ff"), "wall": Color("#3a2a6b"), "wall2": Color("#241a4a"),
		"stand": Color("#120e26"), "sign": Color("#ff5fd2"), "bumper": Color("#ff5fd2"),
		"bumpers": [Vector3(380, 0, 20), Vector3(380, 400, 20)],
	},
	{
		"name": "FURNACE FLATS",
		"grass": [Color("#8a4d33"), Color("#7a432c")], "speck": Color("#693825"),
		"line": Color("#ffe6a8"), "wall": Color("#3b3b45"), "wall2": Color("#26262e"),
		"stand": Color("#1e1414"), "sign": Color("#ff7a2f"), "bumper": Color("#ff7a2f"),
		"bumpers": [Vector3(190, 0, 18), Vector3(570, 0, 18), Vector3(190, 400, 18), Vector3(570, 400, 18)],
	},
]

static var DIFFICULTY: Array = [
	{"name": "EASY", "react": 0.5, "tackle": 0.35, "range": 170.0, "perfect": 0.25, "speed": 0.92, "comet": 0.5, "keeper": 0.85},
	{"name": "NORMAL", "react": 0.28, "tackle": 0.6, "range": 215.0, "perfect": 0.5, "speed": 1.0, "comet": 0.8, "keeper": 1.0},
	{"name": "HARD", "react": 0.14, "tackle": 0.85, "range": 255.0, "perfect": 0.8, "speed": 1.06, "comet": 1.0, "keeper": 1.1},
]
