shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount;
uniform vec2 aim_uv;

void fragment() {
	// Work in screen pixels, so the glass stays circular on wide displays.
	vec2 p = (SCREEN_UV - 0.5) / SCREEN_PIXEL_SIZE;
	float radius = (0.42 + 0.06 * (1.0 - amount)) / max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y);
	float r = length(p) / radius;
	float rim = smoothstep(0.992, 1.006, r);
	float outside = rim * amount;
	vec3 view = textureLod(scene, SCREEN_UV, outside * clamp(log2(radius * 0.016), 1.7, 3.8)).rgb;
	view *= mix(vec3(1.0), vec3(0.48, 0.51, 0.48), outside);
	view *= 1.0 - amount * 0.55 * smoothstep(0.71, 1.0, r) * (1.0 - rim);

	// Thin bevel and an etched reticle with an open centre.
	float feather = 1.0 / radius;
	float ring = 1.0 - smoothstep(0.012, 0.012 + feather, abs(r - 1.009));
	vec3 edge_ink = mix(vec3(0.045, 0.056, 0.051), vec3(0.31, 0.335, 0.29),
		1.0 - smoothstep(0.001, 0.001 + feather, abs(r - 1.017)));
	view = mix(view, edge_ink, amount * ring);
	// During the raise the shot follows the sliding dot, not the lens centre.
	vec2 aim = (SCREEN_UV - aim_uv) / SCREEN_PIXEL_SIZE;
	vec2 a = abs(aim);
	float cross_dist = min(a.x, a.y);
	float along = max(a.x, a.y);
	float thick = aim.y < -a.x ? 0.0 : smoothstep(0.42, 0.49, along / radius);
	float line = 1.0 - smoothstep(0.18, 1.18, cross_dist - thick * radius * 0.005);
	float gap = radius * 0.082;
	float tick = round(along / gap);
	float mark = 1.0 - smoothstep(0.16, 1.1, abs(along - tick * gap));
	mark *= 1.0 - smoothstep(0.0, 1.0, cross_dist - gap * (0.19 - 0.09 * mod(tick, 2.0)));
	float ink = max(line, mark * step(tick, 4.0)) * (1.0 - rim) * smoothstep(3.4, 4.5, along);
	view = mix(view, vec3(0.044, 0.048, 0.037), smoothstep(0.78, 1.0, amount) * ink);
	view = mix(view, vec3(1.0, 0.79, 0.37), amount * (1.0 - smoothstep(0.8, 1.8, length(aim))));
	COLOR = vec4(view, 1.0);
}
