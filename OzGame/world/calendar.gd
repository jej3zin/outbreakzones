extends RefCounted
## Calendar v1: 13 x 28 days + one intercalary neutral day.
## Official fictional calendar. Gregorian epoch/conversion is not yet defined.
const VERSION: int = 1
const MONTHS_PER_YEAR: int = 13
const DAYS_PER_MONTH: int = 28
const DAYS_PER_WEEK: int = 7
const REGULAR_DAYS: int = MONTHS_PER_YEAR * DAYS_PER_MONTH
const YEAR_DAYS: int = REGULAR_DAYS + 1
const SOL_MONTH: int = 4
const MONTH_NAMES := ["Abril", "Maio", "Junho", "Sol", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro", "Janeiro", "Fevereiro", "Março"]
const NEUTRAL_NAME: String = "Dia de Ano"
const NEUTRAL_ALIAS: String = "Dia Branco"
const NEUTRAL_INDEX: int = REGULAR_DAYS
const SEASON_DAYS: int = 91
enum Season { SPRING, SUMMER, AUTUMN, WINTER }

static func season_at(day_index: int) -> int:
	var year_day := posmod(day_index, YEAR_DAYS)
	# The neutral day has no month/week; winter climate continues until new year.
	return mini(floori(float(year_day) / SEASON_DAYS), Season.WINTER)

static func date_at(day_index: int) -> Dictionary:
	var year_day := posmod(day_index, YEAR_DAYS)
	@warning_ignore("integer_division")
	var year: int = day_index / YEAR_DAYS + 1
	if year_day == NEUTRAL_INDEX:
		return {"version": VERSION, "year": year, "month": 0, "day": 0, "week": 0, "weekday": 0, "neutral": true}
	@warning_ignore("integer_division")
	var month: int = year_day / DAYS_PER_MONTH + 1
	var day := posmod(year_day, DAYS_PER_MONTH) + 1
	@warning_ignore("integer_division")
	var week: int = (day - 1) / DAYS_PER_WEEK + 1
	return {"version": VERSION, "year": year, "month": month, "day": day, "week": week, "weekday": posmod(day - 1, DAYS_PER_WEEK) + 1, "neutral": false}

static func label_at(day_index: int) -> String:
	var date := date_at(day_index)
	if date["neutral"]:
		return "Ano %d | %s" % [date["year"], NEUTRAL_NAME]
	var month_label: String = MONTH_NAMES[int(date["month"]) - 1]
	return "Ano %d | %02d de %s" % [date["year"], date["day"], month_label]
