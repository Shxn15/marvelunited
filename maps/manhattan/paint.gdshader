shader_type spatial;
render_mode unshaded;

varying vec3 world;
varying vec3 face;
varying vec4 style;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	style = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n = normalize(face);
	vec3 sun = normalize(vec3(-0.88,0.64,-0.36));
	float facing = dot(n,sun);
	float lit = smoothstep(0.06,0.19,facing);
	vec3 shade = mix(vec3(0.52,0.58,0.85),vec3(1.15,0.87,0.79),lit);
	shade += vec3(0.27,0.18,0.045)*smoothstep(0.68,0.76,facing);
	vec3 paint = COLOR.rgb * shade;
	// Round the interpolated ID before branching, including at grazing angles.
	float kind = round(style.a);
	if (kind == 1.0) {
		paint = COLOR.rgb;
	} else if (kind == 2.0) {
		// Cool undersides, a middle green and a sunlit crown.
		float leaf = 0.12*sin(16.0*world.x+8.0*world.z) * cos(13.0*world.y-11.0*world.z);
		float crown = dot(n, normalize(vec3(-0.67,0.93,-0.32))) + leaf;
		lit = smoothstep(-0.07,0.17,crown);
		float tip = smoothstep(0.61,0.77,crown);
		paint = mix(COLOR.rgb*vec3(0.40,0.59,0.79), COLOR.rgb*vec3(1.09,1.02,0.81),lit);
		paint += vec3(0.22,0.15,0.024)*tip;
		paint += vec3(0.29,0.19,0.056)*smoothstep(0.90,1.05,crown);
		paint *= 0.83 + 0.17*smoothstep(-0.32,0.23,n.y);
		paint += vec3(0.105,0.06,0.01)*tip*smoothstep(-10.0,13.0,-world.x);
	} else if (kind == 3.0) {
		if (COLOR.r > 0.99 && COLOR.b > 0.99) {
			paint = style.rgb * shade;
		} else if (COLOR.r > 0.96) {
			paint = COLOR.rgb;
		}
	}
	float haze = smoothstep(23.0,66.0,length(world.xz));
	paint = mix(paint,vec3(0.74,0.49,0.65),haze*0.64);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
