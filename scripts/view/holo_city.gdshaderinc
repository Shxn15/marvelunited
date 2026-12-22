// Display-referred inks, converted once on output for Forward+ and Compatibility.
uniform float alarm : hint_range(0.0,1.0) = 0.0;
uniform float bearing;
uniform vec2 block_size;
// WipSettings.TABLE_LIFE. The new colour runs out from a point: 1 the red, -1 the blue,
// 0 the whole table changes at once.
uniform float sweep = 0.0;
uniform vec2 sweep_from;
// How far the projection has started up, 1 when it stands (TableSetup).
uniform float boot = 1.0;
// Haze outside the glass (WipSettings.TABLE_LIGHT); 0 leaves the city as it was.
uniform float depth = 0.0;

vec3 ink(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
}

// The alarm at one point of the table.
float heat_at(vec2 p) {
	if (sweep == 0.0) return alarm;
	float progress = sweep > 0.0 ? alarm : 1.0-alarm;
	float reached = 1.0-smoothstep(-2.2,0.0,length(p-sweep_from)-50.0*progress);
	return sweep > 0.0 ? reached : 1.0-reached;
}

vec3 light_color(float heat) {
	return mix(vec3(0.31,0.82,1.0), vec3(1.0,0.26,0.28), heat);
}

// Reactions of the table (HoloTable.pulse): place, age from 0 to 1, kind (Pulse) and tint.
uniform vec4 pulses[4];
uniform vec3 pulse_tints[4];

// Strength of a BAM! wave at a distance from its figure.
float wave(float way, float age) {
	float behind = 34.0*(1.0-pow(1.0-age,1.7))-way;
	float amount = behind > 0.0 ? 0.85*exp(-behind*0.62)+0.24*exp(-abs(behind-3.4)*1.6) : exp(behind*5.0)*0.85;
	return amount*(1.0-smoothstep(0.45,1.0,age));
}

// The front of the new turn's colour, brightest while it leaves its figure.
vec3 crest(vec2 p) {
	if (sweep == 0.0) return vec3(0.0);
	float progress = sweep > 0.0 ? alarm : 1.0-alarm;
	float front = exp(-abs(length(p-sweep_from)-50.0*progress)*1.25);
	return light_color(sweep > 0.0 ? 1.0 : 0.0)*0.8*front*(1.0-smoothstep(0.2,0.75,progress));
}

// The city grows outwards from the rim once the ring is drawn.
float city_boot(float outside) {
	return 1.0-smoothstep(-3.0,0.0,outside-(boot-0.36)*44.0);
}

// The surroundings sink into the colour behind the table, so the glass stands out.
vec3 haze(vec3 color, float outside, float height, float heat) {
	vec3 far = mix(vec3(0.020,0.050,0.090), vec3(0.075,0.020,0.034), heat);
	float mist = 1.0-exp(-max(outside,0.0)*0.085);
	return mix(color, far, clamp(depth*mist*(1.0-0.22*clamp(height,0.0,2.0)),0.0,1.0));
}

vec2 survey(vec2 point) {
	float c = cos(bearing);
	float s = sin(bearing);
	return mat2(vec2(c,s),vec2(-s,c)) * point;
}

// The signed cross-stream coordinate and half width of the nearer channel.
// Separate shore profiles keep the two rivers from looking like parallel roads.
vec2 channel(vec2 m) {
	float y = m.y;
	float west = -6.55 + 1.26*sin(0.28*y+0.9) + 0.34*sin(0.71*y);
	float east =  6.45 + 1.08*sin(0.36*y-1.6) - 0.44*sin(0.74*y+0.2);
	return m.x < 0.0 ? vec2(m.x-west, 1.22+0.23*sin(0.5*y)-0.13*cos(0.86*y))
	                 : vec2(m.x-east, 0.92+0.24*cos(0.41*y)+0.13*sin(1.03*y));
}
