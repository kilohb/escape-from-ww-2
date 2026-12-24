shader_type canvas_item;
render_mode unshaded;

// Convert the tilted orthographic view to a horizontal slice at the player's feet.
uniform vec2 feet;
uniform vec2 metres;
uniform vec2 facing;
uniform float reach;
uniform float edge;
uniform float nearby;

void fragment() {
	vec2 offset = (UV - feet) * metres;
	float d = length(offset);
	float angle = dot(offset / max(d, 0.001), facing);
	float front = smoothstep(edge - 0.08, edge + 0.025, angle);
	float field = front * (1.0 - smoothstep(reach - 0.4, reach + 1.15, d));
	float local = 1.0 - smoothstep(nearby - 0.5, nearby + 0.5, d);
	float shade = 1.0 - max(field, local);
	COLOR = vec4(0.025, 0.075, 0.092, shade * 0.46);
}
