shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color = vec4(.4, .75, 1., 1.);
uniform float lock_in = 0.0;

void fragment() {
	vec2 p = (UV-vec2(0.5,0.47)) * vec2(590.,590.);
	float dist = length(p);
	float angle = atan(p.y, p.x+0.0001);
	float burst = smoothstep(0.9,1.,cos(angle*36. + sin(angle*9.)*0.95));
	float fade = 1.-smoothstep(155.,293.,dist);
	float glow = fade * (0.50+0.16*burst);
	float cone = (1.-smoothstep(0.8,1.,abs(p.x)/(54.+UV.y*165.))) * (1.-UV.y) * 0.47;
	float dot_mask = 1.-smoothstep(.2,.32,length(fract(p/7.)-.5));
	float ink = glow + cone + dot_mask*fade*0.10;
	vec2 floor_p = (UV - vec2(0.50, 0.898)) * vec2(590., 590.);
	vec2 point = floor_p / vec2(164.,33.);
	float r = length(point);
	float a = atan(point.y,point.x+0.0001);
	float line_width = max(fwidth(r), 0.006);
	float ellipse = 1.-smoothstep(0.45,1.65,abs(r-1.0)/line_width);
	float ticks = (1.-smoothstep(0.2,1.25,abs(r-0.80)/line_width))*smoothstep(0.,.18,sin(a*54.0+TIME*2.8));
	float arc = (1.-smoothstep(0.25,1.25,abs(r-1.095)/line_width))*smoothstep(0.58,0.60,cos(a*3.0-TIME*1.3));
	float energy = exp(-abs(r-1.)*7.) + (1.-smoothstep(0.,1.52,r))*0.6;
	vec3 light = mix(accent.rgb, vec3(1.), 0.12);
	vec3 rgb = light * (0.83 + energy*.24 + lock_in * 0.4) + (ellipse+arc+ticks)*0.28;
	float alpha = min(1., ink + (ellipse+ticks*.58+arc*.8+energy*.37) * (1.+lock_in));
	COLOR = vec4(rgb,alpha*smoothstep(0.,0.035,UV.y));
}
