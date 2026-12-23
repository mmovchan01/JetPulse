class_name ProceduralTextures
extends RefCounted

## Pure GDScript procedural ImageTexture generators. Zero binary assets required.


static func make_wood_texture(size: int = 256, seed_val: int = 101) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	for y: int in range(size):
		var plank_id: int = int(y / 64)
		var plank_shift: float = float(plank_id) * 0.37
		var seam: float = 1.0
		var local_y: int = y % 64
		if local_y == 0 or local_y == 63:
			seam = 0.55
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var v: float = float(y) / float(size)
			var grain: float = sin((v * 42.0 + sin(u * 9.0 + plank_shift) * 0.45) * TAU * 0.5)
			var fiber: float = sin(v * 180.0 + u * 12.0 + plank_shift * 3.0) * 0.5 + 0.5
			var n: float = rng.randf_range(-0.04, 0.04)
			var t: float = clampf(0.5 + grain * 0.25 + (fiber - 0.5) * 0.14 + n, 0.0, 1.0)
			var base_r: float = lerpf(0.28, 0.48, t) * seam
			var base_g: float = lerpf(0.18, 0.31, t) * seam
			var base_b: float = lerpf(0.10, 0.17, t) * seam
			img.set_pixel(x, y, Color(base_r, base_g, base_b, 1.0))
	return ImageTexture.create_from_image(img)


static func make_concrete_texture(size: int = 256, seed_val: int = 202) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	for y: int in range(size):
		var ty: float = float(y) / float(size)
		var grid_y: bool = (y % 128 == 0)
		for x: int in range(size):
			var tx: float = float(x) / float(size)
			var grid_x: bool = (x % 128 == 0)
			var wave: float = (sin(tx * 18.0) * cos(ty * 16.0) + sin((tx + ty) * 9.0)) * 0.04
			var speckle: float = rng.randf_range(-0.06, 0.06)
			var v: float = clampf(0.22 + wave + speckle, 0.10, 0.38)
			if grid_x or grid_y:
				v *= 0.72
			img.set_pixel(x, y, Color(v * 0.96, v * 0.98, v * 1.02, 1.0))
	return ImageTexture.create_from_image(img)


static func make_wall_texture(size: int = 256, seed_val: int = 303) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	for y: int in range(size):
		var fy: float = float(y) / float(size)
		var dado: bool = fy > 0.62
		for x: int in range(size):
			var n: float = rng.randf_range(-0.025, 0.025)
			if dado:
				var c: float = clampf(0.20 + n, 0.12, 0.30)
				img.set_pixel(x, y, Color(c * 0.88, c * 0.95, c * 0.92, 1.0))
			else:
				var c2: float = clampf(0.34 + n + sin(fy * 6.0) * 0.015, 0.22, 0.44)
				img.set_pixel(x, y, Color(c2 * 1.02, c2 * 0.98, c2 * 0.90, 1.0))
	return ImageTexture.create_from_image(img)


static func make_pegboard_texture(size: int = 256) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var gx: int = (x % 16) - 8
			var gy: int = (y % 16) - 8
			var d2: int = gx * gx + gy * gy
			if d2 <= 4:
				img.set_pixel(x, y, Color(0.06, 0.06, 0.07, 1.0))
			else:
				var shade: float = 0.23 + 0.02 * sin(float(y) * 0.08)
				img.set_pixel(x, y, Color(shade * 1.06, shade * 0.98, shade * 0.86, 1.0))
	return ImageTexture.create_from_image(img)
