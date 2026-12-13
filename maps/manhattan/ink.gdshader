shader_type spatial;
render_mode unshaded;

varying vec3 tint;
varying vec3 normal_world;
varying vec3 world;
varying vec4 style;

void vertex() {
	tint = COLOR.rgb;
	style = INSTANCE_CUSTOM;
	normal_world = normalize(mat3(MODEL_MATRIX) * NORMAL);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	// Lower the camera-facing blocks together, including their roof details.
	vec2 block = (floor((world.xz-vec2(0.,1.))/3.1)+.5)*3.1;
	if (max(abs(block.x),abs(block.y)) > 15. && world.y > -.4) {
		vec3 view = INV_VIEW_MATRIX[2].xyz;
		float front = dot(block,normalize(view.xz));
		float low = 1.-smoothstep(.27,.85,view.y);
		float compression = smoothstep(11.,16.,front)*(.46+.49*low);
		VERTEX.y -= (world.y+.29)*compression / length(MODEL_MATRIX[1].xyz);
	}
}

float noise_at(vec2 p) {
	return fract(52.982 * fract(dot(p,vec2(.06711,.005837))));
}

void fragment() {
	vec3 n = normalize(normal_world);
	float sun = dot(n, normalize(vec3(-.84,.5,-.35)));
	vec3 shade = sun > .64 ? vec3(1.34,.93,.62) :
		(sun > .17 ? vec3(1.07,.81,.82) : vec3(.52,.56,.81));
	vec3 paint = tint * shade;
	vec3 ink = vec3(.082,.069,.17);
	if (style.z > .5 && abs(n.y) < .1) {
		vec2 grid = UV * style.xy;
		vec2 d = abs(fract(grid)-.5);
		float frame = max(d.x*1.35,d.y*1.5);
		float random = noise_at(floor(grid)+style.w);
		vec3 pane = random > .72 ? vec3(1.,.72,.34) : vec3(.19,.21,.38);
		vec3 window = mix(pane,ink,smoothstep(.33,.38,frame));
		paint = mix(window,paint,smoothstep(.41,.44,frame));
	}
	if (style.z >= 0.) {
		vec2 border = min(UV,1.-UV) / max(fwidth(UV),vec2(.0001));
		paint = mix(ink,paint,smoothstep(.25,1.35,min(border.x,border.y)));
	}
	if (style.z < -1.5) {
		paint = tint;
	}
	paint += .035*(noise_at(floor(world.xz*38.)+floor(world.y*38.))-.5);
	paint = mix(paint,vec3(.76,.46,.61),.53*smoothstep(21.,52.,length(world.xz)));
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(.0)),vec3(2.2));
}
