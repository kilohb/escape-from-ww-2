shader_type spatial;
render_mode cull_back;

// Alpha distinguishes soil, cobbles, hardstand and enclosed floors.
uniform bool ash;
uniform bool snow;
varying vec2 world;
varying vec2 edge;
varying vec2 lane;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float mottling(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.0),u.x),u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	edge = VERTEX.xz * 2.0;
	vec2 offset = world - MODEL_MATRIX[3].xz;
	lane = length(MODEL_MATRIX[0].xyz) > length(MODEL_MATRIX[2].xyz) ? offset.yx : offset;
}

void fragment() {
	float grain = mottling(world*6.23);
	float dirt = mottling(world*0.73)*0.61+mottling(world*2.22)*0.39;
	float aa = max(0.015, length(fwidth(world)) * 0.5);
	float detail = 1.0 - smoothstep(0.055, 0.48, aa);
	float value = 0.96 + (grain - 0.5) * 0.19 * detail;
	float rim = max(abs(edge.x), abs(edge.y));
	vec3 surface = COLOR.rgb;
	float wet = 0.0;
	surface *= 0.62 + 0.57*dirt + 0.11*grain;
	if (COLOR.a < 0.94) {
		float wash = sin(world.x * 0.66 + world.y * 0.17) * cos(world.y * 0.49);
		if (rim + 0.11 * dot(edge, edge) > 0.97 + dirt * 0.11 + grain * 0.06 + wash * 0.09) {
			discard;
		}
		// The wheelbase is in metres, independent of the yard's size.
		float line = lane.x - sin(lane.y * 0.18) * 1.6;
		float wheel = min(abs(abs(line) - 0.95), abs(abs(lane.x + 0.37 * lane.y - 4.25) - 1.03));
		float ruts = 1.0 - smoothstep(0.09, 0.21 + aa, wheel + 0.1 * (grain - 0.5));
		wet = max(ruts * (0.7 + grain * 0.27), smoothstep(0.64, 1.27, wash*0.47+0.93*dirt+0.19*grain));
		vec3 mud = snow ? vec3(0.14, 0.119, 0.105) : vec3(0.083, 0.049, 0.029);
		surface = mix(surface, ash ? vec3(0.014, 0.012, 0.011) : mud, wet);
		value *= 0.77 + dirt * 0.32 + wash * 0.13;
	}
	if (ash) {
		// Broken tarmac with irregular fracture lines, no tiled street grid.
		vec2 slab = world * mat2(vec2(0.39, 0.09), vec2(-0.14, 0.49));
		slab += vec2(sin(world.y * 1.35), cos(world.x * 1.18)) * 0.14 + grain * 0.033;
		float fault = min(abs(fract(slab.x) - 0.5), abs(fract(slab.y + slab.x * 0.31) - 0.5));
		float crack = (1.0 - smoothstep(0.004, 0.012 + aa * 0.4, fault)) * step(0.54, dirt);
		value *= 0.77 + hash(floor(slab)) * 0.49 - crack * 0.74 * detail;
	} else if (COLOR.a >= 0.33) {
		bool cobble = COLOR.a < 0.67;
		vec2 size = cobble ? vec2(0.77, 0.43) : vec2(3.8, 3.2);
		vec2 cell = world / size;
		if (cobble) {
			cell.x += mod(floor(cell.y), 2.0) * 0.5;
		}
		vec2 dist = (0.5 - abs(fract(cell) - 0.5)) * size;
		float line = 1.0 - smoothstep(0.01, 0.033 + aa, min(dist.x, dist.y));
		value *= 0.88 + hash(floor(cell)) * 0.21 - line * 0.38 * min(1.0, 0.043 / aa) * detail;
		value *= 1.0 - 0.14 * smoothstep(0.92, 1.0, rim);
	}
	value *= 1.0 + cos(world.x * 0.19 + sin(world.y * 0.42)) * sin(world.y * 0.23) * 0.081;
	ALBEDO = surface * value;
	ROUGHNESS = 0.97 - wet * 0.39;
}
