extends RefCounted
## Pure camera calculations; BoardView retains input, focus and rendering state.

static func limit_focus(point: Vector3, park: bool, zoom: float, pan_limit: float) -> Vector3:
	if park:
		var bounded := Vector3(clampf(point.x, -12.6, 12.6), 0.0, clampf(point.z, -11.4, 13.4))
		return bounded.limit_length(10.2 + 5.0 * zoom)
	return Vector3(clampf(point.x, -pan_limit, pan_limit), 0.0, clampf(point.z, -pan_limit, pan_limit))


static func pan_offset(direction: Vector2, yaw: float, speed: float, delta: float) -> Vector3:
	var local := direction.limit_length(1.0)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	return (right * local.x + forward * local.y) * speed * delta


static func zoom_amount(distance: float, default_distance: float, minimum_distance: float) -> float:
	return clampf(inverse_lerp(default_distance, minimum_distance, distance), 0.0, 1.0)


static func ray_plane(origin: Vector3, direction: Vector3, height: float) -> Vector3:
	if absf(direction.y) < 0.00001:
		return Vector3(INF, height, INF)
	var distance := (height - origin.y) / direction.y
	if distance < 0.0:
		return Vector3(INF, height, INF)
	return origin + direction * distance


static func orthographic_plane(pixel: Vector2, viewport_size: Vector2, camera_size: float, view: Transform3D, height: float) -> Vector3:
	var shift := (pixel - viewport_size * 0.5) * camera_size / viewport_size.y
	var origin := view * Vector3(shift.x, -shift.y, 0)
	return origin + view.basis.z * ((height - origin.y) / view.basis.z.y)
