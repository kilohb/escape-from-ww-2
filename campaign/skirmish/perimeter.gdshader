shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color;

// World-length dashes with a thin contrast edge at both zoom levels.
void fragment() {
	float edge = abs(UV.y) / max(fwidth(UV.y), 0.00001);
	float gap = abs(fract(UV.x + 0.5) - 0.5);
	float stroke = 1.0 - smoothstep(0.76, 1.38, edge);
	ALBEDO = mix(vec3(0.024, 0.029, 0.024), tint.rgb, stroke);
	ALPHA = (0.42 + 0.45 * stroke) * (1.0 - smoothstep(1.52, 2.16, edge))
			* (1.0 - smoothstep(0.29, 0.34, gap));
}
