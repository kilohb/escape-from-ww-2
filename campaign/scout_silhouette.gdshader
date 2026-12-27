shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Only the scout receives this pass. Compare in view metres so zoom and
// orthographic near/far changes do not alter the occlusion threshold.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

void fragment() {
	float raw = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 front = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = front.z / front.w - VERTEX.z;
	if (gap < 1.45) { discard; }
	float rim = 1.0 - abs(dot(VIEW, NORMAL));
	ALBEDO = mix(vec3(0.018, 0.48, 0.35), vec3(0.47, 1.0, 0.87), rim);
	ALPHA = 0.88;
}
