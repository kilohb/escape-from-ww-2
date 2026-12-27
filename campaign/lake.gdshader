shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_always;

// Only the Norwegian lake samples the scene. No second camera or reflection pass.
uniform sampler2D bathymetry : filter_linear, repeat_disable;
uniform sampler2D scenery : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D z_buffer : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 body;
uniform vec4 contacts[14]; // world xz, seconds since contact, impulse
uniform bool ripples;
varying vec2 point;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x+h.y)*h.z);
}

// Return the value and its gradient. Unlike screen derivatives this stays
// smooth along the subpixel edges of the displaced water triangles.
vec3 field(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 w = f*f*(3.-2.*f);
	float a = hash(i), b = hash(i+vec2(1.,0.)), c = hash(i+vec2(0.,1.)), d = hash(i+1.);
	float value = mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
	vec2 slope = 6.*f*(1.-f)*vec2(mix(b-a,d-c,w.y),mix(c-a,d-b,w.x));
	return vec3(value,slope);
}

float noise(vec2 p) {
	return field(p).x;
}

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	// Long low waves displace the waterline, not the banks or the bridge deck.
	float water = textureLod(bathymetry,UV,0.).r;
	VERTEX.y += smoothstep(0.,0.34,water) * (0.028*sin(dot(point,vec2(0.36,0.91))-TIME*1.48)
			+ 0.016*sin(dot(point,vec2(-0.72,0.42))-TIME*1.04));
}

float view_z(vec2 uv, mat4 inverse_projection) {
	float depth = textureLod(z_buffer,uv,0.).r;
	// The campaign uses an orthographic camera throughout.
	return inverse_projection[2].z*depth + inverse_projection[3].z;
}

void fragment() {
	float depth = 2.65 * texture(bathymetry,UV).r;
	float pixel = 2./(VIEWPORT_SIZE.y*PROJECTION_MATRIX[1].y*max(0.24,INV_VIEW_MATRIX[2].y));
	float near = 1.0-smoothstep(0.064,0.25,pixel);
	mat2 direction = mat2(vec2(0.948,0.317),vec2(-0.317,0.948));
	vec2 wind = direction*point;
	vec2 drift = vec2(0.13,0.41)*TIME;
	vec3 rolling = field(wind*vec2(0.24,0.54)-drift*0.48);
	float swell = rolling.x;
	float warp = noise(point * 0.39 + drift * 0.31);
	vec2 facets = wind + vec2(0.26*swell,0.33*warp+0.27*swell);
	vec3 chop = field(facets*vec2(0.89,2.37)-drift);
	vec3 cross_wave = field(point*vec2(1.65,0.92)+drift.yx*0.63);
	vec3 capillary = field((facets+0.09*chop.x)*vec2(2.76,7.3)-drift*1.85);
	float small = capillary.x;
	vec2 slope = 0.131*rolling.yz*vec2(0.24,0.54) + 0.026*chop.yz*vec2(0.89,2.37);
	slope += 0.0065*near*capillary.yz*vec2(2.76,7.3);
	vec2 a = vec2(1.6,-3.9), b = vec2(0.78,1.62);
	slope += 0.006*a*cos(dot(facets,a)+2.8*cross_wave.x+2.54*TIME);
	slope += 0.016*b*cos(dot(facets,b)+2.7*swell-1.45*TIME);
	slope = slope*direction + 0.022*cross_wave.yz*vec2(1.65,0.92);
	float foam = 0.;
	// Expanding rings distort the reflection first, leaving broken foam only
	// at the palm and along the leading edge. Previous strokes stay in place.
	vec2 rel = point-body.xy;
	if (ripples && dot(rel,rel)<196.) {
		for (int i=0;i<14;i++) {
			vec4 hit = contacts[i];
			float age = hit.z;
			// A pulse has no visible crest beyond its expanding front.
			vec2 offset = point-hit.xy;
			float reach = 1.24 + age;
			if (hit.w == 0. || dot(offset,offset)>reach*reach) {continue;}
			float r = length(offset);
			float power = abs(hit.w) * (1.-smoothstep(0.,2.35,age));
			float front = r - 0.1 - age*0.98 + (small-0.5)*0.063 + (cross_wave.x-0.5)*0.19;
			float crest = exp(-13.*front*front)*power;
			vec2 outward = offset/max(r,0.12);
			slope += outward*(hit.w>0. ? 0.014 : 0.006)*crest*(14.*cos(front*14.)-26.*front*sin(front*14.));
			float bubble = 1.-smoothstep(0.07,0.42+age*0.36,r);
			float froth = bubble*(1.-smoothstep(0.1,1.67,age));
			foam += power*(hit.w>0. ? froth : froth*0.63);
			foam += 0.19*crest*(1.-smoothstep(0.009,0.093,abs(front)))*small;
		}
	}
	float radius = length(rel);
	float bow = body.w*(1.0-smoothstep(0.16,0.65,abs(radius-0.45)));
	slope += rel/max(radius,0.1)*bow*0.19*cos(radius*12.-TIME*5.);
	foam += bow*(0.075 + body.z*0.085);
	slope *= mix(0.48,1.0,smoothstep(0.0,0.78,depth));
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 eye = INV_VIEW_MATRIX[2].xyz;
	vec3 ray = reflect(-eye,n);
	vec2 bend = (mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y)).xy;
	vec2 scale = 0.5*vec2(PROJECTION_MATRIX[0].x,PROJECTION_MATRIX[1].y);
	float path = max(0.,VERTEX.z-view_z(SCREEN_UV,INV_PROJECTION_MATRIX));
	vec2 through = SCREEN_UV + scale*bend*min(1.45,path)*0.65;
	float under = VERTEX.z-view_z(through,INV_PROJECTION_MATRIX);
	if (under <= 0. || abs(under-path)>0.65) {
		through = SCREEN_UV;
		under = path;
	}
	// Keep hands and submerged rocks visible. Red light fades first.
	vec3 floor_color = textureLod(scenery,through,0.).rgb;
	vec3 transmittance = exp(-vec3(1.78,1.03,0.94)*under);
	vec3 deep = vec3(0.009,0.055,0.078) + vec3(0.007,0.025,0.028)*swell;
	vec3 water = mix(deep,floor_color*vec3(0.68,0.91,0.93),transmittance);
	// Reflection of an overcast sky with broad breaks in the clouds.
	vec2 sky_position = ray.xz*2.7 + point*0.021 + TIME*0.015;
	float cloud = noise(sky_position)*0.74+0.26*noise(sky_position*2.8);
	vec3 sky = mix(vec3(0.105,0.19,0.28),vec3(0.79,0.88,0.94),smoothstep(0.26,0.84,cloud));
	vec3 sun = normalize(vec3(0.36,0.61,-0.67));
	float highlight = max(0.0, dot(ray, sun));
	float gleam = pow(highlight, 310.) * (0.3+0.7*smoothstep(0.28,0.67,cloud));
	sky += vec3(1.45,1.56,1.67)*gleam * (0.26 + 0.74*near);
	// Short screen-space rays pick up the island, piles, arms and boat.
	// Stop at the edge of the viewport and fall back to the sky.
	vec3 reflected = mat3(VIEW_MATRIX)*ray;
	if (near>0.0 && (depth<2.55 || radius<2.8 || abs(UV.y-0.5)<0.056)) {
		float travel = 0.13;
		for (int j=0;j<8;j++) {
			vec2 sample_uv = SCREEN_UV + reflected.xy*scale*travel;
			vec2 bounds = min(sample_uv,1.-sample_uv);
			float margin = min(bounds.x,bounds.y);
			if (margin<=0.) {break;}
			float gap = view_z(sample_uv,INV_PROJECTION_MATRIX)-VERTEX.z-reflected.z*travel;
			if (gap>=0.0) {
				float hit = smoothstep(0.,0.045,margin)*(1.0-smoothstep(0.48,1.86,gap));
				sky = mix(sky,textureLod(scenery,sample_uv,0.).rgb,hit*near);
				break;
			}
			travel = travel*1.54 + 0.09;
		}
	}
	float fresnel = 0.051 + 0.83*pow(1.-clamp(dot(eye,n),0.,1.),3.1);
	water = mix(water,sky,fresnel);
	float fringe = abs(depth-0.127+0.085*(chop.x-0.5)+0.036*sin(wind.x*1.31+TIME*1.8));
	float lip = (1.-smoothstep(0.008,0.061,fringe))*smoothstep(0.24,0.74,small)*smoothstep(0.15,0.59,cross_wave.x);
	if (foam>0.002) {
		float flecks = noise((wind+vec2(chop.x,small)*0.16)*15.0+drift*2.6);
		flecks = mix(flecks,noise(point*27.0-drift),0.33);
		foam *= 0.048 + 0.82*smoothstep(0.48,0.89,flecks+chop.x*0.21);
	}
	ALBEDO = mix(water,vec3(0.71,0.88,0.92),min(0.91,foam+lip*0.43));
	ALPHA = 1.0;
}
