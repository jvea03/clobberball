class_name Player
extends RefCounted

enum State { RUN, SLIDE, CHECK, RECOVER, STUN, DIVE, HOLD, CHEER, SAD }
enum Role { CAPTAIN, MATE, KEEPER }

var team := 0
var idx := 0
var role := Role.MATE
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := Vector2.RIGHT
var home := Vector2(0.5, 0.5)   # normalised formation spot: x = 0 own goal, 1 enemy goal
var z := 0.0
var vz := 0.0
var state := State.RUN
var st := 0.0
var frozen := false
var knock_team := -1

var speed := 1.0
var power := 1.0
var tackle := 1.0

var charging := false
var charge := 0.0
var charge_target := 0.85
var aim := 0.0
var cool_slide := 0.0
var cool_check := 0.0
var cool_dash := 0.0
var dash_t := 0.0
var i_sprint := false     # sprint button held
var sprint_t := 0.0        # AI sprint burst timer
var stamina := 1.0
var winded := false        # ran the stamina dry; must recover a bit first
var pose_override := ""   # set by celebrations
var face_override := ""
var alpha := 1.0
var slid := false        # true while getting up from a slide tackle
var kick_t := 0.0
var anim := 0.0

var is_human := false
var think := 0.0
var hold_t := 0.0
var pass_after := 1.5
var react_t := 0.0

# Intent: filled by the human reader or by the AI each tick.
var i_move := Vector2.ZERO
var i_shoot := false
var e_shoot := false
var e_pass := false
var e_lob := false
var auto_move := false   # i_move was set by the receive helper, not the stick
var one_touch := ""   # "SHOT", "PASS" or "THRU": struck first time when the incoming pass arrives
var e_item := false
var e_dash := false

var kit_key := ""
var kit: Array = []
var species := "frog"
var pname := ""        # a named character (the Backyard Kids)
var style := ""        # special moves: "bat", "racket", "brawler" or "baby"
var slammed := false    # a body slam has landed


func clear_events() -> void:
	e_shoot = false
	e_pass = false
	e_lob = false
	e_item = false
	e_dash = false


func can_act() -> bool:
	return state == State.RUN and z <= 0.0
