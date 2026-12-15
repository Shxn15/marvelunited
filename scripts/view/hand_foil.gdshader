shader_type canvas_item;
render_mode unshaded;

// A single inked streak moves across the lifted print. Transparent between passes.
uniform float sweep : hint_range(0, 1) = 0.0;
uniform vec4 accent : source_color = vec4(0.35, 0.84, 1.0, 1.0);

float glint(vec2 uv, vec2 pos, float center) {
	vec2 d = abs(uv - pos) * vec2(1.0, 1.42);
	float star = max(d.x, d.y) + 52.0 * d.x*d.y;
	return (1.0 - smoothstep(0.042, 0.052, star)) * (1.0 - smoothstep(0.0, 0.12, abs(sweep-center)));
}

void fragment() {
	float x = UV.x + UV.y*0.52 - mix(-0.3,1.82,sweep);
	float edge = 1.0 - smoothstep(0.002,0.008,abs(x+0.094));
	float wide = (1.0-smoothstep(0.06,0.106,abs(x)));
	float core = 1.0-smoothstep(0.012,0.029,abs(x-0.048));
	vec2 p = vec2(UV.x*38.0,UV.y*54.0);
	p.x += step(1.0,mod(floor(p.y),2.0))*0.5;
	float dots = 1.0-smoothstep(0.16,0.32,length(fract(p)-vec2(0.5)));
	float flecks = glint(UV,vec2(0.18,0.30),0.30)+glint(UV,vec2(0.77,0.19),0.555)+glint(UV,vec2(0.84,0.78),0.73);
	float faded = 1.0-0.53*smoothstep(0.57,0.79,UV.y);
	float shine = faded*(wide*(0.14+0.17*dots)+edge*0.31+core*0.32);
	vec3 foil = mix(accent.rgb,vec3(0.48,0.92,1.0),0.60);
	foil = mix(foil,vec3(1.0,0.94,0.64),smoothstep(-0.12,0.12,x));
	foil = mix(foil,vec3(1.0),clamp(core+flecks,0.0,1.0));
	COLOR = vec4(foil,clamp(shine+flecks*0.94,0.0,1.0)*COLOR.a);
}
