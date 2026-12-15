shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 paper : source_color;
void fragment() {
	vec2 p = UV * 175.0;
	p.x += step(1.0,mod(floor(p.y),2.0))*0.5;
	float dot_mask = 1.0 - smoothstep(0.15,0.28,length(fract(p)-vec2(0.5)));
	float visible = 1.0 - smoothstep(0.22,0.7,length(fwidth(p)));
	ALBEDO = paper.rgb * (1.025 - UV.y*0.095 - dot_mask*visible*0.145);
}
