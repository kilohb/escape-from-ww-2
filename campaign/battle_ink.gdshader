shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// Orthographic depth is linear. Measure the nearer side of each silhouette
// in metres so level roads, seams between triangles and snow stay clean.
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 px = 1.0/VIEWPORT_SIZE;
	vec3 tint = textureLod(scene,SCREEN_UV,0.0).rgb;
	float d = textureLod(depth,SCREEN_UV,0.0).r;
	float x1 = textureLod(depth,SCREEN_UV+vec2(px.x,0.0),0.0).r;
	float x2 = textureLod(depth,SCREEN_UV-vec2(px.x,0.0),0.0).r;
	float y1 = textureLod(depth,SCREEN_UV+vec2(0.0,px.y),0.0).r;
	float y2 = textureLod(depth,SCREEN_UV-vec2(0.0,px.y),0.0).r;
	float step_m = abs(INV_PROJECTION_MATRIX[2][2]);
	float width = abs(INV_PROJECTION_MATRIX[0][0])*2.0;
	float lip = (d-min(min(x1,x2),min(y1,y2)))*step_m;
	float edge = smoothstep(0.14,0.8,lip)*(1.0-smoothstep(58.0,194.0,width));
	vec2 uv = SCREEN_UV-0.5;
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00584))));
	ALBEDO = tint * (1.0 - 0.43*edge) * (1.0-0.53*dot(uv,uv)) * (0.96+0.08*grain);
}
