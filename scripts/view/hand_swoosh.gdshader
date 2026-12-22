shader_type canvas_item;
render_mode unshaded;

// Draws a whole hand of cards (a canvas group) smeared sideways and tinted. Only pixels
// of the cards are touched, never the screen around them.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// Half length of the smear as a part of the screen width.
uniform float reach = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float fade = 1.0;
const int TAPS = 14;

void fragment() {
	// A little grain hides the steps between the samples.
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	vec4 sum = vec4(0.0);
	float total = 0.0;
	for (int i = -TAPS; i <= TAPS; i++) {
		float at = (float(i) + grain) / float(TAPS);
		float weight = 1.0 - 0.8 * abs(at);
		sum += textureLod(screen_texture, SCREEN_UV + vec2(at * reach, 0.0), 0.0) * weight;
		total += weight;
	}
	sum /= total;
	// The group is stored with premultiplied alpha.
	vec3 print = sum.a > 0.0001 ? sum.rgb / sum.a : vec3(0.0);
	float light = dot(print, vec3(0.299, 0.587, 0.114));
	print = mix(print, tint.rgb * (0.5 + 0.85 * light), flash);
	COLOR = vec4(print, sum.a * fade);
}
