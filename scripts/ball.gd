class_name Ball
extends RefCounted

var pos := Vector2.ZERO
var z := 0.0
var vel := Vector2.ZERO
var vz := 0.0
var holder: Player = null
var lock := 0.0            # the player in lock_p can't re-take the ball until this runs out
var lock_p: Player = null
var spin := 0.0

var shot_kind := 0         # 0 none, 1 weak, 2 charged, 3 perfect, 4 comet
var shot_team := -1
var shooter: Player = null
var shot_from := Vector2.ZERO   # where the current shot was struck
var beaten: Array[Player] = []
var pass_from: Player = null
var pass_target: Player = null
var last_team := -1
var last_touch: Player = null
var in_net := false

var comet := false
var comet_style := ""
var comet_base := Vector2.ZERO
var comet_dir := Vector2.ZERO
var comet_speed := 300.0
var comet_t := 0.0
var hidden := false
var stuck_checked: Array[Player] = []


func clear_shot() -> void:
	shot_kind = 0
	shot_team = -1
	beaten.clear()
	stuck_checked.clear()
	comet = false
	hidden = false


func speed() -> float:
	return vel.length()
