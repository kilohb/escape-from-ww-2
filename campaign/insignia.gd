extends RefCounted

## Shared 32-unit drawing for the chart, field flags and boat ensigns.
## Screen coordinates, with the hammer handle pointing down and right.
const RED := Color("c82620")
const GOLD := Color("ffda54")
const CLOTH := {"axis": Color("535d59"), "allies": Color("28548c"), "comintern": RED}
const SICKLE := [
	Vector2(-2,-15), Vector2(3,-13.6), Vector2(7.7,-10.6), Vector2(11.2,-6.5),
	Vector2(13.1,-1.9), Vector2(13.2,2.2), Vector2(12,6.1), Vector2(9.4,9.3),
	Vector2(6.1,11.5), Vector2(2.3,12.6), Vector2(-1.5,12.5), Vector2(-5,11.1),
	Vector2(-7.8,8.9), Vector2(-12.3,14), Vector2(-14.9,11.4), Vector2(-9.7,6.6),
	Vector2(-11.6,3.4), Vector2(-9.1,1.5), Vector2(-6.8,4.2), Vector2(-3.8,6.2),
	Vector2(-0.1,7.2), Vector2(3.2,6.9), Vector2(6.2,5.2), Vector2(8.1,2.4),
	Vector2(8.8,-1.1), Vector2(8.2,-4.6), Vector2(6.2,-8.2), Vector2(2.8,-11.7),
]
const HAMMER := [
	Vector2(-14,-5), Vector2(-6.5,-12.5), Vector2(0.5,-11.5),
	Vector2(-4.7,-6.3), Vector2(14.6,11.4), Vector2(11.3,14.7),
	Vector2(-7.5,-3.5), Vector2(-10,-1),
]
