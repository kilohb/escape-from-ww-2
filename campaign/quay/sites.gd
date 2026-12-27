extends RefCounted

# Attack from the west, defend from the east. Routes meet at the same
# mid junction, but the long lanes never have to pass through it.
const CENTRES := [Vector3(14,0,-23.25),Vector3(19.7,0,16.7)]
const NAMES := ["A  軍港", "B  水閘"]
const INK := [Color("ffd079"),Color("75e9eb")]
const ROUTES := [
	[
		[Vector3(-29.8,0,-17.6),Vector3(-25,0,-26.7),Vector3(-11.3,0,-25.1),Vector3(-4,0,-20.2),
			Vector3(2.8,0,-22.5),Vector3(5.1,0,-24.5),Vector3(10.4,0,-25.85)],
		[Vector3(-20,0,-2.2),Vector3(-5.8,0,-2.5),Vector3(2.8,0,-3.5),
			Vector3(8.1,0,-8.2),Vector3(7.9,0,-17.4),Vector3(12.2,0,-18.65)]
	],[
		[Vector3(-34.7,0,14.9),Vector3(-29,0,21.6),Vector3(-22.7,0,18),Vector3(-16,0,16.75),Vector3(-2,0,16.7),
			Vector3(7.7,0,16.65),Vector3(15.8,0,16.8)],
		[Vector3(-19,0,4.6),Vector3(-5.4,0,3.9),Vector3(3.4,0,4.3),
			Vector3(5.5,0,10.9),Vector3(13,0,11.8),Vector3(17.9,0,12.6)]
	]
]
# Cross-connections join the fish market to the canal gate and the
# defending garrison to both yards without crossing the main street fight.
const LINKS := [
	[Vector3(-11.3,0,-25.1),Vector3(-11.6,0,-8.8),Vector3(-6.5,0,-2.6),
		Vector3(-5.6,0,3.8),Vector3(0,0,10.3),Vector3(0,0,16.6)],
	[CENTRES[0],Vector3(22.9,0,-16.5),Vector3(30.3,0,-6.5),
		Vector3(30.7,0,0.0),Vector3(26.6,0,7.4),CENTRES[1]]
]
# Commander covers the inner crossroads. Pairs watch the dock and sluice.
const POSTS := [Vector3(16,0,-1.2),Vector3(15.9,0,-24.9),Vector3(13,0,-21.2),
	Vector3(21.4,0,15.2),Vector3(20,0,19.35)]
