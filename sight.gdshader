shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 feet;
uniform vec2 facing;
uniform float edge;
uniform float nearby;
uniform float sight_range;
uniform vec4 houses[8]; // Ground centre and local X direction of each training house.
uniform vec4 smokes[8]; // Ground centre, active radius, enabled.
uniform vec2 half_size;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Check the sight segment against a rotated wall footprint. The three possible
// separating axes are the two wall normals and the normal to the sight line.
float house_shadow(vec2 point, vec2 direction, vec4 house) {
	vec2 axis = house.zw;
	mat2 basis = mat2(axis, vec2(-axis.y, axis.x));
	vec2 from = (feet - house.xy) * basis;
	vec2 to = (point - house.xy) * basis;
	// Keep the house itself, including the overhanging roof, readable.
	if (all(lessThan(abs(to), half_size + 0.30))) {
		return 0.0;
	}
	vec2 gap = max(min(from, to), -max(from, to)) - half_size;
	vec2 normal = vec2(-direction.y, direction.x) * basis;
	float side = abs(dot(from, normal)) - dot(half_size, abs(normal));
	return 1.0 - smoothstep(-0.09, 0.09, max(max(gap.x, gap.y), side));
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec2 point = world.xz / world.w;
	vec2 offset = point - feet;
	float d = length(offset);
	vec2 direction = offset / max(d, 0.001);
	float front = smoothstep(edge - 0.024, edge + 0.024, dot(direction, facing));
	float local = 1.0 - smoothstep(nearby - 0.30, nearby + 0.30, d);
	float light = max(front, local) * (1.0 - smoothstep(sight_range, sight_range + 2.0, d));
	for (int i = 0; i < houses.length(); i++) {
		light = min(light, 1.0 - house_shadow(point, direction, houses[i]));
	}
	for (int i = 0; i < smokes.length(); i++) {
		vec4 smoke = smokes[i];
		if (smoke.w == 0.0) {
			break;
		}
		// A ray leaving the cloud casts a shadow beyond its far rim.
		vec2 center = smoke.xy - feet;
		float along = max(0.0, dot(center, direction));
		float gap = length(center - direction * along) - smoke.z;
		float beyond = smoothstep(smoke.z, smoke.z + 0.5, distance(point, smoke.xy));
		if (d > along) {
			light *= 1.0 - beyond * (1.0 - smoothstep(-0.3, 0.3, gap));
		}
	}
	float roof = smoothstep(1.8, 2.8, world.y / world.w);
	ALBEDO = vec3(0.06, 0.075, 0.09);
	ALPHA = (1.0 - light) * 0.62 * (1.0 - roof * 0.85);
}
