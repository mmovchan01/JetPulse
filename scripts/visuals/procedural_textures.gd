class_name ProceduralTextures
extends RefCounted

## Fast pure-GDScript procedural PBR texture generator (albedo + normal + roughness),
## equirectangular workshop IBL sky panorama, schematic chalkboard, and CRT oscilloscope screen.
## Uses PackedByteArray for crisp high-contrast output with near-instant startup.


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
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var p_idx: int = 0
	for y: int in range(size):
		var plank_h: int = size / 6
		var plank_id: int = int(y / plank_h)
		var local_y: int = y % plank_h
		var seam: float = 0.25 if (local_y == 0 or local_y == plank_h - 1) else (0.72 if (local_y == 1 or local_y == plank_h - 2) else 1.0)
		var plank_tint: float = 0.86 + _hash2(plank_id, 3, seed_val) * 0.28
		var v: float = float(y) / float(size)
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var warp: float = _fbm(u, v, 4, seed_val + plank_id * 11)
			var rings: float = sin((v * 22.0 + warp * 5.2 + float(plank_id) * 1.7) * TAU) * 0.5 + 0.5
			var streak: float = _value_noise(u * 6.0 + float(plank_id), v * 64.0, 64, seed_val + 9)
			var grit: float = _hash2(x, y, seed_val + 53) * 0.08
			var g: float = clampf(rings * 0.55 + streak * 0.35 + grit, 0.0, 1.0)
			# Subtle workbench wear/oil patch darkening
			var wear: float = _fbm(u, v, 3, seed_val + 77)
			var oil: float = lerpf(0.76, 1.08, wear)
			var r: float = lerpf(0.24, 0.49, g) * plank_tint * seam * oil
			var gr: float = lerpf(0.14, 0.31, g) * plank_tint * seam * oil
			var b: float = lerpf(0.07, 0.16, g) * plank_tint * seam * oil
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(r * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(gr * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(b * 255.0), 0, 255)
			heights[p_idx] = (g * 0.65 + 0.35) * seam
			roughs[p_idx] = clampf(lerpf(0.36, 0.68, 1.0 - g * 0.55) * (0.85 if wear < 0.42 else 1.05), 0.25, 0.90)
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 3.2),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_concrete_pbr(size: int = 256, seed_val: int = 202) -> Dictionary:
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
			var speck: float = (_hash2(x, y, seed_val + 91) - 0.5) * 0.08
			var val: float = clampf(lerpf(0.16, 0.31, base * 0.72 + fine * 0.28) + speck, 0.08, 0.40)
			var h: float = clampf(base * 0.6 + fine * 0.4 + speck * 0.5, 0.0, 1.0)
			var rgh: float = clampf(lerpf(0.56, 0.90, fine * 0.7 + base * 0.3), 0.35, 0.95)
			if base < 0.33:
				# Subtle polished workshop oil scuff
				val *= 0.76
				rgh *= 0.62
			if joint_x or joint_y:
				val *= 0.42
				h = 0.08
				rgh = 0.95
			var idx3: int = p_idx * 3
			alb[idx3] = clampi(int(val * 0.95 * 255.0), 0, 255)
			alb[idx3 + 1] = clampi(int(val * 0.98 * 255.0), 0, 255)
			alb[idx3 + 2] = clampi(int(val * 1.04 * 255.0), 0, 255)
			heights[p_idx] = h
			roughs[p_idx] = rgh
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 3.8),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_wall_pbr(size: int = 256, seed_val: int = 303) -> Dictionary:
	var alb: PackedByteArray = PackedByteArray()
	alb.resize(size * size * 3)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	var roughs: PackedFloat32Array = PackedFloat32Array()
	roughs.resize(size * size)
	var block_h: int = 32
	var block_w: int = 64
	var p_idx: int = 0
	for y: int in range(size):
		var v: float = float(y) / float(size)
		var row: int = int(y / block_h)
		var ly: int = y % block_h
		var is_dado: bool = v > 0.60
		var is_stripe: bool = v > 0.585 and v <= 0.60
		for x: int in range(size):
			var u: float = float(x) / float(size)
			var ox: int = (x + (row % 2) * (block_w / 2)) % size
			var lx: int = ox % block_w
			var mortar: bool = ly < 2 or lx < 2
			var n: float = _fbm(u, v, 8, seed_val)
			var block_var: float = 0.92 + _hash2(int(ox / block_w), row, seed_val + 7) * 0.16
			var h: float = 0.65 + (n - 0.5) * 0.25
			var rgh: float = clampf(0.76 + (n - 0.5) * 0.22, 0.55, 0.96)
			var cr: float = 0.0
			var cg: float = 0.0
			var cb: float = 0.0
			if is_stripe:
				cr = 0.58
				cg = 0.44
				cb = 0.18
				rgh = 0.50
			elif is_dado:
				var d: float = (0.19 + (n - 0.5) * 0.06) * block_var
				cr = d * 0.84
				cg = d * 0.96
				cb = d * 1.02
				rgh = 0.62
			else:
				var w: float = (0.35 + (n - 0.5) * 0.09) * block_var
				cr = w * 1.02
				cg = w * 0.98
				cb = w * 0.90
			if mortar and not is_stripe:
				cr *= 0.62
				cg *= 0.62
				cb *= 0.62
				h = 0.18
				rgh = 0.95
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
		"normal": _height_to_normal_tex(heights, size, 4.2),
		"roughness": _gray_to_tex(roughs, size),
	}


static func make_pegboard_pbr(size: int = 128) -> Dictionary:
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
			var idx3: int = p_idx * 3
			if d2 <= 4:
				alb[idx3] = 12
				alb[idx3 + 1] = 13
				alb[idx3 + 2] = 16
				heights[p_idx] = 0.05
			elif d2 <= 9:
				alb[idx3] = 42
				alb[idx3 + 1] = 46
				alb[idx3 + 2] = 52
				heights[p_idx] = 0.55
			else:
				var speck: int = int((_hash2(x, y, 701) - 0.5) * 14.0)
				alb[idx3] = clampi(62 + speck, 40, 88)
				alb[idx3 + 1] = clampi(66 + speck, 44, 92)
				alb[idx3 + 2] = clampi(72 + speck, 48, 98)
				heights[p_idx] = 0.90
			p_idx += 1
	var alb_img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGB8, alb)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_to_normal_tex(heights, size, 5.0),
	}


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
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(size * size)
	for y: int in range(size):
		var row_v: float = _hash2(0, y, 919)
		for x: int in range(size):
			heights[y * size + x] = row_v * 0.65 + _hash2(x, y, 929) * 0.35
	return _height_to_normal_tex(heights, size, 2.2)


static func make_workshop_sky_texture(w: int = 256, h: int = 128) -> ImageTexture:
	# Equirectangular synthetic workshop reflection map (bright warm pendant + cool strip + dark walls)
	# Gives metals, glass, brass, copper, and varnished wood gorgeous realistic specular highlights!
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

			# Base industrial ambient shell
			var col: Color = Color(0.09, 0.11, 0.15)
			if dy < 0.0:
				col = Color(0.07, 0.06, 0.05) # dark floor bounce
			# Warm tungsten pendant light hotspot overhead-front
			var d_warm: float = maxf(0.0, dx * 0.05 + dy * 0.90 + dz * -0.43)
			var warm_spot: float = pow(d_warm, 14.0) * 6.5 + pow(d_warm, 3.0) * 0.55
			# Cool fluorescent shop strip light behind/above
			var d_cool: float = maxf(0.0, dx * 0.45 + dy * 0.72 + dz * 0.52)
			var cool_strip: float = pow(d_cool, 10.0) * 3.8 + pow(d_cool, 3.0) * 0.35
			# Cool night window rectangle on right (+X)
			var d_win: float = maxf(0.0, dx * 0.95 + dy * 0.22 + dz * -0.15)
			var win_glow: float = pow(d_win, 18.0) * 3.2

			var r: float = col.r + warm_spot * 1.00 + cool_strip * 0.65 + win_glow * 0.38
			var g: float = col.g + warm_spot * 0.80 + cool_strip * 0.82 + win_glow * 0.58
			var b: float = col.b + warm_spot * 0.50 + cool_strip * 1.00 + win_glow * 1.00
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	return ImageTexture.create_from_image(img)


static func make_crt_oscilloscope_texture(w: int = 256, h: int = 160) -> ImageTexture:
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
	# Bold blueprint chalkboard diagram of Helmholtz cavity + neck + pressure wave
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = Color(0.05, 0.11, 0.18)
			if x % 20 == 0 or y % 20 == 0:
				c = Color(0.09, 0.18, 0.28)
			# Crisp double blueprint border
			if x == 6 or x == w - 7 or y == 6 or y == h - 7 or x == 7 or x == w - 8 or y == 7 or y == h - 8:
				c = Color(0.56, 0.80, 0.96)
			# Thick Helmholtz resonator silhouette (chamber + narrow neck)
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			var cham_l: bool = absf(u - 0.18) < 0.008 and v >= 0.24 and v <= 0.72
			var cham_r: bool = absf(u - 0.50) < 0.008 and ((v >= 0.24 and v <= 0.39) or (v >= 0.57 and v <= 0.72))
			var cham_tb: bool = (absf(v - 0.24) < 0.012 or absf(v - 0.72) < 0.012) and u >= 0.18 and u <= 0.50
			var neck_tb: bool = (absf(v - 0.39) < 0.012 or absf(v - 0.57) < 0.012) and u >= 0.50 and u <= 0.74
			if cham_l or cham_r or cham_tb or neck_tb:
				c = Color(0.92, 0.96, 1.0)
			# Acoustic pressure wave curve inside cavity & jet plume
			if u >= 0.21 and u <= 0.88:
				var wy: float = 0.48 - sin((u - 0.21) * 28.0) * 0.12
				if absf(v - wy) < 0.014:
					c = Color(1.0, 0.66, 0.22)
			# Bottom dashed scale ruler
			if v >= 0.82 and v <= 0.88 and u >= 0.18 and u <= 0.82 and (x % 12 < 6):
				c = Color(0.30, 0.84, 0.96)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func make_can_band_texture(base_col: Color, accent_col: Color, w: int = 256, h: int = 128) -> ImageTexture:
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
