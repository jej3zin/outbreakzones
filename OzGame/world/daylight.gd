extends CanvasModulate
## Ambient light follows the authoritative simulation clock, not wall-clock time.
const SECONDS_PER_DAY: int = 86400
const NIGHT := Color(0.30, 0.38, 0.55, 1.0)
const WARM := Color(0.82, 0.66, 0.54, 1.0)
const DAY := Color(1.0, 1.0, 1.0, 1.0)
var _last_second: int = -1

static func ambient_at(second: int) -> Color:
	var t := posmod(second, SECONDS_PER_DAY)
	if t < 18000 or t >= 75600:
		return NIGHT
	if t < 21600:
		return NIGHT.lerp(WARM, float(t - 18000) / 3600.0)
	if t < 28800:
		return WARM.lerp(DAY, float(t - 21600) / 7200.0)
	if t < 64800:
		return DAY
	if t < 68400:
		return DAY.lerp(WARM, float(t - 64800) / 3600.0)
	return WARM.lerp(NIGHT, float(t - 68400) / 7200.0)

static func phase_at(second: int) -> String:
	var t := posmod(second, SECONDS_PER_DAY)
	if t < 18000 or t >= 75600:
		return "Noite"
	if t < 28800:
		return "Amanhecer"
	if t < 64800:
		return "Dia"
	return "Entardecer"

func apply_second(second: int) -> void:
	var t := posmod(second, SECONDS_PER_DAY)
	if t == _last_second:
		return
	color = ambient_at(t)
	_last_second = t
