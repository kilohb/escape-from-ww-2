shader_type spatial;

// Stains cross adjacent panels and courses of masonry in world space.
uniform bool burnt;
uniform mat3 eye_frame;
uniform vec3 scout = vec3(0.0,-500.0,0.0);
varying vec3 point;
varying vec3 paint;
varying float skirt;
varying vec2 masonry;
varying float course;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x+h.y)*h.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	// MultiMesh colours use the same sRGB palette as the landmark meshes.
	paint = mix(pow((COLOR.rgb+0.055)/1.055,vec3(2.4)), COLOR.rgb/12.92, lessThan(COLOR.rgb,vec3(0.04045)));
	float height = abs(MODEL_MATRIX[1].y);
	skirt = height > 1.9 ? height*(0.5+VERTEX.y) : 4.0;
	// Project mortar on broad masonry and tiles on the pitched planes.
	// Roof coordinates follow each gable so ridges never run downhill.
	vec3 n = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
	vec2 span = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	masonry = vec2(n.x>n.z ? point.z : point.x,point.y);
	course = n.y<0.08 && height>0.82 && max(span.x,span.y)>0.95 && COLOR.r>COLOR.b ? 1.0 : 0.0;
	if (n.y>0.51 && n.y<0.991 && min(span.x,span.y)>1.31 && COLOR.b<0.74) {
		masonry = VERTEX.xz*span;
		course = 2.0;
	}
}

void fragment() {
	// A sight window follows the soldier, not the cursor. Only the material
	// between camera and soldier is clipped; the wall at their feet stays.
	if (scout.y > -100.0) {
		vec3 rel = transpose(eye_frame) * (point - scout);
		float mask = length(rel.xy * vec2(0.91,1.0));
		if (rel.z > 1.49 && mask < 2.58) {
			float feather = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00584))));
			if (smoothstep(1.55,2.58,mask) < feather) { discard; }
		}
	}
	// Oblique projection lets wear wrap around a corner without a UV seam.
	vec2 p = point.xz + point.y*vec2(-0.67,0.86);
	float detail = 1.0-smoothstep(0.06,0.54,length(fwidth(point)));
	float streaks = noise(point.xz*2.26+point.y*0.19);
	float grain = noise(p*5.4);
	float fleck = mix(0.5,hash(floor(p*11.0)),detail);
	float smoke = noise(p*0.29)*0.68 + (0.19*streaks+0.13*grain);
	float scar = smoothstep(burnt ? 0.55 : 0.64,0.79,smoke+0.056*(fleck-0.5));
	float mud = 1.0-smoothstep(0.16,1.2,skirt+0.92*(streaks-0.5));
	float value = 0.94 + detail*((streaks-0.5)*0.23+(grain-0.5)*0.31+(fleck-0.5)*0.13);
	value *= 1.0-0.44*mud-0.65*scar;
	vec3 finish = mix(paint,vec3(dot(paint,vec3(0.27,0.63,0.10))),burnt ? 0.22 : 0.1);
	// Fall away before individual joints become subpixel at survey scale.
	vec2 brick = masonry * (course>1.5 ? vec2(2.48,3.3) : vec2(2.21,4.45));
	float near_view = 1.0-smoothstep(0.19,0.64,length(fwidth(brick)));
	if (course>0.5 && near_view>0.0) {
		brick.x += mod(floor(brick.y),2.0)*0.5;
		vec2 seam = abs(fract(brick)-0.5);
		float exposed = course>1.5 ? 1.0 : smoothstep(0.41,0.75,smoke+0.15*grain);
		float rim = smoothstep(0.34,0.51,max(seam.x,seam.y));
		// Mortar and weathered pieces grow fainter beneath surviving plaster.
		value *= 1.0+near_view*exposed*((hash(floor(brick))-0.5)*0.21-0.23*rim);
	}
	ALBEDO = finish*max(0.11,value);
	ROUGHNESS = 0.96;
}
