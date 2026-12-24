shader_type canvas_item;
render_mode unshaded;

// Convert the tilted orthographic view to a horizontal slice at the player's feet.
uniform vec2 feet;
uniform vec2 metres;
uniform vec2 facing;
uniform float edge;

void fragment() {
	vec2 offset = (UV - feet) * metres;
	float d = length(offset);
	float angle = dot(offset / max(d, 0.001), facing);
	float front = smoothstep(edge - 0.024, edge + 0.024, angle);
	COLOR = vec4(0.025, 0.075, 0.092, (1.0 - front) * 0.54);
}
