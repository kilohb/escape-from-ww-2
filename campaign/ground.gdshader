shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// One palette per theatre. UV.x is signed distance across a road / stream in
// half-widths, UV.y follows its bends in metres. Ponds use radial coordinates.
uniform vec3 base : source_color;
uniform vec3 accent : source_color;
uniform int surface = 0; // land, highway, dirt track, river, lake, sea
uniform vec2 half_map;
uniform sampler2D streets : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform bool snow = false;
uniform bool city = false;
uniform bool contours = true;
uniform float bank_depth = 0.0; // fraction of the water cross-section accessible on foot
uniform vec2 ford = vec2(0.0); // world Z and half length of a ford
varying vec2 point;
varying float elevation;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.0),f.x), f.y);
}

void vertex() {
	elevation = (MODEL_MATRIX * vec4(VERTEX,1.0)).y;
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 delta = half_map - abs(point);
	float edge = min(delta.x, delta.y);
	if ((surface != 0 || elevation > -1.48) && edge < 0.0) { discard; }
	float patch = noise(point * 0.024) * 0.57 + noise(point * 0.13) * 0.34;
	// Break the square noise grid at walking distance. Fade fine grit before
	// its facets become smaller than a pixel in the aerial camera.
	float footprint = max(fwidth(point.x),fwidth(point.y));
	vec2 earth = mat2(vec2(0.8,0.6),vec2(-0.6,0.8)) * point;
	float grain = noise(earth * 1.35);
	float detail = 1.0 - smoothstep(0.08, 0.7, footprint);
	float close_up = 1.0 - smoothstep(0.045,0.135,footprint);
	float grit_noise = noise(earth * 5.9);
	float brush = grain * 0.45 + grit_noise * 0.25 + noise(earth * 0.43) * 0.30;
	vec3 paint = mix(base,accent, smoothstep(0.14, 0.93, patch + grain * 0.11));
	ROUGHNESS = 0.95;
	if (surface < 3) {
		vec3 facet = normalize(cross(dFdy(VERTEX),dFdx(VERTEX)));
		vec3 local = mat3(INV_VIEW_MATRIX) * facet;
		// Preserve cut banks and shell holes without lighting a bend as a
		// succession of separate four-metre pavement tiles.
		float cut_weight = surface == 0 ? smoothstep(0.01,0.19,UV.x) : 0.;
		NORMAL = normalize(mix(NORMAL,local.y>0.0 ? facet : -facet,0.11+0.89*cut_weight));
		if (surface == 0) {
			float slope = length(local.xz);
			float rock = smoothstep(0.19,0.39,slope + 0.09*(grain-0.5));
			paint = mix(paint,base*0.58,rock*0.7);
			paint *= 0.89 + 0.26*smoothstep(0.,25.,elevation);
			if (city) {
				// Exposed clay and wind-blown ash on the upper slopes.
				float high = smoothstep(20.,54.,elevation);
				float scarp = smoothstep(0.08,0.25,slope);
				paint += vec3(0.036,0.031,0.024)*high*(0.25+scarp*0.75)*smoothstep(0.28,0.76,grain+0.20*(brush-0.5));
			}
			float fringe = smoothstep(0.53,0.60,brush + 0.20*(patch-0.52));
			vec3 tussock = snow ? vec3(0.245,0.30,0.34) : (city ? vec3(0.046,0.039,0.035) : vec3(0.059,0.084,0.033));
			paint = mix(paint,tussock,fringe*(snow ? 0.27 : 0.53)*detail);
			paint *= 1.0 + detail*(0.27*(grit_noise-0.5) + 0.42*(brush-0.5));
			float churn = noise(earth*0.23) * 0.58 + grain * 0.30 + noise(point * 0.076)*0.25;
			float mud = smoothstep(0.40,0.89,churn)*smoothstep(0.15,0.99,UV.y);
			vec3 soil = mix(vec3(0.058,0.044,0.033),vec3(0.16,0.104,0.056),grain);
			paint = mix(paint,soil,mud*0.74);
			paint *= 0.83 + 0.17 * smoothstep(0.035,0.45,elevation);
			if (snow && elevation < 0.49) {
				float bank = 1.-smoothstep(0.03,0.25,elevation+0.44*(brush-0.5));
				vec3 gravel = mix(vec3(0.054,0.072,0.084),vec3(0.29,0.28,0.24),grit_noise*0.7+grain*0.3);
				paint = mix(paint,gravel,bank*0.84);
			}
			vec2 torn = vec2(brush-0.5,noise(point*1.87)-0.5)*1.7;
			float plot = texture(streets,(point+torn)/(half_map*2.) + 0.5).r;
			// Shallow bands of the local soil colour. At distance, fade fine
			// bands before they merge, keeping the ten-metre relief readable.
			if (contours) {
				float dy = max(0.0001, length(vec2(dFdx(elevation),dFdy(elevation))));
				float level = round(elevation * 0.5);
				float major = 1.0 - step(0.1, abs(mod(level,5.0)));
				float gap = elevation - 2.0*level;
				float width = max(dy*1.25, slope*(0.14+0.045*major));
				float side = gap / max(width,0.001);
				float shade = 1.0-smoothstep(0.0,1.55,abs(side));
				float bank = 1.0-smoothstep(0.0,2.0,abs(side-1.62));
				float weight = smoothstep(0.028,0.098,slope)*(1.0-smoothstep(0.32,0.59,slope));
				weight *= 1.0-smoothstep(0.055,0.5,max(plot,UV.x));
				weight *= 1.0-smoothstep(0.10,0.33,dy);
				weight *= (0.64+0.44*brush)*(0.75+major*0.40);
				paint *= 1.0+weight*(bank*(city ? 0.15 : 0.092)-shade*(snow ? 0.205 : (city ? 0.41 : 0.30)));
			}
			if (plot > 0.01) {
				vec2 slabs = point * vec2(0.84,1.41);
				slabs.x += mod(floor(slabs.y),2.)*0.5;
				float tile = hash(floor(slabs));
				vec2 grout = abs(fract(slabs)-0.5);
				float gap = smoothstep(0.435,0.49,max(grout.x,grout.y))*detail;
				float wear = (churn - 0.54)*0.41 + (brush-0.5)*0.52;
				float walk = smoothstep(0.50,0.78,plot+wear);
				vec3 fill = snow ? vec3(0.24,0.285,0.34) : (city ? vec3(0.049,0.046,0.043) : vec3(0.195,0.147,0.068));
				vec3 paving = snow ? vec3(0.42,0.47,0.54) : (city ? vec3(0.097,0.091,0.086) : vec3(0.40,0.32,0.215));
				vec3 street = mix(fill,paving*(0.84+tile*0.26*detail-gap*0.36),walk);
				float kerb = smoothstep(0.46,0.57,plot) * (1.0-smoothstep(0.61,0.68,plot));
				street *= 0.65+grain*0.35+patch*0.35+kerb*0.35;
				street *= 1.0-0.5*smoothstep(0.59,0.76,noise(earth*0.31)+grain*0.07);
				paint = mix(paint,street,smoothstep(0.065,0.43,plot+wear)*0.96);
			}
			vec3 cut = mix(vec3(0.125,0.071,0.043),vec3(0.032,0.021,0.017),smoothstep(0.13,0.85,UV.x));
			paint = mix(paint,cut*(0.72+grain*0.65),smoothstep(0.02,0.16,UV.x));
		}
	}
	if (surface == 0) {
		// Small facets in the soil, softer transitions across entire fields.
		vec2 v = point * 0.42;
		float cells = hash(floor(v) + step(1.0, fract(v.x) + fract(v.y)) * 0.37);
		paint *= 1.0 + 0.115 * (cells - 0.5) + 0.115 * (grain - 0.5) * detail;
		// An off-map plotting grid gives the coast a hard, legible chart edge.
		vec2 lines = abs(mod(point + 25.0, 50.0) - 25.0);
		float aa = max(0.08, fwidth(edge));
		float grid = 1.0 - smoothstep(0.0, aa, min(lines.x, lines.y));
		vec3 desk = vec3(0.018,0.041,0.035) * (0.93 + grain * 0.14 + grid * 0.58);
		float trim = 1.0 - smoothstep(0.0, aa + 0.18, abs(edge + 1.5));
		desk = mix(desk, vec3(0.48,0.35,0.16), trim * 0.71);
		// On the chart under the scenery, the tall depot embankment can
		// otherwise cast a jet-black shadow through the plotting grid.
		float border = 1.0 - smoothstep(-aa,0.0,edge);
		paint = mix(paint,desk,border);
		EMISSION = desk * border * 0.64;
		if (abs(edge) < 0.14 && mod(delta.x < delta.y ? point.y : point.x, 6.0) < 3.0) {
			paint = mix(paint, vec3(0.98,0.76,0.39), 0.8);
		}
	} else if (surface < 3) {
		float lane = length(vec2(UV.x,(UV.y - clamp(UV.y,0.0,UV2.x))/UV2.y));
		float ends = smoothstep(0.0,UV2.y,min(UV.y,UV2.x-UV.y));
		float erosion = 0.125*brush + 0.11*grit_noise + 0.043*sin(UV.y*0.67);
		if (lane > 1.0 - max(0.0,erosion-0.084)*ends) { discard; }
		float rim = smoothstep(0.79,1.04,lane + erosion - 0.086)*ends;
		float drift = 0.29*sin(UV.y*0.15) + (noise(vec2(UV.y*.095,4.0))-.5)*0.64;
		float axle = UV.x * UV2.y + drift;
		float track = surface == 2 ? abs(axle) : abs(abs(axle)-2.37);
		float rut = abs(track-0.98) + 0.071*(grit_noise-0.5);
		float tread = smoothstep(0.07,0.31,abs(fract(UV.y*2.6 + track*0.46)-0.5));
		float tyre = (1.0-smoothstep(0.084,0.23,rut))*(0.58+tread*0.42*close_up);
		paint = mix(paint,accent*(0.66+grit_noise*0.44),rim);
		paint *= 1.0 - (0.12*(1.0-smoothstep(0.05,0.45,rut))+0.39*tyre)*ends*(1.37-brush);
		float scuff = smoothstep(0.56,0.65,brush + rim*0.12);
		vec3 dirt = snow ? vec3(0.087,0.084,0.082) : (city ? vec3(0.028,0.022,0.019) : vec3(0.122,0.086,0.046));
		paint = mix(paint,dirt,scuff*0.57);
		paint *= 0.88+0.25*grit_noise;
		if (surface == 1 && city) {
			float stripe = (1.0-smoothstep(0.046,0.11,abs(UV.x*UV2.y))) * step(0.49,fract(UV.y/5.8));
			paint = mix(paint,vec3(0.39,0.35,0.27),stripe*ends*smoothstep(0.38,0.74,brush));
		}
	} else {
		edge = surface == 3 ? abs(UV.x) : length(UV * 2.0 - 1.0);
		float wave = noise(point * 0.31) - 0.5;
		if (edge > 1.0 - (0.5 + wave) * (surface == 3 ? 0.05 : 0.012)) { discard; }
		float ripple = noise(point * vec2(0.29, 2.1) + TIME * 0.29);
		// Turbid wet sand and small ripples show how far one can wade.
		float lip = (edge - 1.0)/bank_depth + 1.0;
		float shore = smoothstep(-0.28,0.78,lip + wave*0.31);
		float ford_edge = ford.y - abs(point.y - ford.x);
		float shoal = step(0.1,ford.y)*smoothstep(-0.62,1.18,ford_edge+brush-0.56);
		float grit = smoothstep(0.39,0.75,brush+wave*0.16);
		vec3 silt = snow ? vec3(0.36,0.48,0.50) : vec3(0.33,0.284,0.141);
		paint = mix(paint, accent, shore*0.65+shoal*0.22);
		paint = mix(paint,silt*(0.66+0.57*grit),
			shoal*(0.32+grit*0.39)+0.31*smoothstep(0.56,1.0,lip+wave*0.3));
		paint += vec3(0.23,0.23,0.22)*(1.0-smoothstep(0.06,0.25,abs(lip+wave*0.28)))*grit;
		float glint = noise(point*vec2(0.08,0.47)+TIME*0.19);
		paint += vec3(0.28,0.33,0.35) * (smoothstep(0.83, 0.94, ripple) * 0.42 + shore * 0.23);
		paint += vec3(0.23,0.31,0.36) * smoothstep(0.78,0.96,glint);
		NORMAL = normalize(NORMAL + vec3((glint - 0.5) * 0.1, 0.0, (ripple - 0.5) * 0.07));
		ROUGHNESS = 0.36;
		METALLIC = 0.12;
		SPECULAR = 0.86;
	}
	// Old impacts in the surface layer use world coordinates so a stain
	// crosses a street junction or a broken verge without a rectangular seam.
	if (surface < 3 && detail > 0.0 && edge > 0.0) {
		vec2 v = earth / 12.8;
		vec2 key = floor(v);
		float seed = hash(key);
		vec2 centre = 0.24 + 0.52*vec2(hash(key+11.0),hash(key-37.0));
		float d = length(fract(v)-centre)*12.8/(0.51 + 1.48*hash(key+6.0));
		float radial = d + (brush-0.5)*0.72 + (grit_noise-0.5)*0.38;
		float burn = (1.0-smoothstep(0.16,1.31,radial))*step(city ? 0.27 : 0.56,seed);
		vec3 soot = snow ? vec3(0.070,0.061,0.057) : vec3(0.017,0.014,0.012);
		paint = mix(paint,soot,burn*detail*0.91);
		paint *= 1.0 + 0.45*burn*detail*smoothstep(0.29,0.42,radial);
		if (city || surface == 1) {
			vec2 slab = point * mat2(vec2(0.28,0.05),vec2(-0.09,0.25));
			slab += vec2(grain,noise(point*0.63))*0.22 + grit_noise*0.058;
			vec2 fault = abs(fract(slab)-0.5);
			float crack = (1.0 - smoothstep(0.004,0.014+0.11*footprint,min(fault.x,fault.y)));
			paint *= 1.0 - 0.64*crack*detail*smoothstep(0.46,0.68,brush+burn);
		}
	}
	if (surface < 3 && close_up > 0.0 && edge > 0.0) {
		vec2 grit = earth * vec2(6.5,8.8);
		float split = step(1.0,fract(grit.x) + fract(grit.y));
		float chip = hash(floor(grit) + split * 0.73);
		float tint = (chip - 0.5) * 0.14 + (grain - 0.5) * 0.08;
		if (surface != 0) {
			float stones = smoothstep(0.78,0.92,abs(UV.x));
			tint += (step(0.93,chip) - step(chip,0.07)) * (0.10 + stones * 0.25);
		}
		paint *= 1.0 + close_up * tint;
	}
	ALBEDO = paint;
}
