extends SceneTree
const P = preload("res://survival/physiology.gd")
const L: int = P.LIMIT
var checks: int = 0
var failures: int = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+label)

func _initialize() -> void:
	for h in [0,1,L/2,L-1,L]:
		for t in [0,L/2,L]:
			for e in [0,L/2,L]:
				for s in [0,L/2,L]:
					for n in [0,1,6,L]:
						for a in range(4):
							var expected: Vector4i
							if a == 3:
								expected = Vector4i(mini(L,h+n),mini(L,t+2*n),mini(L,e+4*n),mini(L,s+20*n))
							else:
								var rate: int = [20,4,-30][a]
								expected = Vector4i(mini(L,h+n*(1+a)),mini(L,t+n*(2+a)),maxi(0,e-n*(1+a)),clampi(s+n*rate,0,L))
							check(P.advance(h,t,e,s,n,a)==expected,"legacy equivalence")
	var invalid := Vector4i(-1,-1,-1,-1)
	check(P.advance(0,0,L,L,-1,0)==invalid,"negative ticks")
	check(P.advance(0,0,L,L,L+1,0)==invalid,"excess ticks")
	check(P.advance(0,0,L,L,1,4)==invalid,"invalid activity")
	check(P.advance(-1,0,L,L,1,0)==invalid,"invalid hunger")
	check(P.advance(0,0,L+1,L,1,0)==invalid,"invalid energy")
	print("Physiology: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
