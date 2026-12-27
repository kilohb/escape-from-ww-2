shader_type spatial;
render_mode specular_disabled;

varying vec2 metres;
uniform vec4 plots[13];
uniform vec2 sites[2];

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

float stripe(float distance_m, float half_width, float aa) {
	return 1.0-smoothstep(half_width-aa,half_width+aa,abs(distance_m));
}

// Dark seams and a shallow, sunlit bevel on the worn edge of each stone.
float slabs(vec2 p, vec2 size, float aa) {
	vec2 cell = p/size;
	cell.x += hash(vec2(floor(cell.y),7.4));
	vec2 edge = (0.5-abs(fract(cell)-0.5))*size;
	float rim = min(edge.x,edge.y);
	float grout = stripe(rim,0.019,aa);
	float lip = stripe(rim-0.049,0.017,aa);
	float detail = 1.0-smoothstep(0.12,0.58,aa/size.y);
	return 1.0+detail*(0.17*(hash(floor(cell))-0.5)-0.29*grout+0.074*lip);
}

// The old wayfinder is laid into ordinary street stones, without a border.
vec3 rose(vec3 street, vec2 p, float aa) {
	vec2 q = abs(p);
	float cardinal = (max(q.x,q.y)+3.65*min(q.x,q.y)-1.8)*0.264;
	float diagonal = (q.x+q.y+2.94*abs(q.x-q.y)-1.91)*0.228;
	vec3 c = mix(street,vec3(0.367,0.199,0.076),0.44*(1.0-smoothstep(-aa,aa,diagonal)));
	float facet = step(0.0,p.x*p.y*(q.x-q.y));
	vec3 point = mix(vec3(0.079,0.144,0.143),vec3(0.17,0.26,0.25),facet);
	return mix(c,point,0.56*(1.0-smoothstep(-aa,aa,cardinal)));
}

// Strokes in metres. The extra height compensates for the oblique camera.
float letter(vec2 p, bool dock) {
	if (dock) {
		float legs = abs(abs(p.x)-0.747-0.33*p.y)*0.95-0.328;
		float bar = max(abs(p.x)-1.02,abs(p.y-0.52)-0.286);
		return min(max(legs,abs(p.y)-2.22),bar);
	}
	float stem = max(abs(p.x+1.18)-0.326,abs(p.y)-2.22);
	float y = abs(p.y)-0.95;
	float bowls = abs(length(vec2(max(p.x-0.115,0.0)*0.89,y))-0.95)-0.32;
	return min(stem,max(bowls,-1.18-p.x));
}

void vertex() {
	metres = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = metres;
	float aa = max(0.001,max(fwidth(p.x),fwidth(p.y)));
	float fine = 1.0-smoothstep(0.036,0.128,aa);
	vec2 wind = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	float wash = noise(wind*0.19);
	float scuff = noise(wind*1.14);
	float grit = mix(0.5,noise(wind*5.7),fine);
	float dust = 0.52*wash+0.32*scuff+0.16*grit;
	vec2 worn = p+vec2(scuff-0.5,grit-0.5)*0.065;
	vec3 sand = mix(vec3(0.203,0.135,0.087),vec3(0.424,0.312,0.185),dust);
	// The old streets flare gently at the turning.
	float r = length(p);
	float across = p.y-0.68*sin(p.x*0.116);
	float lane = p.x-1.93*sin(p.y*0.165);
	float border = min(abs(across)-3.18,abs(lane)-2.03)-1.25*(1.0-smoothstep(2.4,8.1,r));
	// Paving continues through the market passage and behind the garrison.
	float relay = abs(p.x-30.0-0.6*sin(p.y*0.37))-1.44;
	float market = abs(p.x-8.1)-1.34;
	float lane_south = abs(p.y-11.73)-1.19;
	border = min(border,min(max(relay,abs(p.y)-12.0),min(max(market,abs(p.y+10.1)-9.0),max(lane_south,abs(p.x-10.0)-10.2))));
	float broken = border+1.85*(dust-0.5);
	float street = 1.0-smoothstep(-0.48,0.42,broken);
	float pier = 1.0-smoothstep(-18.45,-17.82,p.y+0.65*(scuff-0.5));
	vec3 stone = mix(vec3(0.299,0.247,0.185),vec3(0.205,0.2,0.174),pier);
	vec2 size = pier > 0.5 ? vec2(1.46,0.85) : vec2(0.82,0.44);
	stone *= slabs(worn,size,aa);
	stone *= 1.0-0.19*stripe(border+0.06,0.14,aa+0.07);
	vec3 c = mix(sand,stone,max(street,pier));
	// Faded twin wheel ruts, interrupted by blown sand and the plaza.
	float track = abs(across-0.35*sin(p.x*0.296+0.52))-0.91;
	float rut = stripe(track,0.135,aa+0.074)+0.31*stripe(track,0.31,aa+0.09);
	c *= 1.0-0.17*rut*smoothstep(0.24,0.62,dust)*smoothstep(4.4,8.6,r);
	if (p.y < -18.0) {
		float wet = 1.0-smoothstep(-29.8,-25.7,p.y+3.2*(dust-0.5));
		c *= 1.0-0.31*wet;
		c = mix(c,vec3(0.12,0.092,0.065),stripe(p.y+28.54,0.052,aa)*0.72);
	}
	if (r<1.8+aa) {
		c = rose(c,p,aa);
	}
	// These two yards follow the same centres as the game and its dashed rims.
	for (int i=0; i<2; i++) {
		bool dock = i==0;
		vec2 centre = sites[i];
		vec2 offset = p-centre;
		float radius = length(offset);
		if (radius<4.0) {
			vec2 blocks = dock ? vec2(1.46,0.85) : vec2(1.1,0.72);
			float seams = slabs(worn,blocks,aa);
			vec3 ground = dock ? vec3(0.108,0.121,0.119) : vec3(0.367,0.303,0.213);
			float edge = letter(offset,dock)+0.059*(grit-0.5);
			vec3 trim = dock ? vec3(0.059,0.047,0.031) : vec3(0.739,0.628,0.421);
			vec3 pigment = dock ? vec3(0.812,0.427,0.071) : vec3(0.018,0.167,0.158);
			vec3 sign_paint = mix(trim,pigment,1.0-smoothstep(-aa,aa,edge));
			float wear = 0.97-0.61*smoothstep(0.64,0.89,grit*0.77+scuff*0.23);
			float paint = (1.0-smoothstep(0.14-aa,0.14+aa,edge))*wear;
			float worn_edge = radius+0.76*max(0.0,dust-0.41);
			vec3 yard = mix(ground,sign_paint,paint)*seams;
			c = mix(c,yard,1.0-smoothstep(3.45,4.0,worn_edge));
		}
	}
	// A few hairline fractures stop at the sediment. Fade before they shimmer.
	float split = abs(scuff+0.17*(grit-0.5)-0.52);
	float crack = (1.0-smoothstep(0.002,0.023+aa*0.24,split))*smoothstep(0.58,0.85,wash);
	float flecks = hash(floor(wind*13.0))-0.5;
	c *= 0.99+0.24*(dust-0.5)+fine*(0.115*flecks-0.34*crack*max(street,pier));
	// Sand and swept limestone follow the building foundations. The cracked
	// strip is broken at the road edges and covered by wind-blown grit.
	float kerb = 100.0;
	for (int i=0; i<13; i++) {
		vec2 delta = abs(p-plots[i].xy)-plots[i].zw;
		kerb = min(kerb,max(delta.x,delta.y));
	}
	float apron = 1.0-smoothstep(0.74,1.06,kerb + scuff*0.24);
	c = mix(c,vec3(0.257,0.202,0.145)*slabs(worn,vec2(0.6,0.42),aa),apron*0.83);
	c *= 0.66+0.34*smoothstep(0.0,0.61,kerb);
	c *= 1.0 - 0.19*stripe(kerb-0.82,0.12,aa)*(1.0-wash);
	// War damage is concentrated at the wreck and its impact points.
	vec2 hull = p+vec2(11.9,0.25);
	float mark = length(vec2(hull.x*0.65,hull.y-0.18*hull.x));
	float trackbed = stripe(abs(hull.y-0.18*hull.x)-1.36,0.3,0.12);
	float charred = min(mark, min(length(p-vec2(14.1,12.3)),length(p-vec2(-22.0,13.4)))+0.95);
	float scorch = 1.0-smoothstep(0.95,3.73,charred+(noise(p*1.97)-0.5)*1.62);
	c *= 1.0-0.27*trackbed*(1.0-smoothstep(3.0,11.0,abs(hull.x)))*scuff;
	c = mix(c,vec3(0.036,0.026,0.022),scorch*(0.74+0.23*grit));
	c *= 0.75+0.48*dust;
	c *= 1.0-0.35*smoothstep(43.0,52.0,abs(p.x));
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
