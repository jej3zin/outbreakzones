extends RefCounted
## DEV shelter/rest policy. A static roof is cover, not a sealed or
## fortified building. Ground-floor only; no beds or invented sleep credit.
const P = preload("res://survival/physiology.gd")
const Needs = preload("res://survival/npc_needs.gd")
const Terrain = preload("res://world/terrain.gd")
const Layout = preload("res://world/building_layout.gd")
const Movement = preload("res://outbreak/civilian_movement.gd")
const Route = preload("res://shelter/ration_route.gd")
const REST_START: int = P.LIMIT*35/100
const REST_END: int = P.LIMIT*75/100
const WAYPOINT_REACH: int = 8

static func wants_rest(values: Vector4i,continuing: bool) -> bool:
	# Food and water at the established critical limit interrupt sleep.
	return values.x < Needs.RATION_TRIGGER and values.y < Needs.RATION_TRIGGER and (values.z < REST_END if continuing else values.z <= REST_START)

static func covered(pixel: Vector2i,floor: int) -> bool:
	if floor != 0 or not Movement.walkable(pixel,floor):
		return false
	var descriptor := Layout.descriptor(Terrain.chunk_at(Vector2(pixel)))
	if descriptor.is_empty():
		return false
	var p: Vector2i = pixel-Vector2i(descriptor["origin"])
	# Stay inside the roof envelope and away from the open door threshold.
	return Layout.inside(Vector2(p)) and p.y <= Layout.SIZE.y-Layout.WALL-12

static func _allowed(point: Vector2i,base: int,bases: RefCounted,limit: Rect2i) -> bool:
	var owner: int = bases.base_at(Route.cell(point))
	return limit.has_point(point) and (owner == 0 or owner == base)

## Known deterministic local building: no stairs, no global search.
## Use an exterior side/door approach before entering its roof envelope.
static func cover_target(site: RefCounted,bases: RefCounted,base: int,territory: Rect2i,pixel: Vector2i,threat: bool,margin: int = Route.FORAGE_MARGIN) -> Dictionary:
	var building := Layout.descriptor(Terrain.chunk_at(Vector2(pixel)))
	if building.is_empty():
		return {}
	var b: Vector2i = building["origin"]
	var limit := Route.bounds_pixels(territory).grow(margin)
	var interior := b+Vector2i(96,48 if threat else 112)
	if not _allowed(interior,base,bases,limit) or not covered(interior,0) or site.blocked_at(interior,0):
		return {}
	if Layout.inside(Vector2(pixel-b)):
		return {"pixel":interior}
	var door := b+Vector2i((Layout.DOOR_LEFT+Layout.DOOR_RIGHT)/2,Layout.SIZE.y)
	var approach := door+Vector2i(0,16)
	var left := b.x-16
	var right := b.x+Layout.SIZE.x+16
	var target: Vector2i
	# Walk in through the known door corridor instead of treating the
	# building's north wall as an entrance.
	if absi(pixel.x-door.x) <= 12 and pixel.y >= door.y-12 and pixel.y <= approach.y+12:
		target = interior
	elif pixel.y < approach.y-WAYPOINT_REACH:
		if pixel.x > left+WAYPOINT_REACH and pixel.x < right-WAYPOINT_REACH:
			var side := left if absi(pixel.x-left) <= absi(pixel.x-right) else right
			target = Vector2i(side,pixel.y)
		else:
			target = Vector2i(pixel.x,approach.y)
	else:
		target = approach
	if not _allowed(target,base,bases,limit) or not Movement.walkable(target,0) or site.blocked_at(target,0):
		return {}
	return {"pixel":target}
