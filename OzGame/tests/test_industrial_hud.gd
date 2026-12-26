extends SceneTree
const Hud = preload("res://presentation/industrial_hud.gd")
var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	var status := {"needs":{"hunger":3240,"thirst":6480,"energy":103680,"stamina":108000},
		"injuries":{"bleeding":2},"exposure":{"sanity":102600},
		"pack":{"counts":{"food":3,"food_fresh":2,"water":3,"bandage":1}}}
	var view := Hud.compose("Ano 1 | 01 de Abril","08:39","Limpo",20,85,status,["food_fresh"],false,false)
	check(view["health"]==85,"health")
	check(view["needs"]==[3,6,96,100,95],"needs semantics")
	check(view["counts"]==[5,3,1],"food variants and available items")
	check(view["bleeding"]==2,"injury")
	check(view["weapon"]=={"kind":"unarmed"},"no fabricated armament")
	check(view["date"]=="Ano 1 | 01 de Abril" and view["hour"]=="08:39" and view["weather"]=="Limpo","clock")
	check(Hud.percent(-10)==0 and Hud.percent(120000)==100,"range")
	check(Hud.weapon_view({"kind":"melee","durability":85})=={"kind":"melee","durability":85},"melee without ammo")
	check(Hud.weapon_view({"kind":"firearm","durability":85,"loaded":12,"reserve":36})=={"kind":"firearm","durability":85,"loaded":12,"reserve":36},"firearm ammo and durability")
	check(Hud.weapon_view({"kind":"firearm","durability":85})=={"kind":"unarmed"},"reject incomplete weapons")
	check(Hud.weapon_view({"kind":"melee","durability":-1})=={"kind":"unarmed"},"reject invalid durability")
	hud.present(view)
	view["health"]=0
	check(hud.presentation_snapshot()["health"]==85,"isolated presentation")
	hud.present_notice("Save concluído")
	check(hud.mouse_filter==Control.MOUSE_FILTER_IGNORE,"no input interception")
	check(hud._typeface.base_font == ThemeDB.fallback_font and hud._typeface.variation_embolden > 0.0,"consistent font weight")
	check(hud.text_width("100%",hud.fit_text_size("100%",10,29)) <= 29 and hud.text_width("Sangramento",hud.fit_text_size("Sangramento",10,75)) <= 75,"compact texts fit panels")
	check(hud.text_width("Desarmado",hud.fit_text_size("Desarmado",11,76)) <= 76 and hud.text_width("100/100",hud.fit_text_size("100/100",11,90)) <= 90,"important labels fit")
	check(hud._typeface.has_char(0x00e7) and hud._typeface.has_char(0x00b0),"Portuguese and temperature glyphs")
	await process_frame
	await process_frame
	var neutral := Hud.compose("Ano 1 | Dia de Ano","00:00","Chuva",3,0,status,[],false,true)
	hud.present(neutral)
	check(hud.presentation_snapshot()["dead"] and neutral["date"].ends_with("Dia de Ano"),"death and neutral date")
	await process_frame
	neutral["weapon"] = Hud.weapon_view({"kind":"firearm","durability":85,"loaded":12,"reserve":36})
	hud.present(neutral)
	await process_frame
	neutral["weapon"] = Hud.weapon_view({"kind":"melee","durability":50})
	hud.present(neutral)
	await process_frame
	print("OZ_INDUSTRIAL_HUD: ",checks-failures,"/",checks," PASS")
	quit(0 if failures==0 else 1)
