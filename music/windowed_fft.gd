extends RefCounted

## Radix-2 FFT with a Hann window. A Vector2 represents a complex sample.
const N := 512
const HALF := N >> 1

var bins := PackedVector2Array()
var _reversed := PackedInt32Array()
var _window := PackedFloat32Array()
var _twiddle := PackedVector2Array()


func _init() -> void:
	bins.resize(N)
	for i in N:
		var value := i
		var index := 0
		var mask := HALF
		while mask:
			index |= (value & 1) * mask
			value >>= 1
			mask >>= 1
		_reversed.append(index)
		_window.append(0.5 - 0.5 * cos(TAU * i / N))
		if i < HALF:
			_twiddle.append(Vector2.from_angle(-TAU * i / N))


func transform(samples: PackedVector2Array, start: int) -> void:
	for i in N:
		bins[_reversed[i]] = samples[start + i] * _window[i]
	var stride := 1
	var step := HALF
	while stride < N:
		for base in range(0, N, stride * 2):
			for k in stride:
				var a := bins[base + k]
				var b := bins[base + k + stride]
				var w := _twiddle[k * step]
				var odd := Vector2(b.x * w.x - b.y * w.y, b.x * w.y + b.y * w.x)
				bins[base + k] = a + odd
				bins[base + k + stride] = a - odd
		stride *= 2
		step >>= 1
