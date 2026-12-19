class_name WorldWrap
extends RefCounted
## Sprint 2: seamless toroidal (wrap-around) overworld. Pure math, no nodes.
##
## The wrap rectangle is exactly the Seeded Frontier chunk grid (FrontierState):
##   chunks cx, cz in [-MAX_COORD, +MAX_COORD] = [-64, +64]  ->  129 x 129 chunks of 16 m
##   x in [MIN_X, MAX_X) = [-988, 1076)   (36 + 16 * -64 .. 36 + 16 * 65)
##   z in [MIN_Z, MAX_Z) = [-1027, 1037)  (-3 + 16 * -64 .. -3 + 16 * 65)
##   WIDTH = HEIGHT = 2064 m
## so the east edge of chunk +64 meets the west edge of chunk -64 with zero gap and zero overlap
## (same for north/south). The handcrafted core world sits well inside it.
##
## Canonical positions are inside [MIN, MAX). The explorer (or the driven rover) is always kept
## canonical: crossing a seam shifts it, the camera and everything following it by a whole
## lattice vector (k * WIDTH, 0, m * HEIGHT) in the same physics frame. Frontier chunks across
## a seam are shown as "images" of their canonical chunk offset by that lattice vector, so the
## far side of the planet is always rendered beyond the seam.
##
## Only the home planet surface wraps: ship interior, caves (L-1..L-5, Mistfall Grotto),
## dungeons (y -200) and the Spore moon keep their bounded rooms (see `WorldWrapController`).

const CHUNK_SIZE := 16.0
const MIN_CHUNK := -64                 # == -FrontierState.MAX_COORD
const MAX_CHUNK := 64                  # == +FrontierState.MAX_COORD
const CHUNKS_X := 129                  # MAX_CHUNK - MIN_CHUNK + 1
const CHUNKS_Z := 129
const HALF_CHUNKS := 64                # CHUNKS_X / 2 (rounded down)
const MIN_X := -988.0                  # FrontierState.ORIGIN.x + MIN_CHUNK * CHUNK_SIZE
const MAX_X := 1076.0                  # FrontierState.ORIGIN.x + (MAX_CHUNK + 1) * CHUNK_SIZE
const MIN_Z := -1027.0                 # FrontierState.ORIGIN.y + MIN_CHUNK * CHUNK_SIZE
const MAX_Z := 1037.0                  # FrontierState.ORIGIN.y + (MAX_CHUNK + 1) * CHUNK_SIZE
const WIDTH := 2064.0                  # MAX_X - MIN_X == CHUNKS_X * CHUNK_SIZE
const HEIGHT := 2064.0                 # MAX_Z - MIN_Z == CHUNKS_Z * CHUNK_SIZE
## Below this height nothing is on the overworld surface (dungeon zones live at y -200).
const MIN_SURFACE_Y := -20.0


static func rect() -> Rect2:
	return Rect2(MIN_X, MIN_Z, WIDTH, HEIGHT)


static func wrap_x(x: float) -> float:
	var w := MIN_X + fposmod(x - MIN_X, WIDTH)
	return MIN_X if w >= MAX_X else w


static func wrap_z(z: float) -> float:
	var w := MIN_Z + fposmod(z - MIN_Z, HEIGHT)
	return MIN_Z if w >= MAX_Z else w


## The canonical position of `pos` (y unchanged).
static func wrap_pos(pos: Vector3) -> Vector3:
	return Vector3(wrap_x(pos.x), pos.y, wrap_z(pos.z))


static func wrap_xz(p: Vector2) -> Vector2:
	return Vector2(wrap_x(p.x), wrap_z(p.y))


static func is_canonical(pos: Vector3) -> bool:
	return pos.x >= MIN_X and pos.x < MAX_X and pos.z >= MIN_Z and pos.z < MAX_Z


## The lattice vector that brings `pos` back into the canonical rectangle (ZERO when inside).
## Always a whole multiple of WIDTH / HEIGHT, never a fraction, so nothing drifts.
static func seam_shift(pos: Vector3) -> Vector3:
	var kx := floori((pos.x - MIN_X) / WIDTH)
	var kz := floori((pos.z - MIN_Z) / HEIGHT)
	return Vector3(-float(kx) * WIDTH, 0.0, -float(kz) * HEIGHT)


static func _short(d: float, period: float) -> float:
	return fposmod(d + period * 0.5, period) - period * 0.5


## Shortest signed toroidal vector from `from` to `to` (y is the plain difference).
static func wrapped_delta(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(_short(to.x - from.x, WIDTH), to.y - from.y, _short(to.z - from.z, HEIGHT))


static func wrapped_delta_xz(from: Vector2, to: Vector2) -> Vector2:
	return Vector2(_short(to.x - from.x, WIDTH), _short(to.y - from.y, HEIGHT))


## Shortest toroidal 3D distance.
static func wrapped_distance(a: Vector3, b: Vector3) -> float:
	return wrapped_delta(a, b).length()


## Shortest toroidal ground (XZ) distance.
static func wrapped_distance_xz(a: Vector3, b: Vector3) -> float:
	var d := wrapped_delta(a, b)
	return Vector2(d.x, d.z).length()


## The copy of `pos` nearest to `anchor` (anchor + shortest delta).
static func nearest_image(anchor: Vector3, pos: Vector3) -> Vector3:
	return anchor + wrapped_delta(anchor, pos)


## Canonical chunk coordinates of any (possibly out-of-range) chunk.
static func wrap_chunk(cx: int, cz: int) -> Vector2i:
	return Vector2i(MIN_CHUNK + posmod(cx - MIN_CHUNK, CHUNKS_X), MIN_CHUNK + posmod(cz - MIN_CHUNK, CHUNKS_Z))


## World offset at which the canonical chunk is drawn to appear at raw chunk (cx, cz).
static func chunk_image_offset(cx: int, cz: int) -> Vector3:
	var c := wrap_chunk(cx, cz)
	@warning_ignore("integer_division")
	var kx := (cx - c.x) / CHUNKS_X
	@warning_ignore("integer_division")
	var kz := (cz - c.y) / CHUNKS_Z
	return Vector3(float(kx) * WIDTH, 0.0, float(kz) * HEIGHT)


## Raw (unwrapped) chunk under a world position, using the Frontier grid.
static func raw_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x - (MIN_X - float(MIN_CHUNK) * CHUNK_SIZE)) / CHUNK_SIZE)),
		int(floor((pos.z - (MIN_Z - float(MIN_CHUNK) * CHUNK_SIZE)) / CHUNK_SIZE)))


## Shortest toroidal chunk-grid distance squared (for nearest-first ordering).
static func chunk_dist2(a: Vector2i, b: Vector2i) -> int:
	var dx := posmod(b.x - a.x + HALF_CHUNKS, CHUNKS_X) - HALF_CHUNKS
	var dz := posmod(b.y - a.y + HALF_CHUNKS, CHUNKS_Z) - HALF_CHUNKS
	return dx * dx + dz * dz


## Bearing in degrees (0 = north / -Z, 90 = east / +X) along the shortest toroidal path.
static func bearing_deg(from: Vector3, to: Vector3) -> float:
	var d := wrapped_delta(from, to)
	return fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)
