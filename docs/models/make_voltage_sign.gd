extends SceneTree
## Draws the high-voltage warning sign (yellow triangle, black border, black lightning bolt)
## used on the circuit breaker: assets/textures/high_voltage_sign.png.
##
## Run from the project folder (docs/ is ignored by Godot, so pass the full path):
##   godot --headless --path . --script "$(pwd)/docs/models/make_voltage_sign.gd"
## then run `godot --headless --path . --import` and commit the PNG and its .import file.

const SIZE: int = 256
const SAMPLES: int = 4  # 4x4 supersampling per pixel for smooth edges
const OUT_PATH: String = "res://assets/textures/high_voltage_sign.png"
const YELLOW: Color = Color(0.96, 0.77, 0.0)
const BLACK: Color = Color(0.07, 0.07, 0.07)
const BORDER: float = 20.0


func _init() -> void:
	var outer: PackedVector2Array = PackedVector2Array([
		Vector2(128, 14), Vector2(6, 226), Vector2(250, 226)])
	var inner: PackedVector2Array = _shrink(outer, BORDER)
	var bolt: PackedVector2Array = PackedVector2Array([
		Vector2(146, 78), Vector2(104, 152), Vector2(128, 152), Vector2(112, 198),
		Vector2(158, 128), Vector2(134, 128), Vector2(156, 78)])

	var image: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var step: float = 1.0 / SAMPLES
	for y: int in SIZE:
		for x: int in SIZE:
			var sum: Color = Color(0, 0, 0, 0)
			var hits: int = 0
			for sy: int in SAMPLES:
				for sx: int in SAMPLES:
					var p: Vector2 = Vector2(x + (sx + 0.5) * step, y + (sy + 0.5) * step)
					if not Geometry2D.is_point_in_polygon(p, outer):
						continue
					hits += 1
					var c: Color = BLACK
					if Geometry2D.is_point_in_polygon(p, inner) and not Geometry2D.is_point_in_polygon(p, bolt):
						c = YELLOW
					sum += c
			if hits == 0:
				image.set_pixel(x, y, Color(BLACK, 0.0))
			else:
				var c: Color = sum / float(hits)
				c.a = float(hits) / float(SAMPLES * SAMPLES)
				image.set_pixel(x, y, c)
	var err: Error = image.save_png(ProjectSettings.globalize_path(OUT_PATH))
	print("saved ", OUT_PATH, " err=", err)
	quit()


## Moves every edge of a triangle inwards by `amount` pixels (scales it about its incenter).
func _shrink(tri: PackedVector2Array, amount: float) -> PackedVector2Array:
	var a: float = tri[1].distance_to(tri[2])
	var b: float = tri[0].distance_to(tri[2])
	var c: float = tri[0].distance_to(tri[1])
	var incenter: Vector2 = (tri[0] * a + tri[1] * b + tri[2] * c) / (a + b + c)
	var s: float = 0.5 * (a + b + c)
	var area: float = absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) * 0.5
	var inradius: float = area / s
	var k: float = (inradius - amount) / inradius
	var out: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in tri:
		out.append(incenter + (v - incenter) * k)
	return out
