class_name ProceduralTextures
extends RefCounted

## High-resolution seamless PBR texture loader backed by pre-baked 1024-class PNG assets
## in res://assets/textures/, with pure-GDScript fallback for procedural-only helpers
## (sky panorama, analog dial, contact shadow, water droplets, notebook).

static var _tex_cache: Dictionary = {}


static func load_asset(filename: String) -> ImageTexture:
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var res_path: String = "res://assets/textures/" + filename
	var tex: ImageTexture = null
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	elif ResourceLoader.exists(res_path):
		var r: Resource = load(res_path)
		if r is Texture2D:
			var img2: Image = (r as Texture2D).get_image()
			if img2 != null and not img2.is_empty():
				img2.generate_mipmaps()
				tex = ImageTexture.create_from_image(img2)
	if tex != null:
		_tex_cache[filename] = tex
	return tex


static func _hash2(ix: int, iy: int, seed_val: int) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


static func _value_noise(x: float, y: float, period: int, seed_val: int) -> float:
	var fx: float = floor(x)
	var fy: float = floor(y)
	var ix: int = posmod(int(fx), period)
	var iy: int = posmod(int(fy), period)
	var ix1: int = (ix + 1) % period
	var iy1: int = (iy + 1) % period
	var tx: float = x - fx
	var ty: float = y - fy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _hash2(ix, iy, seed_val)
	var b: float = _hash2(ix1, iy, seed_val)
	var c: float = _hash2(ix, iy1, seed_val)
	var d: float = _hash2(ix1, iy1, seed_val)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _fbm(u: float, v: float, base_freq: int, seed_val: int) -> float:
	var s: float = _value_noise(u * float(base_freq), v * float(base_freq), base_freq, seed_val) * 0.56
	s += _value_noise(u * float(base_freq * 2), v * float(base_freq * 2), base_freq * 2, seed_val + 17) * 0.28
	s += _value_noise(u * float(base_freq * 4), v * float(base_freq * 4), base_freq * 4, seed_val + 41) * 0.16
	return s


static func _height_to_normal_tex(heights: PackedFloat32Array, size: int, strength: float) -> ImageTexture:
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size * 3)
	var idx: int = 0
	for y: int in range(size):
		var ym: int = (y + size - 1) % size
		var yp: int = (y + 1) % size
		var row_ym: int = ym * size
		var row_yp: int = yp * size
		var row_y: int = y * size
		for x: int in range(size):
			var xm: int = (x + size - 1) % size
			var xp: int = (x + 1) % size
			var dx: float = (heights[row_y + xp] - heights[row_y + xm]) * strength
			var dy: float = (heights[row_yp + x] - heights[row_ym + x]) * strength
			var inv_len: float = 1.0 / sqrt(dx * dx + dy * dy + 1.0)
			data[idx] = clampi(int(((-dx * inv_len) * 0.5 + 0.5) * 255.0), 0, 255)
			data[idx + 1] = clampi(int(((-dy * inv_len) * 0.5 + 0.5) * 255.0), 0, 255)
			data[idx + 2] = clampi(int((inv_len * 0.5 + 0.5) * 255.0), 0, 255)
			idx += 3
	var img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)
	return ImageTexture.create_from_image(img)


static func _gray_to_tex(vals: PackedFloat32Array, size: int) -> ImageTexture:
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size)
	for i: int in range(size * size):
		data[i] = clampi(int(vals[i] * 255.0), 0, 255)
	var img: Image = Image.create_from_data(size, size, false, Image.FORMAT_L8, data)
	return ImageTexture.create_from_image(img)


static func make_wood_pbr(size: int = 256, seed_val: int = 101) -> Dictionary:
	var alb_a: ImageTexture = load_asset("wood_albedo.png")
	var nrm_a: ImageTexture = load_asset("wood_normal.png")
	var rgh_a: ImageTexture = load_asset("wood_rough.png")
	if alb_a != null and nrm_a != null and rgh_a != null:
		return {"albedo": alb_a, "normal": nrm_a, "roughness": rgh_a}
	# Warm honey-walnut 4-plank butcher block with warp rings, knots, dark gaps & oil sheen
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var knots: Array[Vector3] = [
		Vector3(size * 0.23, size * 0.14, 10.0),
		Vector3(size * 0.72, size * 0.39, 12.0),
		Vector3(size * 0.44, size * 0.67, 9.0),
		Vector3(size * 0.85, size * 0.88, 11.0),
	]
	var plank_h: float = float(size) / 4.0
	var p_idx: int = 0
	for y: int in range(size):
		var plank_id: int = clampi(int(float(y) / plank_h), 0, 3)
		var local_y: float = fmod(float(y), plank_h)
		var gap: float = clampf(absf(local_y - 1.5) / 2.6, 0.0, 1.0)
		var gap_dark: float = 0.28 + 0.72 * gap
		var plank_tint: float = 0.84 + _hash2(plank_id, 3, seed_val) * 0.28
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var warp: float = _fbm(u + float(plank_id) * 0.37, v * 2.2, 4, seed_val + plank_id * 11) * 18.0
			var knot_d: float = 0.0
			for kn: Vector3 in knots:
				var dx_k: float = (float(x) - kn.x) / 2.5
				var dy_k: float = float(y) - kn.y
				var d: float = sqrt(dx_k * dx_k + dy_k * dy_k)
				if d < kn.z * 3.8:
					warp += exp(-d / kn.z) * 16.0 * signf(dy_k)
					if d < kn.z:
						knot_d = maxf(knot_d, 1.0 - d / kn.z)
			var ring: float = pow(0.5 + 0.5 * sin((float(y) + warp) * 0.36), 4.5)
			var fine: float = (_value_noise(u * 22.0 + float(plank_id), v * 64.0, 64, seed_val + 9) - 0.5) * 0.16
			var stain: float = maxf(0.0, _fbm(u, v, 3, seed_val + 77) - 0.52) * 1.8
			var wval: float = plank_tint * (1.0 - ring * 0.30 + fine) * (1.0 - stain * 0.38) * (1.0 - knot_d * 0.52) * gap_dark
			var r: float = clampf(0.52 * wval, 0.08, 0.68)
			var gr: float = clampf(0.32 * wval, 0.05, 0.44)
			var b: float = clampf(0.18 * wval, 0.03, 0.26)
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(r * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(gr * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(b * 255.0), 0, 255)
			heights[p_idx] = clampf(ring * 0.25 + fine * 0.35 + gap * 0.85, 0.0, 1.0)
			roughs[p_idx] = clampf(0.58 + ring * 0.22 - stain * 0.26, 0.36, 0.90)
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 3.6),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_concrete_pbr(size: int = 256, seed_val: int = 202) -> Dictionary:
	var alb_a: ImageTexture = load_asset("concrete_albedo.png")
	var nrm_a: ImageTexture = load_asset("concrete_normal.png")
	var rgh_a: ImageTexture = load_asset("concrete_rough.png")
	if alb_a != null and nrm_a != null and rgh_a != null:
		return {"albedo": alb_a, "normal": nrm_a, "roughness": rgh_a}
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		var joint_y: bool = (y % 128 < 2)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var joint_x: bool = (x % 128 < 2)
			var base: float = _fbm(u, v, 4, seed_val)
			var fine: float = _fbm(u, v, 12, seed_val + 31)
			var speck: float = (_hash2(x, y, seed_val + 91) - 0.5) * 0.07
			# Organic dark floor cracks inspired by aged garage concrete
			var cw: float = absf(_fbm(u + 0.13, v + 0.29, 5, seed_val + 111) - 0.5)
			var cw2: float = absf(_fbm(u * 1.4 + 0.61, v * 0.9 + 0.17, 6, seed_val + 157) - 0.5)
			var is_crack: bool = (cw < 0.014) or (cw2 < 0.009)
			var val: float = clampf(lerpf(0.24, 0.44, base * 0.70 + fine * 0.30) + speck, 0.12, 0.50)
			var h: float = clampf(base * 0.6 + fine * 0.4 + speck * 0.5, 0.0, 1.0)
			var rgh: float = clampf(lerpf(0.62, 0.92, fine * 0.65 + base * 0.35), 0.38, 0.96)
			if base < 0.34:
				# Subtle oiled workshop patch
				val *= 0.74
				rgh *= 0.58
			if joint_x or joint_y or is_crack:
				val *= 0.32
				h = 0.06
				rgh = 0.96
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(val * 1.02 * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(val * 0.98 * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(val * 0.90 * 255.0), 0, 255)
			heights[p_idx] = h
			roughs[p_idx] = rgh
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 4.4),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_wall_pbr(size: int = 256, seed_val: int = 303) -> Dictionary:
	# Weathered industrial garage wall: warm cream aged lime-plaster upper + muted sage-olive green dado
	# with organic peeling paint patches revealing warm raw plaster underneath (matches reference!).
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		var is_dado: bool = v > 0.40
		var is_trim: bool = v > 0.388 and v <= 0.40
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var n: float = _fbm(u, v, 6, seed_val)
			var grit: float = _fbm(u, v, 16, seed_val + 47)
			var peel_field: float = _fbm(u * 1.1, v * 1.3, 4, seed_val + 193)
			var peel_edge: float = _fbm(u, v, 12, seed_val + 211)
			var raw_plaster_mask: float = peel_field + (peel_edge - 0.5) * 0.28
			var peeled_dado: bool = is_dado and raw_plaster_mask < 0.33
			var peeled_top: bool = (not is_dado and not is_trim) and raw_plaster_mask < 0.22
			var h: float = 0.68 + (grit - 0.5) * 0.24
			var rgh: float = clampf(0.88 + (grit - 0.5) * 0.14, 0.72, 0.98)
			var cr: float = 0.0
			var cg: float = 0.0
			var cb: float = 0.0
			if is_trim:
				cr = 0.12 + (n - 0.5) * 0.04
				cg = 0.15 + (n - 0.5) * 0.04
				cb = 0.12 + (n - 0.5) * 0.04
				h = 0.78
			elif peeled_dado or peeled_top:
				var pl: float = 0.30 + (n - 0.5) * 0.08 + (grit - 0.5) * 0.05
				cr = pl * 1.00
				cg = pl * 0.94
				cb = pl * 0.82
				h = 0.34 + (grit - 0.5) * 0.22
				rgh = 0.96
			elif is_dado:
				var d: float = 0.88 + (n - 0.5) * 0.22
				cr = 0.10 * d
				cg = 0.16 * d
				cb = 0.12 * d
				if raw_plaster_mask < 0.36:
					cr *= 0.55; cg *= 0.55; cb *= 0.55; h = 0.88
				rgh = 0.80 + (grit - 0.5) * 0.16
			else:
				var w_val: float = 0.31 + (n - 0.5) * 0.10 + (grit - 0.5) * 0.05
				var brick_row: int = int(y / 18)
				var b_mortar: bool = (y % 18 < 2) or (((x + (brick_row % 2) * 20) % 40) < 2)
				if b_mortar:
					w_val *= 0.78
					h = 0.50
				cr = w_val * 1.00
				cg = w_val * 0.95
				cb = w_val * 0.86
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(cr * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(cg * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(cb * 255.0), 0, 255)
			heights[p_idx] = h
			roughs[p_idx] = rgh
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 4.6),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_brick_pbr(size: int = 256, seed_val: int = 404) -> Dictionary:
	var alb_a: ImageTexture = load_asset("brick_albedo.png")
	var nrm_a: ImageTexture = load_asset("brick_normal.png")
	var rgh_a: ImageTexture = load_asset("brick_rough.png")
	if alb_a != null and nrm_a != null and rgh_a != null:
		return {"albedo": alb_a, "normal": nrm_a, "roughness": rgh_a}
	# Warm weathered terracotta red brick wall (matches right wall in reference!)
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var bh: int = 16
	var bw: int = 38
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		var row: int = int(y / bh)
		var ly: int = y % bh
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var ox: int = (x + (row % 2) * (bw / 2)) % size
			var lx: int = ox % bw
			var col_id: int = int(ox / bw)
			var mortar: bool = ly < 2 or lx < 2
			var n: float = _fbm(u, v, 10, seed_val)
			var bvar: float = 0.78 + _hash2(col_id, row, seed_val + 13) * 0.44
			var cr: float = 0.0
			var cg: float = 0.0
			var cb: float = 0.0
			var h: float = 0.80 + (n - 0.5) * 0.18
			var rgh: float = 0.88
			if mortar:
				cr = 0.24 + (n - 0.5) * 0.06
				cg = 0.21 + (n - 0.5) * 0.05
				cb = 0.18 + (n - 0.5) * 0.05
				h = 0.22
				rgh = 0.96
			else:
				cr = clampf(0.36 * bvar + (n - 0.5) * 0.08, 0.16, 0.52)
				cg = clampf(0.15 * bvar + (n - 0.5) * 0.05, 0.07, 0.26)
				cb = clampf(0.11 * bvar + (n - 0.5) * 0.04, 0.05, 0.20)
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(cr * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(cg * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(cb * 255.0), 0, 255)
			heights[p_idx] = h
			roughs[p_idx] = rgh
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 4.8),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_pegboard_pbr(size: int = 128) -> Dictionary:
	var alb_a: ImageTexture = load_asset("pegboard_albedo.png")
	var nrm_a: ImageTexture = load_asset("pegboard_normal.png")
	if alb_a != null and nrm_a != null:
		return {"albedo": alb_a, "normal": nrm_a}
	# Tactile kraft-tan masonite pegboard (#9c7a52) with sunlit lower-rim bevel around dark recessed holes
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		for x: int in range(size):
			var gx: int = (x % 16) - 8
			var gy: int = (y % 16) - 8
			var d2: int = gx * gx + gy * gy
			var d2_rim: int = gx * gx + (gy - 1) * (gy - 1)
			var idx3: int = p_idx * 3
			if d2 <= 5:
				alb[idx3] = 16
				alb[idx3 + 1] = 11
				alb[idx3 + 2] = 8
				heights[p_idx] = 0.04
			elif d2_rim <= 9 and gy >= 0:
				alb[idx3] = 168
				alb[idx3 + 1] = 136
				alb[idx3 + 2] = 98
				heights[p_idx] = 0.98
			elif d2 <= 9:
				alb[idx3] = 74
				alb[idx3 + 1] = 56
				alb[idx3 + 2] = 38
				heights[p_idx] = 0.55
			else:
				var speck: int = int((_hash2(x, y, 701) - 0.5) * 20.0)
				alb[idx3] = clampi(142 + speck, 108, 174)
				alb[idx3 + 1] = clampi(108 + speck, 78, 138)
				alb[idx3 + 2] = clampi(72 + speck, 50, 98)
				heights[p_idx] = 0.88 + float(speck) * 0.003
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 5.0),
	}


static func make_scratch_roughness(size: int = 256, seed_val: int = 444) -> ImageTexture:
	var tex: ImageTexture = load_asset("metal_scratch_rough.png")
	if tex != null:
		return tex
	# Anisotropic micro-scratches & oily smudges — kills flat CGI look on steel/brass/aluminum!
	var vals: PackedFloat32Array = PackedFloat32Array()
	vals.resize(size * size)
	for y: int in range(size):
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var smudge: float = _fbm(u, v, 4, seed_val)
			vals[y * size + x] = clampf(lerpf(0.32, 0.72, smudge), 0.16, 0.92)
	# Fine directional streaks
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val + 19
	for _i: int in range(380):
		var px: float = rng.randf() * float(size)
		var py: float = rng.randf() * float(size)
		var ang: float = rng.randf_range(-0.22, 0.22) + (1.5708 if rng.randf() < 0.22 else 0.0)
		var ln: int = rng.randi_range(6, 36)
		var val: float = 0.78 if rng.randf() < 0.6 else 0.20
		var dx: float = cos(ang)
		var dy: float = sin(ang)
		for s: int in range(ln):
			var ix: int = posmod(int(px + dx * float(s)), size)
			var iy: int = posmod(int(py + dy * float(s)), size)
			vals[iy * size + ix] = lerpf(vals[iy * size + ix], val, 0.55)
	return _gray_to_tex(vals, size)


static func make_ceramic_tile_pbr(size: int = 256, seed_val: int = 515) -> Dictionary:
	var alb_a: ImageTexture = load_asset("tile_albedo.png")
	var nrm_a: ImageTexture = load_asset("tile_normal.png")
	if alb_a != null and nrm_a != null:
		return {"albedo": alb_a, "normal": nrm_a}
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var n: float = _fbm(u, v, 5, seed_val)
			var dx: float = u - 0.5
			var dy: float = v - 0.5
			var r_dist: float = sqrt(dx * dx + dy * dy)
			var scorch: float = maxf(0.0, 1.0 - r_dist * 2.2) * 0.12
			var cr: float = 0.39 + (n - 0.5) * 0.09 - scorch
			var cg: float = 0.40 + (n - 0.5) * 0.09 - scorch * 1.05
			var cb: float = 0.41 + (n - 0.5) * 0.09 - scorch * 1.1
			# Subtle slate mineral speckles
			var h: float = _hash2(x, y, seed_val + 83)
			if h > 0.985:
				cr *= 0.58; cg *= 0.56; cb *= 0.52
			elif h > 0.965:
				cr *= 0.78; cg *= 0.77; cb *= 0.74
			# Subtle glazed edge bevel darken
			var edge: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			var bevel: float = clampf(edge / 0.035, 0.72, 1.0)
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(cr * bevel * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(cg * bevel * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(cb * bevel * 255.0), 0, 255)
			heights[p_idx] = 0.5 + (n - 0.5) * 0.15 + bevel * 0.4
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 1.8),
	}


static func make_contact_shadow_texture(size: int = 128) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep_f(0.18, 0.98, r), 0.0, 1.0) * 0.68
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	return ImageTexture.create_from_image(img)


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func make_ruler_texture(w: int = 512, h: int = 48) -> ImageTexture:
	var tex: ImageTexture = load_asset("ruler_30cm.png")
	if tex != null:
		return tex
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = Color(0.86, 0.68, 0.22)
			var cm_pos: float = float(x) / float(w) * 30.0
			var frac: float = absf(cm_pos - roundf(cm_pos))
			if frac < 0.045:
				var cm_i: int = int(roundf(cm_pos))
				var tick_h: int = 24 if (cm_i % 10 == 0) else (16 if (cm_i % 5 == 0) else 10)
				if y < tick_h:
					c = Color(0.10, 0.09, 0.07)
			if y == 0 or y == h - 1:
				c = Color(0.56, 0.42, 0.12)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_notebook_texture(w: int = 192, h: int = 256) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var grain: float = (_hash2(x, y, 717) - 0.5) * 0.03
			var c: Color = Color(0.90 + grain, 0.87 + grain, 0.80 + grain)
			if y > 26 and (y % 14 == 0):
				c = Color(0.58, 0.70, 0.82)
			# Margin red line
			if x == 22:
				c = Color(0.76, 0.36, 0.32)
			# Hand-drawn blue ink jam-jar sketch near bottom
			if x >= 60 and x <= 132 and (abs(y - 140) <= 1 or abs(y - 224) <= 1):
				c = Color(0.14, 0.24, 0.52)
			if y >= 140 and y <= 224 and (abs(x - 60) <= 1 or abs(x - 132) <= 1):
				c = Color(0.14, 0.24, 0.52)
			if y >= 132 and y <= 140 and x >= 68 and x <= 124 and (abs(y - 132) <= 1 or abs(x - 68) <= 1 or abs(x - 124) <= 1):
				c = Color(0.14, 0.24, 0.52)
			# Ink note bars
			if (y >= 46 and y <= 49 and x >= 30 and x <= 152 and (x % 7 < 4)) or (y >= 74 and y <= 77 and x >= 30 and x <= 162 and (x % 6 < 4)) or (y >= 102 and y <= 105 and x >= 30 and x <= 138 and (x % 8 < 5)):
				c = Color(0.16, 0.26, 0.54)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_jam_label_texture(w: int = 128, h: int = 96) -> ImageTexture:
	var tex: ImageTexture = load_asset("jam_label.png")
	if tex != null:
		return tex
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = Color(0.88, 0.84, 0.75)
			if x < 5 or x >= w - 5 or y < 5 or y >= h - 5:
				c = Color(0.56, 0.16, 0.14)
			elif x < 9 or x >= w - 9 or y < 9 or y >= h - 9:
				c = Color(0.84, 0.66, 0.26)
			# Red berry emblem center
			var dx: float = float(x) - float(w) * 0.5
			var dy: float = float(y) - float(h) * 0.45
			if dx * dx + dy * dy < 160.0:
				c = Color(0.68, 0.14, 0.14)
			elif y > 68 and y < 74 and x > 22 and x < w - 22 and (x % 8 < 5):
				c = Color(0.22, 0.18, 0.14)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_droplet_texture(size: int = 128) -> ImageTexture:
	# Condensation alpha speckle map for inside glass jar wall
	var img: Image = Image.create(size, size, false, Image.FORMAT_L8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 889
	for _i: int in range(420):
		var cx: int = rng.randi_range(0, size - 1)
		var cy: int = rng.randi_range(0, size - 1)
		var r: int = rng.randi_range(1, 3)
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var d2: float = float(dx * dx + dy * dy) / float(r * r + 1)
				if d2 < 1.0:
					var ix: int = posmod(cx + dx, size)
					var iy: int = posmod(cy + dy, size)
					var lum: float = (1.0 - d2) * 0.85
					img.set_pixel(ix, iy, Color(lum, lum, lum))
	return ImageTexture.create_from_image(img)


static func make_green_mat_texture(size: int = 256) -> ImageTexture:
	var tex: ImageTexture = load_asset("green_mat_albedo.png")
	if tex != null:
		return tex
	# Matte green craft/cutting mat with crisp pale alignment markings & target circle
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	for y: int in range(size):
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var grit: float = (_hash2(x, y, 613) - 0.5) * 0.03
			var c: Color = Color(0.18 + grit, 0.30 + grit, 0.17 + grit)
			# Outer hairline frame
			if x == 10 or x == size - 11 or y == 10 or y == size - 11:
				c = Color(0.66, 0.72, 0.56)
			# Fine metric grid
			elif (x > 10 and x < size - 11 and y > 10 and y < size - 11) and ((x % 32 == 0) or (y % 32 == 0)):
				c = c.lerp(Color(0.55, 0.66, 0.48), 0.28)
			# Center target ring for stand placement
			var dx: float = u - 0.5
			var dy: float = v - 0.5
			var r: float = sqrt(dx * dx + dy * dy)
			if absf(r - 0.19) < 0.008 or absf(r - 0.25) < 0.004:
				c = Color(0.76, 0.80, 0.64)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_analog_dial_texture(size: int = 96) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var cx: float = float(size) * 0.5
	var cy: float = float(size) * 0.65
	for y: int in range(size):
		for x: int in range(size):
			var c: Color = Color(0.86, 0.83, 0.75)
			if x < 4 or x >= size - 4 or y < 4 or y >= size - 4:
				c = Color(0.12, 0.12, 0.13)
			else:
				var dx: float = float(x) - cx
				var dy: float = float(y) - cy
				var r: float = sqrt(dx * dx + dy * dy)
				var ang: float = atan2(dy, dx)
				if absf(r - float(size) * 0.34) < 1.3 and ang < -0.35 and ang > -2.78:
					c = Color(0.18, 0.18, 0.20)
				if r > float(size) * 0.29 and r < float(size) * 0.38 and ang < -0.35 and ang > -2.78:
					var tick: float = absf(sin(ang * 10.0))
					if tick < 0.08:
						c = Color(0.76, 0.18, 0.14) if ang > -1.0 else Color(0.12, 0.12, 0.14)
				# Needle pointing at ~12V mid-range
				var nd_ang: float = -1.92
				var proj: float = dx * cos(nd_ang) + dy * sin(nd_ang)
				var perp: float = absf(-dx * sin(nd_ang) + dy * cos(nd_ang))
				if proj > 0.0 and proj < float(size) * 0.36 and perp < 1.3:
					c = Color(0.82, 0.18, 0.12)
				if r < 5.0:
					c = Color(0.14, 0.14, 0.16)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_reagent_label_texture(stripe_col: Color, w: int = 128, h: int = 64) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = Color(0.84, 0.80, 0.72)
			if y < 12 or y >= h - 10:
				c = stripe_col
			elif y > 22 and y < 30 and x > 18 and x < w - 18 and (x % 9 < 5):
				c = Color(0.14, 0.14, 0.16)
			elif y > 36 and y < 42 and x > 28 and x < w - 28 and (x % 7 < 4):
				c = Color(0.32, 0.30, 0.28)
			if x < 2 or x >= w - 2:
				c = Color(0.45, 0.42, 0.36)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_calendar_texture(w: int = 128, h: int = 160) -> ImageTexture:
	var tex: ImageTexture = load_asset("calendar.png")
	if tex != null:
		return tex
	# Classic red-header Russian garage wall calendar («НОЯБРЬ» prop from reference!)
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = Color(0.84, 0.82, 0.76)
			if y < 38:
				c = Color(0.62, 0.16, 0.14)
				if y > 14 and y < 26 and x > 22 and x < w - 22 and (x % 8 < 5):
					c = Color(0.95, 0.92, 0.88)
			else:
				var gx: int = (x - 12) % 16
				var gy: int = (y - 48) % 18
				if x >= 12 and x <= w - 12 and y >= 48 and y <= h - 14 and gx >= 3 and gx <= 11 and gy >= 4 and gy <= 11:
					c = Color(0.68, 0.18, 0.16) if (x > w - 42) else Color(0.24, 0.24, 0.26)
			if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
				c = Color(0.32, 0.28, 0.24)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_test_mat_pbr(size: int = 256) -> Dictionary:
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var dx: float = (u - 0.5) * 2.0
			var dy: float = (v - 0.5) * 2.0
			var r_dist: float = sqrt(dx * dx + dy * dy)
			var grid_fine: bool = (x % 16 == 0) or (y % 16 == 0)
			var grid_major: bool = (x % 64 == 0) or (y % 64 == 0)
			var noise_v: float = (_hash2(x, y, 811) - 0.5) * 0.04
			var cr: float = 0.13 + noise_v
			var cg: float = 0.15 + noise_v
			var cb: float = 0.17 + noise_v
			if grid_major:
				cr = 0.25; cg = 0.30; cb = 0.34
			elif grid_fine:
				cr = 0.17; cg = 0.20; cb = 0.23
			# Subtle heat-scorch ring under test stand center
			var scorch: float = maxf(0.0, 1.0 - r_dist * 1.9)
			cr *= 1.0 - scorch * 0.42
			cg *= 1.0 - scorch * 0.48
			cb *= 1.0 - scorch * 0.50
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(cr * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(cg * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(cb * 255.0), 0, 255)
			heights[p_idx] = 0.35 if grid_fine else (0.5 + noise_v * 2.0)
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 1.8),
	}


static func make_brushed_metal_normal(size: int = 128) -> ImageTexture:
	var tex: ImageTexture = load_asset("metal_brushed_normal.png")
	if tex != null:
		return tex
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	for y: int in range(size):
		var row_v: float = _hash2(0, y, 919)
		for x: int in range(size):
			heights[y * size + x] = row_v * 0.65 + _hash2(x, y, 929) * 0.35
	return _height_to_normal_tex(heights, size, 2.2)


static func make_workshop_sky_texture(w: int = 256, h: int = 128) -> ImageTexture:
	# Golden-hour garage IBL sky: warm sunset window left (-X), cozy tungsten lamp overhead, slate-blue shadows.
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAF)
	for y: int in range(h):
		var theta: float = (float(y) + 0.5) / float(h) * PI
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		for x: int in range(w):
			var phi: float = (float(x) + 0.5) / float(w) * TAU
			var dx: float = sin_t * cos(phi)
			var dy: float = cos_t
			var dz: float = sin_t * sin(phi)

			# Deep twilight slate zenith -> warm dusty peach horizon
			var horizon_t: float = pow(1.0 - clampf(absf(dy), 0.0, 1.0), 2.8)
			var col: Color = Color(0.08, 0.11, 0.17).lerp(Color(0.28, 0.20, 0.14), horizon_t)
			if dy < -0.05:
				col = Color(0.07, 0.055, 0.045)
			# Golden-hour sunset window glow from left (-X)
			var d_win: float = maxf(0.0, dx * -0.92 + dy * 0.20 + dz * -0.25)
			var win_glow: float = pow(d_win, 10.0) * 4.8 + pow(d_win, 3.0) * 0.65
			# Warm amber pendant/desk lamp overhead
			var d_warm: float = maxf(0.0, dx * 0.15 + dy * 0.88 + dz * -0.45)
			var warm_spot: float = pow(d_warm, 14.0) * 5.2 + pow(d_warm, 3.5) * 0.48
			# Subtle cool sky bounce right (+X)
			var d_cool: float = maxf(0.0, dx * 0.85 + dy * 0.35 + dz * 0.25)
			var cool_fill: float = pow(d_cool, 8.0) * 1.1

			var r: float = col.r + win_glow * 1.05 + warm_spot * 1.00 + cool_fill * 0.42
			var g: float = col.g + win_glow * 0.68 + warm_spot * 0.72 + cool_fill * 0.56
			var b: float = col.b + win_glow * 0.34 + warm_spot * 0.38 + cool_fill * 0.82
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	return ImageTexture.create_from_image(img)


static func make_crt_oscilloscope_texture(w: int = 256, h: int = 160) -> ImageTexture:
	var tex: ImageTexture = load_asset("crt_oscilloscope.png")
	if tex != null:
		return tex
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var border: bool = x < 4 or x >= w - 4 or y < 4 or y >= h - 4
			var gx: bool = (x % 32 == 0)
			var gy: bool = (y % 32 == 0)
			var mid_x: bool = abs(x - w / 2) <= 0
			var mid_y: bool = abs(y - h / 2) <= 0
			var c: Color = Color(0.02, 0.09, 0.07)
			if gx or gy:
				c = Color(0.06, 0.20, 0.15)
			if mid_x or mid_y:
				c = Color(0.09, 0.29, 0.22)
			# Bright phosphor Helmholtz sine wave
			var u: float = float(x) / float(w)
			var wave_y: float = float(h) * 0.5 - sin(u * TAU * 3.0) * float(h) * 0.27
			var dist: float = absf(float(y) - wave_y)
			if dist < 2.2:
				c = c.lerp(Color(0.28, 1.0, 0.62), 1.0 - dist / 2.2)
			# Secondary cyan harmonic wave
			var wave2_y: float = float(h) * 0.5 - sin(u * TAU * 3.0 - 0.85) * float(h) * 0.17
			var dist2: float = absf(float(y) - wave2_y)
			if dist2 < 1.8:
				c = c.lerp(Color(0.95, 0.68, 0.22), (1.0 - dist2 / 1.8) * 0.85)
			if border:
				c = Color(0.01, 0.03, 0.02)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_schematic_board_texture(w: int = 256, h: int = 160) -> ImageTexture:
	var tex: ImageTexture = load_asset("schematic_poster.png")
	if tex != null:
		return tex
	# Aged vintage cream engineering poster («ПУЛЬСИРУЮЩИЙ ВРД» look from reference!)
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		var v: float = float(y) / float(h)
		for x: int in range(w):
			var u: float = float(x) / float(w)
			var grain: float = (_hash2(x, y, 313) - 0.5) * 0.04
			var c: Color = Color(0.80 + grain, 0.76 + grain, 0.68 + grain)
			# Subtle aged yellowing around paper edges
			var edge: float = maxf(maxf(0.0, 0.14 - u), maxf(0.0, u - 0.86)) + maxf(maxf(0.0, 0.12 - v), maxf(0.0, v - 0.88))
			c = c.lerp(Color(0.62, 0.56, 0.45), clampf(edge * 3.0, 0.0, 0.65))
			# Thin drafting border
			if x == 6 or x == w - 7 or y == 6 or y == h - 7:
				c = Color(0.18, 0.18, 0.20)
			# Dark ink header bar ticks
			if v > 0.10 and v < 0.16 and u > 0.22 and u < 0.78 and (x % 9 < 5):
				c = Color(0.18, 0.18, 0.20)
			# Classic ink Helmholtz resonator cross-section drawing
			var cham_l: bool = absf(u - 0.18) < 0.008 and v >= 0.29 and v <= 0.72
			var cham_r: bool = absf(u - 0.50) < 0.008 and ((v >= 0.29 and v <= 0.43) or (v >= 0.58 and v <= 0.72))
			var cham_tb: bool = (absf(v - 0.29) < 0.011 or absf(v - 0.72) < 0.011) and u >= 0.18 and u <= 0.50
			var neck_tb: bool = (absf(v - 0.43) < 0.011 or absf(v - 0.58) < 0.011) and u >= 0.50 and u <= 0.76
			if cham_l or cham_r or cham_tb or neck_tb:
				c = Color(0.14, 0.15, 0.17)
			# Center axis dashed line
			if absf(v - 0.505) < 0.005 and u >= 0.14 and u <= 0.88 and (x % 10 < 5):
				c = Color(0.32, 0.30, 0.28)
			# Warm orange-rust pressure pulse wave ink
			if u >= 0.21 and u <= 0.88:
				var wy: float = 0.505 - sin((u - 0.21) * 28.0) * 0.11
				if absf(v - wy) < 0.012:
					c = Color(0.76, 0.34, 0.14)
			# Footer caption ruler
			if v >= 0.82 and v <= 0.86 and u >= 0.18 and u <= 0.82 and (x % 12 < 7):
				c = Color(0.28, 0.26, 0.24)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_can_band_texture(base_col: Color, accent_col: Color, w: int = 256, h: int = 128) -> ImageTexture:
	var tex: ImageTexture = load_asset("can_al.png" if accent_col.b > accent_col.r else "can_steel.png")
	if tex != null:
		return tex
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		var v: float = float(y) / float(h)
		for x: int in range(w):
			var c: Color = base_col
			var grain: float = (_hash2(x, y, 505) - 0.5) * 0.06
			if v > 0.36 and v < 0.66:
				c = accent_col
				if absf(v - 0.39) < 0.018 or absf(v - 0.63) < 0.018:
					c = Color(0.92, 0.94, 0.96)
			img.set_pixel(x, y, Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain, 0.0, 1.0), clampf(c.b + grain, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


# Backwards-compatible wrappers for preserved Stage 0 workshop
static func make_wood_texture(size: int = 256, seed_val: int = 101) -> ImageTexture:
	return make_wood_pbr(size, seed_val)["albedo"]


static func make_concrete_texture(size: int = 256, seed_val: int = 202) -> ImageTexture:
	return make_concrete_pbr(size, seed_val)["albedo"]


static func make_wall_texture(size: int = 256, seed_val: int = 303) -> ImageTexture:
	return make_wall_pbr(size, seed_val)["albedo"]


static func make_pegboard_texture(size: int = 128) -> ImageTexture:
	return make_pegboard_pbr(size)["albedo"]
