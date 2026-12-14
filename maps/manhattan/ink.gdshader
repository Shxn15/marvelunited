shader_type spatial;
render_mode unshaded;

// The film meshes carry the original facade ID in the vertex alpha byte,
// tile coordinates in UV and the four corners of each planar face in UV2.
uniform sampler2D facades : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 world;
varying vec3 normal_world;
varying vec3 variation;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	variation = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 n = normalize(normal_world);
	vec3 sun = normalize(vec3(-0.88, 0.46, -0.37));
	float light = dot(n, sun);
	float direct = smoothstep(0.08, 0.35, light);
	float height = smoothstep(-0.35, 4.8, world.y);
	float id = floor(COLOR.a * 255.0 + 0.5);
	vec3 base = COLOR.rgb;
	float lit_window = 0.0;
	float glass = 0.0;
	if (id < 24.5) {
		// 5x5 atlas with a repeating 16 texel gutter. Derivatives must be
		// taken before fract() to avoid seams at each repeat.
		vec2 tile = vec2(mod(id, 5.0), floor(id / 5.0));
		vec2 uv = (tile + 0.0625 + fract(UV) * 0.875) / 5.0;
		vec3 texel = textureGrad(facades, uv, dFdx(UV)*0.175, dFdy(UV)*0.175).rgb;
		base *= texel * 1.21;
		if (id < 17.5 || id > 20.5) {
			lit_window = smoothstep(0.66, 0.91, texel.r) * smoothstep(0.24, 0.42, texel.r-texel.b);
			glass = (id >= 3.0 && id <= 6.0 || id == 13.0 || id == 15.0 || id == 21.0)
				? 0.82 : 0.16 * smoothstep(0.0, 0.14, texel.b-texel.r);
		}
	}
	vec3 shade = mix(vec3(0.55,0.59,0.87), vec3(1.34,0.92,0.74), direct);
	shade += vec3(0.38,0.23,0.05)*smoothstep(0.54,0.82,light);
	vec3 paint = base * variation * shade + vec3(0.025,0.02,0.082);
	// Bands of reflected peach sky in the curtain walls.
	float stripe = world.y*0.49 + dot(world.xz, vec2(0.28,0.43));
	float gleam = smoothstep(0.88,0.96,sin(stripe));
	vec3 mirror = mix(vec3(0.12,0.22,0.41),vec3(0.98,0.52,0.46),0.3 + 0.27*sin(stripe*0.65));
	paint = mix(paint, mirror + vec3(0.36,0.28,0.21)*gleam, glass*0.42);
	paint = mix(vec3(0.105,0.105,0.245),paint,0.70 + height*0.30);
	paint += vec3(0.17,0.08,0.025)*height*direct;
	paint = mix(paint,vec3(1.0,0.78,0.40),lit_window);
	if (id == 26.0) {
		paint = base*vec3(1.4,1.22,1.05);
	}
	// Warm parapets catch the light; broad roof decks stay in cool shadow.
	if (n.y > 0.92 && id != 26.0) {
		float rim = min(min(UV2.x,1.0-UV2.x),min(UV2.y,1.0-UV2.y));
		float deck = smoothstep(0.035,0.055,rim);
		vec3 slate = mix(vec3(0.255,0.23,0.355),vec3(0.48,0.34,0.43),base.r);
		paint = mix(paint,slate*variation,0.72*deck);
	}
	// Fade the inking on subpixel trim instead of blackening entire roofs.
	vec2 pixel = max(fwidth(UV2), vec2(0.00001));
	vec2 edge = min(UV2,1.0-UV2)/pixel;
	float weight = 1.0-smoothstep(0.12,0.42,max(pixel.x,pixel.y));
	float line = 1.0-smoothstep(0.08,1.08,min(edge.x,edge.y));
	paint = mix(paint,vec3(0.075,0.054,0.16),weight*line*0.82);
	float haze = smoothstep(18.0,65.0,length(world.xz));
	paint = mix(paint,vec3(0.78,0.49,0.63),haze*0.68);
	float west = smoothstep(5.0,37.0,dot(world.xz,sun.xz));
	paint += vec3(0.135,0.055,0.014)*west*(0.43+height);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
