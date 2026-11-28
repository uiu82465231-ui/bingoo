class_name MovementMath
extends RefCounted
## Pure helpers for movement, facing and sprite orientation.
## Kept free of scene state so they can be covered by headless tests.


## Clamp a raw stick/keyboard vector so diagonals are never faster than straights.
static func clamp_input(raw: Vector2) -> Vector2:
	return raw.limit_length(1.0)


## Convert a screen-space input vector (x = right, y = down, as returned by
## Input.get_vector) into a world-space XZ direction relative to the camera.
## The result has length <= 1, so speed = walk_speed * result.length().
static func camera_relative(input: Vector2, camera_basis: Basis) -> Vector3:
	var clamped := clamp_input(input)
	var right := camera_basis.x
	right.y = 0.0
	var forward := -camera_basis.z
	forward.y = 0.0
	if forward.length_squared() < 1e-6:
		# Camera looks straight down: screen-up is the camera's up axis.
		forward = camera_basis.y
		forward.y = 0.0
	if right.length_squared() < 1e-6 or forward.length_squared() < 1e-6:
		return Vector3(clamped.x, 0.0, clamped.y)
	right = right.normalized()
	forward = forward.normalized()
	return (right * clamped.x + forward * -clamped.y).limit_length(1.0)


## Flat (XZ) direction from one point to another, or Vector3.ZERO when too close.
static func flat_direction(from: Vector3, to: Vector3, min_distance := 0.05) -> Vector3:
	var d := to - from
	d.y = 0.0
	if d.length() < min_distance:
		return Vector3.ZERO
	return d.normalized()


## Horizontal sprite flip with a dead zone around the screen's vertical axis.
## screen_x is the aim direction's component along the camera's right axis
## (-1..1). Inside the dead zone the previous value is kept, so aiming straight
## up or down the screen does not make the sprite flicker.
static func resolve_flip(current_flip: bool, screen_x: float, dead_zone: float) -> bool:
	if screen_x < -dead_zone:
		return true
	if screen_x > dead_zone:
		return false
	return current_flip


## Basis for a flat sprite that faces the camera while its +X axis points along
## world_dir as seen on screen. Used for directional VFX (muzzle, dash streak)
## whose source art points to the right.
static func camera_facing_basis(camera_basis: Basis, world_dir: Vector3) -> Basis:
	var z := camera_basis.z.normalized()
	var x := world_dir - z * world_dir.dot(z)
	if x.length_squared() < 1e-6:
		x = camera_basis.x
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)
