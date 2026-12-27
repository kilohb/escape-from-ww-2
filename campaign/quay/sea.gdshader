shader_type spatial;
render_mode specular_disabled;

varying vec2 metres;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

void vertex() {
	metres = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = metres;
	float t = TIME*0.36;
	float shore = -31.0-p.y;
	vec2 pier = abs(p-vec2(3.0,-33.08))-vec2(3.2,2.2);
	float bank = min(shore,max(pier.x,pier.y));
	float swell = noise(p*vec2(0.31,0.61)+vec2(-0.33*t,t));
	float shoal = noise(p*0.134+vec2(0.14*t,0.0));
	float depth = max(0.0,shore + 3.7*(shoal-0.46) + 1.8*(swell-0.5));
	vec3 water = mix(vec3(0.018,0.072,0.119),vec3(0.041,0.293,0.238),exp(-depth*0.095));
	// Two crossing trains of short ripples. Fade highlights before they
	// turn into flickering sub-pixel points in the full-map camera.
	vec2 wind = vec2(p.x+0.17*p.y,p.y-0.17*p.x);
	vec2 q = wind*vec2(1.07,3.42)+vec2(0.53*t,1.32*t);
	q.y += swell*1.83;
	float crest = noise(q);
	float chop = noise((p+vec2(0.0,p.x*0.14))*vec2(2.3,6.4)+vec2(-t,2.1*t));
	float detail = 1.0-smoothstep(0.033,0.14,length(fwidth(p)));
	float ripples = mix(crest,0.63*crest+0.37*chop,detail);
	water *= 1.0+0.28*(swell-0.5)+0.34*(ripples-0.5);
	float glint = smoothstep(0.78,0.92,ripples)*smoothstep(0.4,0.83,swell);
	water += vec3(0.41,0.45,0.43)*glint*(0.31+0.69*detail);
	// Reflected light catches the wash along the quay and crane footing.
	float foam = 1.0-smoothstep(0.08,0.64,bank+0.5*(swell-0.5));
	float lace = smoothstep(0.31,0.77,chop+0.29*crest);
	water = mix(water,vec3(0.44,0.66,0.59),0.69*foam*lace);
	ALBEDO = water;
	ROUGHNESS = 0.74;
}
