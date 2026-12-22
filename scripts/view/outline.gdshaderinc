// Distance to a shape of straight edges, below zero inside. `corners` 0: the shader's own shape.
uniform int corners = 0;
uniform vec2 outline[32];

float outline_edge(vec2 p) {
	float near = dot(p - outline[0], p - outline[0]);
	float side = 1.0;
	for (int i = 0, j = corners - 1; i < corners; j = i, i++) {
		vec2 e = outline[j] - outline[i];
		vec2 w = p - outline[i];
		vec2 away = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		near = min(near, dot(away, away));
		bvec3 crossed = bvec3(p.y >= outline[i].y, p.y < outline[j].y, e.x * w.y > e.y * w.x);
		if (all(crossed) || all(not(crossed))) side = -side;
	}
	return side * sqrt(near);
}
