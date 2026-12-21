extends RefCounted
## Intent selection only: no movement, consumption or task side effects.
const P = preload("res://survival/physiology.gd")
enum Intent { TASK, REST, FOOD, WATER, FLEE }
const SWITCH_MARGIN: int = 10
const CRITICAL: int = 90

static func choose(values: Vector4i, threat: bool, cautiousness: int, previous: int, task_available: bool) -> int:
	if threat:
		return Intent.FLEE
	var caution: int = clampi(cautiousness,0,100)
	var scores: Array[int] = [
		25 if task_available else -1,
		maxi(100-int(values.z*100/P.LIMIT),100-int(values.w*100/P.LIMIT)),
		int(values.x*100/P.LIMIT),
		int(values.y*100/P.LIMIT)
	]
	# Critical physical needs outrank personality and task hysteresis.
	var critical_best: int = -1
	for candidate in [Intent.WATER,Intent.FOOD,Intent.REST]:
		if scores[candidate] >= CRITICAL and (critical_best == -1 or scores[candidate] > scores[critical_best]):
			critical_best = candidate
	if critical_best != -1:
		return critical_best
	# Cautious survivors prioritize recovery sooner.
	scores[Intent.REST] += int(caution/10)
	var best: int = Intent.REST
	for candidate in [Intent.WATER,Intent.FOOD,Intent.REST,Intent.TASK]:
		if scores[candidate] > scores[best]:
			best = candidate
	if previous >= Intent.TASK and previous <= Intent.WATER and scores[previous] >= 0:
		if scores[best]-scores[previous] < SWITCH_MARGIN:
			return previous
	return best
