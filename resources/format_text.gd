extends Resource

@export_group("숫자와 입력")
## 오디오 시차 입력과 낙하 속도 표시에 사용하는 소수점입니다.
@export var decimal_separator: String
@export var positive_sign: String
@export var negative_sign: String
## 여섯 자리 색상 코드 앞에 붙입니다.
@export var hex_prefix: String

@export_group("재생과 오디오")
## {minutes}는 총 분, {seconds}는 두 자리 초입니다.
@export var playback_time: String
## 시차 입력란 옆에 표시할 단위입니다.
@export var offset_seconds: String

@export_group("설정값과 단위")
## 아래 서식의 {value}에 현재 값 또는 초기화할 기본값이 들어갑니다.
@export var percent: String
@export var background_transparency: String
@export var pixels: String
@export var milliseconds: String
@export var degrees: String
@export var fall_speed: String
@export var spark_count: String
@export var bar_count: String
@export var curve_samples: String

@export_group("트랙과 건반")
## {visible}은 표시 중인 트랙 수, {total}은 전체 트랙 수입니다.
@export var track_count: String
## {number}는 두 자리 트랙 번호입니다.
@export var track_number: String
## {number}는 옥타브 번호입니다.
@export var octave: String

@export_group("주파수 눈금")
## {value}는 Hz 단위의 주파수입니다.
@export var hertz: String
## {value}는 kHz 단위의 주파수입니다.
@export var kilohertz: String
## 원형 눈금의 {low}와 {high}에는 단위를 포함한 두 끝값이 들어갑니다.
@export var frequency_pair: String


func time_text(value: float) -> String:
	return playback_time.format({"minutes": floori(value / 60), "seconds": str(int(value) % 60).pad_zeros(2)})


func decimal_text(value: float, places: int, signed_value := false) -> String:
	var sign := negative_sign if value < 0 else (positive_sign if signed_value else "")
	var digits := str(absf(value)) if places < 0 else "%.*f" % [places, absf(value)]
	return sign + digits.replace(".", decimal_separator)


func parse_offset(text: String, fallback: float) -> float:
	# Keep ordinary keyboard input valid alongside the localized display.
	var number := text.strip_edges()
	if negative_sign and number.begins_with(negative_sign):
		number = "-" + number.trim_prefix(negative_sign)
	elif positive_sign and number.begins_with(positive_sign):
		number = "+" + number.trim_prefix(positive_sign)
	if decimal_separator:
		number = number.replace(decimal_separator, ".")
	return number.to_float() if number.is_valid_float() else fallback


func percent_text(value: float, signed_value := false) -> String:
	return percent.format({"value": decimal_text(roundi(value), 0, signed_value and value > 0)})


func speed_text(value: float) -> String:
	return fall_speed.format({"value": decimal_text(value, 1)})


func color_text(color: Color) -> String:
	return hex_prefix + color.to_html(false).to_upper()
