extends RefCounted

## One read-only table for the entire application. A single seed expands into
## 4096 words, with four normalized bytes available per GPU fetch.
const WIDTH := 256
const HEIGHT := 16
const MASK := WIDTH * HEIGHT - 1
static var _table: ImageTexture
static var _words := PackedInt32Array()


# lightning.gdshaderinc uses the low three bits for eighths of a period.
# In sync mode the low bits stay zero for the entire period.
static func bolt_tick(cycles: float, staggered: bool) -> int:
	var tick := floori(cycles * 8.0) if staggered else floori(cycles) * 8
	return tick & (MASK * 8 + 7)


static func _ensure_words() -> void:
	if _words.is_empty():
		_words.resize(WIDTH * HEIGHT)
		# Xorshift32 requires a nonzero state. GDScript integers are 64-bit,
		# so keep only the low 32 bits after each left shift.
		var state := maxi(1, randi())
		for i in _words.size():
			state ^= (state << 13) & 0xffffffff
			state ^= state >> 17
			state ^= (state << 5) & 0xffffffff
			_words[i] = state


static func word(index: int) -> int:
	_ensure_words()
	return _words[index & MASK]


static func texture() -> ImageTexture:
	if _table == null:
		_ensure_words()
		var image := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, _words.to_byte_array())
		_table = ImageTexture.create_from_image(image)
	return _table
