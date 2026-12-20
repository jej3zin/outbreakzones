extends SceneTree
const Clock = preload("res://core/world_clock.gd")
const Registry = preload("res://outbreak/civilian_registry.gd")
const Regions = preload("res://outbreak/regional_state.gd")
const Controller = preload("res://outbreak/infected_controller.gd")
const Simulation = preload("res://outbreak/simulation.gd")
const Session = preload("res://survival/session.gd")
const Policy = preload("res://shelter/supply_policy.gd")
const Placement = preload("res://shelter/placement.gd")
const Bases = preload("res://shelter/base_registry.gd")
const Community = preload("res://shelter/community_checkpoint.gd")
const CommunityCodec = preload("res://shelter/community_codec.gd")
const Checkpoint = preload("res://shelter/treatment_checkpoint.gd")
const Previous = preload("res://shelter/water_checkpoint.gd")
const Inventory = preload("res://survival/inventory.gd")
const Foods = preload("res://survival/food_catalog.gd")
const SeedCheckpoint = preload("res://shelter/seed_checkpoint.gd")
const Codec = preload("res://shelter/treatment_codec.gd")
const OldCodec = preload("res://shelter/water_codec.gd")
const Legacy = preload("res://outbreak/checkpoint_codec.gd")
const Store = preload("res://outbreak/checkpoint_store.gd")
const Power = preload("res://shelter/base_power.gd")
const Farm = preload("res://shelter/base_agriculture.gd")
const Climate = preload("res://world/climate.gd")
const Terrain = preload("res://world/terrain.gd")
const A := Vector3i(10,3,0)
const B := Vector3i(11,3,0)
const C := Vector3i(12,3,0)
const TARGET := Vector2i(336,80)
var checks: int = 0
var failures: int = 0

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func walk_to(actors: RefCounted,target: Vector2i) -> bool:
	for i in range(256):
		var pixel: Vector2i = actors.actor_view(1)["pixel"]
		if pixel == target:
			return true
		var delta := target-pixel
		var step := Vector2i(clampi(delta.x,-8,8),0) if delta.x != 0 else Vector2i(0,clampi(delta.y,-8,8))
		if not actors.sync_player_position(pixel+step,0):
			return false
	return false

func fixture(day: int, community: bool = false, gate_test: bool = false) -> Dictionary:
	var clock = Clock.new()
	var actors = Registry.new()
	var regions = Regions.new()
	var controller = Controller.new()
	var sim = Simulation.new()
	var site = Placement.new()
	var bases = Bases.new()
	check(clock.restore({"schema":1,"day_index":day,"tick_of_day":Clock.TICKS_PER_DAY-1}),"clock")
	check(actors.configure([120,120,120,120],10000,2701) and actors.configure_combat(12,20,10,6) and actors.spawn_at(Vector2i(32,32)) == 1 and actors.bind_player(1) and actors.sync_active(Vector2i.ZERO),"owner")
	check(regions.configure(actors,50,40,30,80) and controller.configure(actors,120,120,12,120),"AI")
	check(sim.configure(clock,actors,regions,controller) and site.configure(actors) and sim.attach_shelter(site) and bases.configure(actors),"domains")
	var survival: RefCounted = Policy.build(clock,actors,Policy.TREATMENT_VERSION)
	check(survival != null and survival.uses_treatment_profile(),"v7 topology")
	var pristine_clock: Dictionary = clock.snapshot()
	var pristine_survival: Dictionary = survival.snapshot()
	check(not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false) and clock.snapshot() == pristine_clock and survival.snapshot() == pristine_survival,"H06k: missing maintenance rejected before any time or state change")
	check(not survival.take(5,"seed_carrot",1) and survival.take(1,"water",3) and survival.take(1,"food",2),"remote source denied")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL) and survival.take(4,"seed",3),"generic source")
	check(walk_to(actors,Policy.VARIETY_SOURCE_PIXEL) and survival.take(5,"seed_carrot",3) and survival.take(5,"seed_corn",3) and not survival.take(5,"seed_corn",1),"bounded varieties")
	check(survival.deposit(5,"food",1) and not survival.consume("seed_carrot"),"source accepts food; seeds not food")
	check(walk_to(actors,Policy.SEED_SOURCE_PIXEL) and survival.deposit(4,"seed_carrot",1),"other source holds variety")
	check(walk_to(actors,Vector2i(32,32)) and survival.deposit(1,"seed_corn",1),"original source holds variety")
	if gate_test:
		check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"wood",6) and survival.take(3,"stone",2) and survival.take(3,"scrap",2),"route materials")
	check(walk_to(actors,Vector2i(336,112) if gate_test else TARGET) and bases.create_base(Rect2i(10,3,4,2) if gate_test else Rect2i(10,2,3,2)) == 1,"first base")
	var upkeep: RefCounted = survival.create_maintenance(bases,site)
	check(upkeep != null and sim.attach_maintenance(upkeep,survival) and upkeep.uses_crop_varieties(),"variety stock")
	var grid: RefCounted = survival.create_power(bases)
	check(grid != null,"power created")
	var before_tick: Dictionary = survival.snapshot()
	check(not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false) and survival.snapshot() == before_tick,"H06k: unattached grid rejected")
	check(sim.attach_power(grid,survival),"power attached")
	var farm: RefCounted = survival.create_agriculture(bases,site)
	check(farm != null and not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false) and survival.snapshot() == before_tick,"H06k: unattached farm rejected")
	check(sim.attach_agriculture(farm,survival),"farm attached")
	if community:
		return {"site":site,"registry":actors,"survival":survival,"bases":bases,"maintenance":upkeep,"agriculture":farm,"power":grid,"clock":clock,"simulation":sim,"player":{"id":1,"position":Vector2(actors.actor_view(1)["pixel"]),"zoom":2}}
	check(survival.transfer_base_stock(1,"water",3,true) and survival.transfer_base_stock(1,"seed",1,true),"water and generic seed")
	var before: Dictionary = upkeep.snapshot()
	check(not survival.plant_crop(1,A,"seed_carrot") and not survival.plant_crop(1,A,"unknown") and not survival.plant_crop(1,A,7) and upkeep.snapshot() == before,"wrong seed or type no debit")
	check(survival.plant_crop(1,A) and survival.transfer_base_stock(1,"seed_carrot",1,true) and survival.plant_crop(1,B,"seed_carrot"),"pay two species")
	check(walk_to(actors,Vector2i(400,80)) and survival.transfer_base_stock(1,"seed_corn",1,true) and survival.plant_crop(1,C,"seed_corn"),"pay third species")
	check(upkeep.stock_view(1)["counts"].is_empty() and not survival.harvest_crop(1,C),"all costs consumed, no immature yield")
	check(walk_to(actors,Vector2i(464,80)) and bases.create_base(Rect2i(14,2,1,2)) == 2 and survival.transfer_base_stock(2,"seed_corn",1,true),"variant-only stock")
	check(walk_to(actors,TARGET),"return to first base")
	return {"clock":clock,"registry":actors,"simulation":sim,"survival":survival,"site":site,"bases":bases,"maintenance":upkeep,"power":grid,"agriculture":farm,"player":{"id":1,"position":Vector2(TARGET),"zoom":2}}

func capture(world: Dictionary) -> Dictionary:
	return Checkpoint.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

func advance(world: Dictionary) -> bool:
	return world["simulation"].tick_survival(Vector2i.ZERO,world["survival"],Session.Activity.REST,true,false,false)

# This scenario uses the real starter materials and actual calendar ticks;
# no mature plots, power charge, food lots, water or treatment deadlines are
# fabricated or edited in any checkpoint.
func install_all(world: Dictionary) -> bool:
	var survival: RefCounted = world["survival"]
	var actors: RefCounted = world["registry"]
	var upkeep: RefCounted = world["maintenance"]
	var farm: RefCounted = world["agriculture"]
	check(walk_to(actors,Vector2i(64,32)) and survival.take(2,"wood",4) and survival.take(2,"cloth",2) and survival.take(2,"scrap",2),"source 2 conserved")
	check(walk_to(actors,TARGET) and survival.transfer_base_stock(1,"wood",4,true) and survival.transfer_base_stock(1,"cloth",2,true) and survival.transfer_base_stock(1,"scrap",2,true),"first resource trip")
	check(walk_to(actors,Vector2i(96,80)) and survival.take(3,"wood",6) and survival.take(3,"stone",4) and survival.take(3,"scrap",4),"source 3 conserved within pack capacity")
	check(walk_to(actors,TARGET) and survival.transfer_base_stock(1,"wood",6,true) and survival.transfer_base_stock(1,"stone",4,true) and survival.transfer_base_stock(1,"scrap",4,true),"second resource trip")
	check(upkeep.stock_view(1)["counts"] == {"wood":10,"stone":4,"cloth":2,"scrap":6},"full starter material ledger")
	for device in [Power.Device.SOLAR,Power.Device.BATTERY,Power.Device.LAMP,Power.Device.FRIDGE]:
		check(survival.install_base_power(1,device),"pay installed electrical device %d" % device)
	check(survival.install_rain_collector(1) and survival.install_water_treatment(1),"pay both water devices")
	check(upkeep.stock_view(1)["counts"] == {"wood":4},"all six installations fit starter resources exactly")
	check(survival.set_base_lamp(1,true) and survival.set_base_fridge(1,true) and survival.set_auto_irrigation(1,true),"request power and irrigation")
	check(farm.collector_view(1)["reserve"] == 0 and farm.treatment_status(1) == "livre","no free output")
	return world["power"].grid_view(1)["installed"] == 15

func clock_tick(world: Dictionary) -> int:
	return world["clock"].day_index()*Clock.TICKS_PER_DAY+world["clock"].tick_of_day()

var total_ticks: int = 0
var powered_slots: int = 0
var unpowered_slots: int = 0

# Independent per-slot energy ledger; uses only immutable climate observations,
# prior saved fields and documented DEV demand/capacity.
func settle_slot(world: Dictionary) -> bool:
	var clock: RefCounted = world["clock"]
	var grid: RefCounted = world["power"]
	var sim: RefCounted = world["simulation"]
	var survival: RefCounted = world["survival"]
	var before: Dictionary = grid.grid_view(1)
	var start: int = clock_tick(world)
	var slot: int = Climate.slot_at(clock.day_index(),clock.second_of_day())
	var phase: int = posmod(slot,6)
	var generation: int = 0
	if (before["active"] & Power.Device.SOLAR) != 0 and phase in [2,3,4]:
		var weather: int = Climate.sample(clock.day_index(),phase*14400,Terrain.SEED)["weather"]
		generation = 12 if weather == Climate.Weather.CLEAR else (6 if weather == Climate.Weather.CLOUDY else 3)
	var available: int = before["charge"]+generation
	var cold: bool = (before["active"] & Power.Device.FRIDGE) != 0 and before["cold_enabled"] and available >= 3
	if cold:
		available -= 3
	var lamp: bool = (before["active"] & Power.Device.LAMP) != 0 and before["enabled"] and available >= 4
	if lamp:
		available -= 4
	var charge: int = mini(24,available) if (before["active"] & Power.Device.BATTERY) != 0 else 0
	var count: int = Power.SLOT_TICKS-posmod(start,Power.SLOT_TICKS)
	for i in range(count):
		if not sim.tick_survival(Vector2i.ZERO,survival,Session.Activity.REST,true,false,false):
			check(false,"runtime rejected tick %d" % (start+i))
			return false
	total_ticks += count
	var after: Dictionary = grid.grid_view(1)
	check(clock_tick(world) == start+count,"single calendar advance slot %d" % slot)
	check(after["charge"] == charge and after["generated"] == generation and after["cold_served"] == cold and after["served"] == lamp and after["active"] == after["installed"],"exact integrated energy ledger slot %d" % slot)
	check(not grid.process_slot(),"slot not replayable %d" % slot)
	if cold:
		powered_slots += 1
	else:
		unpowered_slots += 1
	return true

func settle_slots(world: Dictionary,count: int) -> bool:
	for i in range(count):
		if not settle_slot(world):
			return false
	return true

func community_orders() -> void:
	var world := fixture(14,true)
	var actors: RefCounted = world["registry"]
	var survival: RefCounted = world["survival"]
	var bases: RefCounted = world["bases"]
	var stock: RefCounted = world["maintenance"]
	var farm: RefCounted = world["agriculture"]
	var board: RefCounted = farm.planting_orders()
	check(board != null and farm.planting_orders() == board,"one board per farm")
	var first: int = actors.spawn_at(Vector2i(392,80))
	var second: int = actors.spawn_at(Vector2i(368,80))
	check(first == 2 and second == 3,"two real civilians")
	check(not board.enroll(1,1) and not board.enroll(1,99),"exclude player and unknown ID")
	check(board.assign(1,1,first,A,"seed").is_empty(),"no unaffiliated worker")
	check(board.enroll(1,first) and board.enroll(1,second),"explicit local membership")
	check(board.assign(1,1,first,A,"bad").is_empty() and board.assign(1,1,first,Vector3i(14,3,0),"seed").is_empty(),"catalog and territory")
	check(survival.transfer_base_stock(1,"seed",2,true) and survival.transfer_base_stock(1,"water",1,true),"two seeds one water")
	var initial: Dictionary = stock.snapshot()
	var order: Dictionary = board.assign(1,1,first,A,"seed")
	check(order.get("state") == "assigned" and stock.snapshot() == initial,"no reservation")
	order["state"] = "done"
	check(board.view(1)["state"] == "assigned" and board.assign(1,1,first,B,"seed").is_empty(),"copy and conflicting replay")
	check(board.assign(2,1,first,B,"seed").is_empty() and board.assign(2,1,second,A,"seed").is_empty(),"one worker and cell")
	board.advance()
	check(board.view(1)["state"] == "walking" and actors.actor_view(first)["pixel"] == Vector2i(384,80) and stock.snapshot() == initial,"nearby player cannot lend reach")
	check(actors.set_threat(first,true),"threat")
	board.advance()
	check(board.view(1)["state"] == "threat" and stock.snapshot() == initial,"flight before work")
	check(actors.set_threat(first,false) and actors.sync_active(Vector2i(Terrain.MAX_CHUNK,Terrain.MAX_CHUNK)),"unload")
	board.advance()
	check(board.view(1)["state"] == "inactive" and stock.snapshot() == initial,"no offscreen credit")
	check(actors.sync_active(Vector2i.ZERO) and not board.assign(2,1,second,B,"seed").is_empty(),"reactivate")
	check(not board.assign(1,1,first,A,"seed").is_empty() and board.assign(3,1,second,C,"seed").is_empty(),"original request is idempotent")
	check(walk_to(actors,Vector2i(464,80)) and not bases.can_access_stock(1),"owner away")
	check(actors.actor_view(first)["pixel"] == Vector2i(384,80),"no movement while fleeing or unloaded")
	board.advance()
	check(board.view(1)["state"] == "done" and farm.has_plot(A),"worker access independent of owner")
	check(board.view(2)["state"] == "materials" and not farm.has_plot(B),"last water contention")
	check(stock.stock_view(1)["counts"] == {"seed":1},"one exact payment")
	check(board.assign(1,1,first,A,"seed")["state"] == "done","completed replay")
	board.advance()
	check(stock.stock_view(1)["counts"] == {"seed":1} and not board.cancel(1),"no second payment")
	check(walk_to(actors,TARGET) and survival.transfer_base_stock(1,"water",1,true),"resupply")
	board.advance()
	check(board.view(2)["state"] == "done" and farm.has_plot(B) and stock.stock_view(1)["counts"].is_empty(),"resumed once")
	check(not board.assign(3,1,second,C,"seed").is_empty() and board.cancel(3) and not board.cancel(3),"cancel once")
	check(not board.assign(4,1,second,C,"seed").is_empty() and board.leave(second) and board.view(4)["state"] == "invalid","membership revoked")
	check(not board.assign(5,1,first,C,"seed").is_empty() and actors.mark_dead(first),"worker dies")
	board.advance()
	check(board.view(5)["state"] == "invalid" and not farm.has_plot(C),"death invalidates task")
	check(board.enroll(1,second) and not board.assign(6,1,second,C,"seed").is_empty() and bases.abandon(1),"claim released")
	board.advance()
	check(board.view(6)["state"] == "invalid" and not farm.has_plot(C),"abandonment invalidates task")

func community_player_race() -> void:
	var world := fixture(14,true)
	var actors: RefCounted = world["registry"]
	var survival: RefCounted = world["survival"]
	var stock: RefCounted = world["maintenance"]
	var farm: RefCounted = world["agriculture"]
	var board: RefCounted = farm.planting_orders()
	var worker: int = actors.spawn_at(Vector2i(368,80))
	check(board.enroll(1,worker) and not board.assign(1,1,worker,A,"seed_carrot").is_empty(),"carrot order")
	check(survival.transfer_base_stock(1,"seed_carrot",1,true) and survival.transfer_base_stock(1,"water",1,true),"fund carrot")
	check(survival.plant_crop(1,A,"seed_carrot"),"player plants first")
	var paid: Dictionary = stock.snapshot()
	board.advance()
	check(board.view(1)["state"] == "invalid" and stock.snapshot() == paid,"occupied by player, no extra debit")
	check(not board.assign(2,1,worker,B,"seed_corn").is_empty(),"new order for same worker")
	check(survival.transfer_base_stock(1,"seed_corn",1,true) and survival.transfer_base_stock(1,"water",1,true),"fund corn")
	board.advance()
	check(board.view(2)["state"] == "done" and farm.plot_view(B)["seed_id"] == "seed_corn","actual seed preserved")
	check(stock.stock_view(1)["counts"].is_empty(),"corn charged once")

func community_gate_route() -> void:
	var world := fixture(14,true,true)
	var actors: RefCounted = world["registry"]
	var survival: RefCounted = world["survival"]
	var site: RefCounted = world["site"]
	var stock: RefCounted = world["maintenance"]
	var farm: RefCounted = world["agriculture"]
	var board: RefCounted = farm.planting_orders()
	var gate := Vector3i(11,4,0)
	check(survival.build_shelter(site,B,"wall"),"real wall")
	check(walk_to(actors,Vector2i(336,144)) and survival.build_shelter(site,gate,"gate"),"closed gate")
	check(survival.transfer_base_stock(1,"seed",1,true) and survival.transfer_base_stock(1,"water",1,true),"route stock")
	var initial: Dictionary = stock.snapshot()
	var start := Vector2i(432,112)
	var worker: int = actors.spawn_at(start)
	check(board.enroll(1,worker) and not board.assign(1,1,worker,A,"seed").is_empty(),"order behind wall")
	for _i in range(12):
		board.advance()
	check(board.view(1)["state"] == "blocked" and actors.actor_view(worker)["pixel"] == start and stock.snapshot() == initial,"no bypass outside claim")
	world["player"]["position"] = Vector2(336,144)
	var blocked := community_capture(world)
	var reopened := Community.restore(blocked)
	check(not reopened.is_empty() and community_capture(reopened) == blocked,"blocked checkpoint exact")
	if not reopened.is_empty():
		var retry: RefCounted = reopened["agriculture"].planting_orders()
		for i in range(12):
			retry.advance()
		check(retry.view(1)["state"] == "blocked" and reopened["maintenance"].snapshot() == initial,"reload respects closed gate")
		check(reopened["survival"].set_shelter_gate(reopened["site"],gate,true),"open restored gate")
		for i in range(48):
			retry.advance()
		check(retry.view(1)["state"] == "done" and reopened["maintenance"].stock_view(1)["counts"].is_empty(),"replan after load and charge once")
	check(survival.set_shelter_gate(site,gate,true),"open route")
	for _i in range(12):
		board.advance()
		if board.view(1)["state"] == "walking":
			break
	var before: Vector2i = actors.actor_view(worker)["pixel"]
	check(before != start and stock.snapshot() == initial,"no debit on first step")
	check(survival.set_shelter_gate(site,gate,false),"shut gate during approach")
	for _i in range(12):
		board.advance()
	check(board.view(1)["state"] == "blocked" and actors.actor_view(worker)["pixel"] == before and stock.snapshot() == initial,"invalidate old route")
	check(survival.set_shelter_gate(site,gate,true),"reopen route")
	for _i in range(12):
		board.advance()
		if board.view(1)["state"] == "walking":
			break
	check(board.view(1)["state"] == "walking" and actors.set_threat(worker,true),"threat during detour")
	before = actors.actor_view(worker)["pixel"]
	board.advance()
	check(board.view(1)["state"] == "threat" and actors.actor_view(worker)["pixel"] == before and stock.snapshot() == initial,"suspend route on threat")
	check(actors.set_threat(worker,false),"clear threat during detour")
	var detour := false
	for _i in range(48):
		board.advance()
		var after: Vector2i = actors.actor_view(worker)["pixel"]
		var delta := after-before
		check(absi(delta.x)+absi(delta.y) <= 8 and site.can_step(before,delta,0),"one legal step")
		if after.y >= 128 and after.x < 384:
			detour = true
		if board.view(1)["state"] == "done":
			break
		check(stock.snapshot() == initial and not farm.has_plot(A),"no cost during navigation")
		before = after
	check(detour and farm.has_plot(A) and stock.stock_view(1)["counts"].is_empty(),"detour and exact cost")
	check(board.view(1)["state"] == "done" and actors.actor_view(1)["pixel"] == Vector2i(336,144),"owner unchanged")

func community_cancel_route() -> void:
	var world := fixture(14,true)
	var actors: RefCounted = world["registry"]
	var survival: RefCounted = world["survival"]
	var stock: RefCounted = world["maintenance"]
	var farm: RefCounted = world["agriculture"]
	var board: RefCounted = farm.planting_orders()
	var worker: int = actors.spawn_at(Vector2i(408,80))
	check(board.enroll(1,worker) and not board.assign(1,1,worker,A,"seed").is_empty(),"cancel route setup")
	check(survival.transfer_base_stock(1,"seed",1,true) and survival.transfer_base_stock(1,"water",1,true),"cancel route stock")
	var initial: Dictionary = stock.snapshot()
	board.advance()
	check(board.view(1)["state"] == "walking" and board.cancel(1),"cancel in flight")
	var stopped: Vector2i = actors.actor_view(worker)["pixel"]
	for _i in range(8):
		board.advance()
	check(actors.actor_view(worker)["pixel"] == stopped and stock.snapshot() == initial and not farm.has_plot(A),"cancelled route cannot act")
	check(not board.assign(2,1,worker,A,"seed").is_empty(),"reassign after cancellation")
	check(actors.move_step(worker,Vector2i(8,0)) and actors.move_step(worker,Vector2i(8,0)),"external move outside claim")
	board.advance()
	check(board.view(2)["state"] == "outside" and stock.snapshot() == initial,"no route outside claim")
	check(actors.move_step(worker,Vector2i(-8,0)),"reenter claim")
	for _i in range(12):
		board.advance()
	check(board.view(2)["state"] == "done" and farm.has_plot(A) and stock.stock_view(1)["counts"].is_empty(),"resume from actual position")

func community_capture(world: Dictionary) -> Dictionary:
	return Community.capture(world["simulation"],world["survival"],world["site"],world["bases"],world["maintenance"],world["power"],world["agriculture"],world["player"])

func community_disk() -> void:
	var world := fixture(14,true)
	var actors: RefCounted = world["registry"]
	var worker: int = actors.spawn_at(Vector2i(408,80))
	var survival: RefCounted = world["survival"]
	check(survival.transfer_base_stock(1,"seed",2,true) and survival.transfer_base_stock(1,"water",1,true),"migration materials")
	var legacy := capture(world)
	var directory := ProjectSettings.globalize_path("user://oz-c01c-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old = Store.new(directory,Codec)
	var store = Store.new(directory,CommunityCodec)
	check(old.save(legacy).get("generation") == 1 and store.load_latest().get("state") == legacy,"schema 16 read unchanged")
	var original := FileAccess.get_file_as_bytes(directory.path_join("outbreak-00000001.ozsave"))
	var migrated := Community.restore(legacy)
	check(not migrated.is_empty() and not migrated["agriculture"].planting_orders().has_data(),"migration creates no orders")
	var board: RefCounted = world["agriculture"].planting_orders()
	check(board.enroll(1,worker) and not board.assign(1,1,worker,A,"seed").is_empty(),"pending assignment")
	board.advance()
	check(board.view(1)["state"] == "walking" and capture(world).is_empty(),"legacy capture cannot drop orders")
	var walking := community_capture(world)
	check(not walking.is_empty() and store.save(walking).get("generation") == 2,"save walking")
	if walking.is_empty():
		return
	var record := CommunityCodec.encode(walking,2)
	check(CommunityCodec.decode(record,3)["status"] == "corrupt","generation mismatch")
	check(CommunityCodec.decode(record.slice(0,record.size()-1),2)["status"] == "corrupt","truncated")
	var future := record.slice(0,record.size()-CommunityCodec.DIGEST_SIZE)
	future.encode_s32(4,18)
	future.append_array(Legacy.digest(future))
	check(CommunityCodec.decode(future,2)["status"] == "incompatible","future schema cannot trigger silent recovery")
	var offset := CommunityCodec.HEADER_SIZE+record.decode_s32(12)+CommunityCodec.MEMBER_SIZE
	for field in [12,16,20,offset,offset+4,offset+8,offset+12,offset+16,offset+20,offset+24]:
		var damaged := record.slice(0,record.size()-CommunityCodec.DIGEST_SIZE)
		damaged.encode_s32(field,2147483647)
		damaged.append_array(Legacy.digest(damaged))
		check(CommunityCodec.decode(damaged,2)["status"] == "corrupt","invalid bounded field %d" % field)
	for variant in range(7):
		var invalid := walking.duplicate(true)
		var data: Dictionary = invalid["community"]
		match variant:
			0: data["members"].clear()
			1: data["members"].append(data["members"][0].duplicate())
			2: data["orders"][0]["worker"] = 1
			3: data["orders"][0]["cell"] = Vector3i(10,3,1)
			4: data["orders"][0]["route"] = [Vector2i.ZERO]
			5: data["orders"][0]["id"] = 1.0
			6:
				var repeated: Dictionary = data["orders"][0].duplicate()
				repeated["id"] = 2
				data["orders"].append(repeated)
		check(Community.restore(invalid).is_empty() and CommunityCodec.encode(invalid,2).is_empty(),"invalid community %d" % variant)
	check(community_capture(world) == walking,"malformed restores never touch original")
	var restored := Community.restore(store.load_latest().get("state",{}))
	check(not restored.is_empty() and community_capture(restored) == walking,"exact walking checkpoint")
	if restored.is_empty():
		return
	var resumed: RefCounted = restored["agriculture"].planting_orders()
	for i in range(12):
		board.advance()
		resumed.advance()
	var done := community_capture(restored)
	check(not done.is_empty() and done == community_capture(world) and resumed.view(1)["state"] == "done","equivalent with and without load")
	check(restored["maintenance"].stock_view(1)["counts"] == {"seed":1},"one payment after load")
	check(store.save(done).get("generation") == 3,"append completed generation")
	var loaded := Community.restore(store.load_latest().get("state",{}))
	check(not loaded.is_empty(),"restore done")
	if loaded.is_empty():
		return
	var replay: RefCounted = loaded["agriculture"].planting_orders()
	check(replay.assign(1,1,worker,A,"seed").get("state") == "done" and replay.assign(1,1,worker,B,"seed").is_empty(),"replay ledger")
	replay.advance()
	check(community_capture(loaded) == done,"no duplicate charge or growth")
	check(not replay.assign(2,1,worker,B,"seed").is_empty(),"next id restored")
	for i in range(12):
		replay.advance()
	var waiting := community_capture(loaded)
	check(replay.view(2)["state"] == "materials" and store.save(waiting).get("generation") == 4,"save waiting")
	var replenished := Community.restore(store.load_latest()["state"])
	var pending: RefCounted = replenished["agriculture"].planting_orders()
	check(replenished["survival"].transfer_base_stock(1,"water",1,true),"refill after reload")
	pending.advance()
	check(pending.view(2)["state"] == "done" and replenished["maintenance"].stock_view(1)["counts"].is_empty(),"second order paid once")
	check(old.save(legacy).get("status") in ["incompatible","limit"] and FileAccess.get_file_as_bytes(directory.path_join("outbreak-00000001.ozsave")) == original,"no downgrade or mutation")
	var broken := FileAccess.open(directory.path_join("outbreak-00000004.ozsave"),FileAccess.WRITE)
	broken.store_8(1)
	broken.close()
	var recovered: Dictionary = store.load_latest()
	check(recovered.get("recovered",false) and recovered.get("state") == done,"truncated record falls back to complete world")
	var dir := DirAccess.open(directory)
	for filename in dir.get_files():
		dir.remove(filename)
	DirAccess.remove_absolute(directory)

func _initialize() -> void:
	community_disk()
	community_cancel_route()
	community_gate_route()
	community_orders()
	community_player_race()
	var start_usec: int = Time.get_ticks_usec()
	var world: Dictionary = fixture(14)
	check(install_all(world),"all systems installed in same base")
	check(settle_slot(world),"first real midnight")
	var farm: RefCounted = world["agriculture"]
	var survival: RefCounted = world["survival"]
	var upkeep: RefCounted = world["maintenance"]
	check(world["clock"].day_index() == 15 and farm.collector_view(1)["reserve"] == 0 and farm.plot_view(A)["growth"] == 0 and world["power"].grid_view(1)["charge"] == 0,"no retroactive generation, rain or crop growth")
	check(settle_slots(world,6),"first complete day with all domains")
	check(world["clock"].day_index() == 16 and farm.collector_view(1)["reserve"] == 4 and farm.plot_view(A)["growth"] == 1 and farm.plot_view(B)["growth"] == 1 and farm.plot_view(C)["growth"] == 1,"real rain and three crop varieties")
	check(survival.water_crop(1,A) and farm.collector_view(1)["reserve"] == 3 and farm.plot_view(A)["moisture"] == 4,"irrigation shares reservoir, no potable cost")
	check(survival.operate_water_treatment(1) and farm.collector_view(1)["reserve"] == 1 and upkeep.stock_view(1)["counts"] == {"wood":3},"treatment consumes shared raw water and stock fuel")
	check(not survival.operate_water_treatment(1),"early treatment denied")
	check(settle_slot(world) and farm.treatment_status(1) == "pronto","treatment finishes on real four-hour boundary")
	check(survival.operate_water_treatment(1) and upkeep.stock_view(1)["counts"] == {"wood":3,"water":1},"potable credit in bounded stock")
	var thirst: int = survival.status_view()["needs"]["thirst"]
	check(survival.transfer_base_stock(1,"water",1,false) and survival.consume("water") and survival.status_view()["needs"]["thirst"] < thirst,"treated water consumed through ordinary survival")
	check(settle_slots(world,5),"finish second complete day")
	check(world["clock"].day_index() == 17 and farm.collector_view(1)["reserve"] == 2 and farm.plot_view(A)["growth"] == 2,"day-two crop and reserve ledger")
	check(settle_slots(world,6),"finish third complete day")
	check(world["clock"].day_index() == 18 and farm.collector_view(1)["reserve"] == 6 and farm.plot_view(A)["growth"] == 3 and farm.plot_view(B)["growth"] == 3 and farm.plot_view(C)["growth"] == 3,"real maturity and reserve after three full days")
	check(survival.harvest_crop(1,A) and not survival.harvest_crop(1,A) and not survival.harvest_crop(1,B),"harvest only mature generic crop")
	check(upkeep.stock_view(1)["counts"] == {"wood":3,"food_fresh":3,"seed":2},"actual harvest yields native food and seed")
	check(survival.preserve_food(1,"food_fresh") and upkeep.stock_view(1)["counts"] == {"wood":2,"food_fresh":1,"food_dried":1,"seed":2},"preservation consumes native produce and shared wood")
	check(survival.operate_water_treatment(1) and farm.collector_view(1)["reserve"] == 4 and upkeep.stock_view(1)["counts"]["wood"] == 1,"second batch coexists with preserved and fresh food")
	var rich: Dictionary = capture(world)
	check(not rich.is_empty(),"full mixed checkpoint")
	if rich.is_empty():
		quit(1)
		return
	var directory := ProjectSettings.globalize_path("user://oz-autonomy-integration-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	var store = Store.new(directory,Codec)
	check(store.save(rich).get("generation") == 1 and store.load_latest().get("state") == rich,"F5 exact mixed schema 16 generation")
	var restored: Dictionary = Checkpoint.restore(store.load_latest().get("state",{}))
	check(not restored.is_empty() and capture(restored) == rich,"F9 all authorities exact")
	if restored.is_empty():
		quit(1)
		return
	world = restored
	farm = world["agriculture"]
	survival = world["survival"]
	upkeep = world["maintenance"]
	check(farm.treatment_status(1) == "tratando" and farm.collector_view(1)["reserve"] == 4 and upkeep.stock_view(1)["resident"].is_empty(),"pending batch and new produce not retroactively cool")
	check(settle_slot(world),"day18 00–04")
	check(farm.treatment_status(1) == "pronto" and survival.operate_water_treatment(1) and upkeep.stock_view(1)["counts"]["water"] == 1,"restored treatment completes once")
	check(Foods.remaining_hours(upkeep.stock_view(1)["freshness"],"food_fresh") == 92,"first full slot warm")
	check(settle_slot(world),"day18 04–08")
	check(Foods.remaining_hours(upkeep.stock_view(1)["freshness"],"food_fresh") == 88,"outage causes full ageing")
	check(settle_slot(world),"day18 08–12")
	check(world["power"].grid_view(1)["cold_served"] and not world["power"].grid_view(1)["served"],"limited solar prioritizes refrigeration")
	check(Foods.remaining_hours(upkeep.stock_view(1)["freshness"],"food_fresh") == 86 and Foods.remaining_hours(upkeep.stock_view(1)["freshness"],"food_dried") == 468,"cold slows fresh only; dried ages normally")
	check(survival.transfer_base_stock(1,"food_fresh",1,false) and Foods.remaining_hours(survival.status_view()["pack"]["freshness"],"food_fresh") == 86,"transfer preserves exact thermal life")
	var hunger: int = survival.status_view()["needs"]["hunger"]
	check(survival.eat_next_food() and survival.status_view()["needs"]["hunger"] < hunger and not survival.status_view()["pack"]["counts"].has("food_fresh"),"eating selects actual harvested food")
	check(upkeep.stock_view(1)["counts"] == {"wood":1,"food_dried":1,"water":1,"seed":2} and upkeep.stock_view(2)["counts"] == {"seed_corn":1} and farm.collector_view(1)["reserve"] == 4 and farm.treatment_status(1) == "livre","final conserved food, water, fuel and isolated second base")
	check(powered_slots > 0 and unpowered_slots > 0 and total_ticks == 21*Power.SLOT_TICKS+1,"both service and outage, full real elapsed ticks")
	var after: Dictionary = capture(world)
	check(not after.is_empty() and store.save(after).get("generation") == 2 and store.load_latest().get("state") == after,"append full integrated generation")
	var dir := DirAccess.open(directory)
	if dir != null:
		for filename in dir.get_files():
			dir.remove(filename)
		DirAccess.remove_absolute(directory)
	print("OZ_AUTONOMY_EVIDENCE: ticks=%d, powered_slots=%d, unpowered_slots=%d, elapsed_ms=%d" % [total_ticks,powered_slots,unpowered_slots,(Time.get_ticks_usec()-start_usec)/1000])
	print("OZ_SHELTER_AUTONOMY_INTEGRATION_TESTS: %d checks, %d failures" % [checks,failures])
	if failures == 0:
		print("OZ_SHELTER_AUTONOMY_INTEGRATION_PASS")
	quit(0 if failures == 0 else 1)
