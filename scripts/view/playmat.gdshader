shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 sea : source_color = vec4(0.031,0.065,0.122,1.0);
uniform vec4 land : source_color = vec4(0.057,0.123,0.20,1.0);
uniform vec4 lines : source_color = vec4(0.11,0.23,0.337,1.0);
uniform vec4 route : source_color = vec4(0.25,0.61,0.76,1.0);
uniform float radius = 6.7;

float band(float x, float width, float feather) {
	return 1.0 - smoothstep(width-feather, width+feather, abs(x));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 144.0;
	float aa = max(fwidth(p.x),fwidth(p.y))*0.6;
	float r = length(p);
	vec2 m = mat2(vec2(0.91,0.41),vec2(-0.41,0.91))*p;
	// Angedeutete New Yorker Straßenzüge und Flüsse unter dem Stadtring.
	float river = min(abs(m.x + 5.3 - 0.7*sin(m.y*0.52)),abs(m.x - 6.8 + 0.54*sin(m.y*0.8)));
	float islands = smoothstep(0.67-aa,0.67+aa,river);
	vec2 grid = vec2(0.96,0.38);
	vec2 g = abs(mod(m+grid*0.5,grid)-grid*0.5);
	vec2 avenue = abs(mod(m+grid*2.0,grid*4.0)-grid*2.0);
	float streets = max(0.52*band(min(g.x,g.y),0.015,aa),band(min(avenue.x,avenue.y),0.026,aa));
	float bridges = band(mod(m.y+2.0,4.0)-2.0,0.06,aa);
	vec3 map = mix(sea.rgb,land.rgb,islands);
	map = mix(map,lines.rgb, max(streets*islands,bridges*0.55));
	map = mix(map,lines.rgb,band(river-0.7,0.025,aa));
	map *= 1.0-0.55*smoothstep(5.5,13.5,r);
	float arc = band(r-radius,0.052,aa);
	float rail = band(abs(r-radius)-0.165,0.012,aa);
	float angle = atan(p.y,p.x+0.00001);
	float dashes = smoothstep(-0.2,0.1,cos(angle*144.0));
	map = mix(map,route.rgb,arc*0.75+rail*0.58*dashes);
	float ticks = band(r-3.05,0.085,aa) * smoothstep(0.6,0.94,cos(angle*96.0));
	map = mix(map,route.rgb,0.34*ticks + 0.37*band(r-3.24,0.014,aa));
	ALBEDO = map;
}
