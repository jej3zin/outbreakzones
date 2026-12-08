extends RefCounted
## Pure, versioned climate model. No mutable RNG or wall clock.
const MODEL_VERSION: int = 1
const YEAR_DAYS: int = 365
const SLOT_SECONDS: int = 14400
const SLOTS_PER_DAY: int = 6
enum Season { SPRING, SUMMER, AUTUMN, WINTER }
enum Weather { CLEAR, CLOUDY, RAIN, FOG }
const SEASON_NAMES := ["Primavera", "Verão", "Outono", "Inverno"]
const WEATHER_NAMES := ["Limpo", "Nublado", "Chuva", "Neblina"]
# Provisional temperate-region model; no real geographic assignment.
const RAIN_WEIGHT := [32, 28, 32, 18]
const FOG_WEIGHT := [8, 5, 12, 20]
const BASE_TEMP := [19, 27, 16, 8]
const SLOT_TEMP := [-4, -5, 1, 5, 3, -1]

static func season_at(day: int) -> int:
	var year_day := posmod(day, YEAR_DAYS)
	if year_day < 91:
		return Season.SPRING
	if year_day < 182:
		return Season.SUMMER
	if year_day < 273:
		return Season.AUTUMN
	return Season.WINTER

static func slot_at(day: int, second: int) -> int:
	return day * SLOTS_PER_DAY + clampi(floori(float(second) / SLOT_SECONDS), 0, SLOTS_PER_DAY - 1)

static func roll_at(slot: int, seed: int) -> int:
	# Bounded integer arithmetic; stable across order, chunks and reloads.
	const MODULUS: int = 2147483647
	var state := posmod(posmod(slot, MODULUS) * 48271 + posmod(seed, MODULUS) * 69621 + 1, MODULUS)
	state = posmod(state * 48271 + 17, MODULUS)
	return posmod(state, 100)

static func sample(day: int, second: int, seed: int) -> Dictionary:
	var season := season_at(day)
	var slot := slot_at(day, second)
	var roll := roll_at(slot, seed)
	var weather: int = Weather.CLEAR
	if roll < RAIN_WEIGHT[season]:
		weather = Weather.RAIN
	elif roll < RAIN_WEIGHT[season] + FOG_WEIGHT[season]:
		weather = Weather.FOG
	elif roll < RAIN_WEIGHT[season] + FOG_WEIGHT[season] + 24:
		weather = Weather.CLOUDY
	var temp: int = BASE_TEMP[season] + SLOT_TEMP[posmod(slot, SLOTS_PER_DAY)]
	if weather == Weather.RAIN:
		temp -= 3
	elif weather == Weather.CLOUDY:
		temp -= 1
	return {"model": MODEL_VERSION, "season": season, "weather": weather, "slot": slot, "temperature_c": temp}

static func weather_name(weather: int) -> String:
	return WEATHER_NAMES[clampi(weather, 0, WEATHER_NAMES.size() - 1)]

static func season_name(season: int) -> String:
	return SEASON_NAMES[clampi(season, 0, SEASON_NAMES.size() - 1)]
