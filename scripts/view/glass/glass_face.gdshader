shader_type canvas_item;
// The villain's end of the rail: his whole face, melting into the red of the glass. The control
// is PAD larger than the plate on every side.
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Left, top, width and height of the whole picture on the plate.
uniform vec4 place;
uniform vec2 dim;
uniform float lean = 16.0;
uniform float face_end;
uniform vec3 body = vec3(0.150, 0.030, 0.055);
const float PAD = 30.0;

void fragment() {
	vec2 p = UV * (dim + 2.0 * PAD) - PAD;
	float x = p.x - lean * (1.0 - p.y / dim.y);
	float d = max(-x * dim.y / length(vec2(dim.y, lean)), max(-p.y, p.y - dim.y));
	float a = 1.0 - smoothstep(-0.6, 0.6, d);
	vec2 uv = (p - place.xy) / place.zw;
	vec3 picture = texture(art, clamp(uv, 0.0, 1.0)).rgb;
	float stop = min(face_end + 24.0, place.x + place.z);
	float m = 1.0 - smoothstep(min(face_end - 3.0, stop - 14.0), stop, p.x + (p.y - dim.y * 0.5) * 0.16);
	// A picture that begins inside the plate melts on its left side as well.
	m *= place.x > -0.01 && place.x > 0.5 ? smoothstep(-0.005, 0.07, uv.x) : 1.0;
	float run = 1.0 - smoothstep(dim.x * 0.30, dim.x, x);
	COLOR = vec4(mix(body, picture, m), a * mix(0.85 * run, 1.0, m)) * COLOR;
}
