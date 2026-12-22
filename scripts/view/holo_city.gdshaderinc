// Display-referred inks, converted once on output for Forward+ and Compatibility.
uniform float alarm : hint_range(0.0,1.0) = 0.0;
uniform float bearing;
uniform vec2 block_size;
// Haze outside the glass (WipSettings.TABLE_LIGHT); 0 leaves the city as it was.
uniform float depth = 0.0;

vec3 ink(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
}

vec3 light_color() {
	return mix(vec3(0.31,0.82,1.0), vec3(1.0,0.26,0.28), alarm);
}

// The surroundings sink into the colour behind the table, so the glass stands out.
vec3 haze(vec3 color, float outside, float height) {
	vec3 far = mix(vec3(0.020,0.050,0.090), vec3(0.075,0.020,0.034), alarm);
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
