extends RefCounted

## One read-only table for the entire application. A single seed expands into
## 4096 words, with four normalized bytes available per GPU fetch.
const WIDTH := 256
const HEIGHT := 16
const MASK := WIDTH * HEIGHT - 1
static var _table: ImageTexture


static func texture() -> ImageTexture:
	if _table == null:
		var words := PackedInt32Array()
		words.resize(WIDTH * HEIGHT)
		# Xorshift32 requires a nonzero state. GDScript integers are 64-bit,
		# so keep only the low 32 bits after each left shift.
		var state := maxi(1, randi())
		for i in words.size():
			state ^= (state << 13) & 0xffffffff
			state ^= state >> 17
			state ^= (state << 5) & 0xffffffff
			words[i] = state
		var image := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, words.to_byte_array())
		_table = ImageTexture.create_from_image(image)
	return _table
