class_name Cup
extends RefCounted
## The Clobber Cup: a four-team knockout. You play the first semi-final, the CPU
## plays the second one off-screen, and the two winners meet in the final.

enum Round { SEMI, FINAL, DONE }
const ROUND_NAMES := ["SEMI-FINAL", "FINAL", ""]

var you := 0
var seeds: Array[int] = []      # [you, semi opponent, other semi a, other semi b]
var arenas: Array[int] = []     # [semi arena, final arena]
var stage := Round.SEMI
var alive := true
## One entry per match: {"a": team, "b": team, "sa": goals, "sb": goals, "ot": bool}.
## Index 0 is your semi, 1 the other semi, 2 the final.
var results: Array[Dictionary] = []


func start(team: int) -> void:
	you = team
	var rivals: Array[int] = []
	for i in Data.TEAMS.size():
		if i != team:
			rivals.append(i)
	rivals.shuffle()
	seeds = [team]
	seeds.append_array(rivals.slice(0, 3))
	var pool: Array[int] = []
	for i in Data.ARENAS.size():
		pool.append(i)
	pool.shuffle()
	arenas = [pool[0], pool[1 % pool.size()]]
	stage = Round.SEMI
	alive = true
	results.clear()


func round_name() -> String:
	return ROUND_NAMES[stage]


## Who you face next. Only valid while the cup is still being played.
func next_opponent() -> int:
	if stage == Round.SEMI:
		return seeds[1]
	return winner(results[1])


func next_arena() -> int:
	return arenas[0] if stage == Round.SEMI else arenas[1]


## Feed in the score of the match you just played (your goals first).
func record(mine: int, theirs: int, overtime := false) -> void:
	if stage == Round.DONE:
		return
	var opp := next_opponent()
	results.append({"a": you, "b": opp, "sa": mine, "sb": theirs, "ot": overtime})
	if stage == Round.SEMI:
		results.append(simulate(seeds[2], seeds[3]))
		if mine > theirs:
			stage = Round.FINAL
		else:
			alive = false
			# The cup still finishes without you, so the bracket gets a champion.
			results.append(simulate(winner(results[0]), winner(results[1])))
			stage = Round.DONE
	else:
		alive = mine > theirs
		stage = Round.DONE


func champion() -> int:
	if results.size() < 3:
		return -1
	return winner(results[2])


func won() -> bool:
	return stage == Round.DONE and alive


static func winner(r: Dictionary) -> int:
	return r["a"] if r["sa"] > r["sb"] else r["b"]


## A quick off-screen result. Stronger teams win a little more often, and a draw
## goes to sudden death like a real match.
static func simulate(a: int, b: int) -> Dictionary:
	var ta: Dictionary = Data.TEAMS[a]
	var tb: Dictionary = Data.TEAMS[b]
	var ra: float = ta["speed"] + ta["power"] + ta["tackle"]
	var rb: float = tb["speed"] + tb["power"] + tb["tackle"]
	var sa := randi_range(0, 4) + (1 if randf() < clampf(0.35 + (ra - rb), 0.1, 0.6) else 0)
	var sb := randi_range(0, 4) + (1 if randf() < clampf(0.35 + (rb - ra), 0.1, 0.6) else 0)
	var ot := false
	if sa == sb:
		ot = true
		if randf() < 0.5:
			sa += 1
		else:
			sb += 1
	return {"a": a, "b": b, "sa": sa, "sb": sb, "ot": ot}
