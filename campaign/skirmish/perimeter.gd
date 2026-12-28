extends MeshInstance3D

# One strip per zone. Sample the two sides of each stroke independently
# so the line follows a trench lip even where the ground slopes sideways.
const COLORS := [Color("b3edda"), Color("ffbda3"), Color("f9e4ad")]
const HALF := 0.56
var _state := -1


func build(ground, bounds: Rect2) -> void:
	var strip := ImmediateMesh.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://campaign/skirmish/perimeter.gdshader")
	var corners := [bounds.position,Vector2(bounds.end.x,bounds.position.y),
			bounds.end,Vector2(bounds.position.x,bounds.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%4]
		var normal := a.direction_to(b).orthogonal()
		var steps := ceili(a.distance_to(b)*2.0)
		var dashes := roundf(a.distance_to(b)/4.5)
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in steps+1:
			var t := float(j)/steps
			for side: float in [-HALF,HALF]:
				var p := a.lerp(b,t)+normal*side
				var y := maxf(0.04,ground.height_at(p))
				strip.surface_set_uv(Vector2(t*dashes,side))
				strip.surface_add_vertex(Vector3(p.x,y+0.105,p.y))
		strip.surface_end()
	mesh = strip
	material_override = paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	refresh(1,[0,0])


func refresh(owner_side: int, inside: Array) -> void:
	var state := 2 if owner_side==1 and inside[0]>0 and inside[1]>0 else owner_side
	if state!=_state:
		_state = state
		material_override.set_shader_parameter("tint",COLORS[state])
