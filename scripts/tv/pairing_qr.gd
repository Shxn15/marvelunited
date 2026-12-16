extends RefCounted
## Local QR for an IPv4 URL, version 4, error correction M (two 32+18 blocks).
## A fixed byte mode and mask keep this small. No web service sees the secret.
const SIDE := 33
const FORMAT := 0x5412 # M, mask 0, including BCH and the format XOR
const QUIET := 4


static func render(url: String, scale: int = 10) -> Image:
	var bytes := url.to_utf8_buffer()
	assert(bytes.size() <= 62)
	var grid := []
	for y in SIDE:
		var row := PackedInt32Array()
		row.resize(SIDE)
		row.fill(-1)
		grid.append(row)
	for i in SIDE:
		grid[6][i] = 1 - i % 2
		grid[i][6] = 1 - i % 2
	for center: Vector2i in [Vector2i(3,3), Vector2i(29,3), Vector2i(3,29), Vector2i(26,26)]:
		var alignment := center.x == 26
		var radius := 2 if alignment else 4
		for dy in range(-radius, radius+1):
			for dx in range(-radius, radius+1):
				var x := center.x + dx
				var y := center.y + dy
				if x >= 0 and y >= 0 and x < SIDE and y < SIDE:
					var d := maxi(absi(dx), absi(dy))
					grid[y][x] = int(d != 1) if alignment else int(d != 2 and d != 4)
	for i in 15:
		var bit := (FORMAT >> i) & 1
		if i < 8:
			grid[i if i < 6 else i+1][8] = bit
			grid[8][SIDE-1-i] = bit
		else:
			grid[8][7 if i == 8 else 14-i] = bit
			grid[SIDE-15+i][8] = bit
	grid[SIDE-8][8] = 1
	var stream := _encode(bytes)
	var pos := 0
	var right := SIDE-1
	var up := true
	while right > 0:
		if right == 6:
			right -= 1
		for step in SIDE:
			var y := SIDE-1-step if up else step
			for x: int in [right, right-1]:
				if grid[y][x] != -1:
					continue
				var b := 0
				if pos < stream.size()*8:
					b = (stream[pos >> 3] >> (7-(pos % 8))) & 1
				grid[y][x] = b ^ int((x+y) % 2 == 0)
				pos += 1
		right -= 2
		up = not up
	assert(pos == 807)
	var size := SIDE + 2 * QUIET
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	image.fill(Color.WHITE)
	for y in SIDE:
		for x in SIDE:
			if grid[y][x]:
				image.set_pixel(x+QUIET, y+QUIET, Color.BLACK)
	image.resize(size*scale, size*scale, Image.INTERPOLATE_NEAREST)
	return image


static func _encode(payload: PackedByteArray) -> PackedByteArray:
	var data := PackedByteArray([0x40 | (payload.size() >> 4)])
	var carry := payload.size() & 15
	for byte in payload:
		data.append((carry << 4) | (byte >> 4))
		carry = byte & 15
	data.append(carry << 4)
	var pad := 0xec
	while data.size() < 64:
		data.append(pad)
		pad ^= 0xec ^ 0x11
	var a := data.slice(0,32)
	var b := data.slice(32)
	a.append_array(_parity(a))
	b.append_array(_parity(b))
	var stream := PackedByteArray()
	for i in a.size():
		stream.append(a[i])
		stream.append(b[i])
	return stream


static func _parity(block: PackedByteArray) -> PackedByteArray:
	var divisor := PackedByteArray([1])
	var factor := 1
	for degree in 18:
		divisor.append(0)
		for j in range(degree+1, 0, -1):
			divisor[j] ^= _multiply(divisor[j-1], factor)
		factor = _multiply(factor, 2)
	var work := block.duplicate()
	work.resize(50)
	for i in 32:
		var lead := work[i]
		for j in 19:
			work[i+j] ^= _multiply(lead, divisor[j])
	return work.slice(32)


static func _multiply(a: int, b: int) -> int:
	var result := 0
	while b > 0:
		if b & 1:
			result ^= a
		a <<= 1
		if a >= 256:
			a ^= 0x11d
		b >>= 1
	return result
