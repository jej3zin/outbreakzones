extends RefCounted
## Pure physiological arithmetic. Caller owns clock, actor eligibility and persistence.
const Clock = preload("res://core/world_clock.gd")
const LIMIT: int = Clock.TICKS_PER_DAY
enum Activity { REST, WALK, SPRINT, SLEEP }
const SLEEP_ENERGY_RATE: int = 4
const SLEEP_STAMINA_RATE: int = 20

static func advance(hunger: int, thirst: int, energy: int, stamina: int, ticks: int, activity: int) -> Vector4i:
	if ticks < 0 or ticks > LIMIT or activity < Activity.REST or activity > Activity.SLEEP:
		return Vector4i(-1,-1,-1,-1)
	if mini(mini(hunger,thirst),mini(energy,stamina)) < 0 or maxi(maxi(hunger,thirst),maxi(energy,stamina)) > LIMIT:
		return Vector4i(-1,-1,-1,-1)
	if activity == Activity.SLEEP:
		return Vector4i(mini(LIMIT,hunger+ticks),mini(LIMIT,thirst+ticks*2),mini(LIMIT,energy+ticks*SLEEP_ENERGY_RATE),mini(LIMIT,stamina+ticks*SLEEP_STAMINA_RATE))
	var stamina_rate: int = 20
	if activity == Activity.WALK:
		stamina_rate = 4
	elif activity == Activity.SPRINT:
		stamina_rate = -30
	return Vector4i(mini(LIMIT,hunger+ticks*(1+activity)),mini(LIMIT,thirst+ticks*(2+activity)),maxi(0,energy-ticks*(1+activity)),clampi(stamina+ticks*stamina_rate,0,LIMIT))
