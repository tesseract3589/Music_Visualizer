extends Resource

@export_group("창과 상단 바")
## 창에 표시되는 이름입니다. 프로젝트 이름과 사용자 설정 경로는 유지됩니다.
@export var window_title: String
## 상단 바 숨기기 버튼의 표시명입니다. 실제 단축키는 F1입니다.
@export var hide_shortcut: String

@export_group("공통 설정")
## 톱니바퀴 버튼의 접근성 이름입니다. 화면에는 아이콘만 표시합니다.
@export var settings: String
@export var ui: String
@export var visual: String
@export var theme: String
@export var language: String
## 언어 선택 버튼에 항상 이 언어의 원래 이름을 표시합니다.
@export var language_name: String
@export var light: String
@export var dark: String
@export var reset_scene: String
@export var offset: String

@export_group("배경 설정")
@export var background: String
@export var other_background: String
@export var color: String
@export var photo: String
@export var cover_art: String
@export var cover_size: String
@export var choose_image: String
@export var crop_cover: String
@export var crop_photo: String
@export var background_color: String
@export var background_opacity: String
@export var show_guides: String
@export var guide_color: String
@export var guide_width: String
@export var guide_transparency: String

@export_group("타일과 트랙")
@export var tile_color: String
@export var auto_color: String
@export var single_color: String
@export var track_color: String
@export var all_tracks: String
@export var fall_speed: String
@export var tile_opacity: String

@export_group("타일 모양")
@export var tile_width: String
@export var tile_shape: String
@export var tile_roundness: String
@export var drop: String
@export var tile_tail: String
@export var basic_tail: String
@export var smoke: String
@export var smoke_wavelength: String
@export var smoke_period_ms: String

@export_group("건반 설정")
@export var key_mode: String
@export var key_custom: String
@export var key_mono: String
@export var key_color: String
@export var key_brightness: String
@export var monochrome_strength: String
@export var key_depth: String
@export var show_octaves: String

@export_group("드롭 이펙트")
@export var spark_color: String
@export var spark_transparency: String
@export var spark_count: String
@export var spark_size: String
@export var spark_height: String
@export var spark_spread: String
@export var spark_lifetime_ms: String
@export var impact_color: String
@export var impact_brightness: String
@export var impact_width: String
@export var impact_height: String
@export var impact_attack_ms: String
@export var impact_release_ms: String

@export_group("노이즈 플로우")
@export var flow_speed: String
@export var flow_noise: String
@export var flow_trail_ms: String
@export var flow_attack_ms: String
@export var flow_release_ms: String
@export var flow_sensitivity: String
@export var flow_min_particles: String
@export var flow_max_particles: String
@export var flow_palette: String
@export var flow_gradient: String
@export var flow_color_variation: String
@export var flow_low_color: String
@export var flow_high_color: String

@export_group("막대 유형과 모양")
@export var bar_type: String
@export var bar_rotation: String
@export var linear: String
@export var circular: String
@export var linear_centered: String
@export var circular_centered: String
@export var bar_inverted: String
@export var bar_width: String
@export var bar_shape: String
@export var rectangle: String
@export var triangle: String
@export var diamond: String
@export var lightning: String
@export var bar_roundness: String

@export_group("번개 공통 설정")
@export var bolt_spacing: String
@export var bolt_variation: String
@export var bolt_period_ms: String
@export var bolt_sync: String
@export var bolt_async: String

@export_group("주파수 막대와 곡선")
@export var bar_count: String
@export var bar_root: String
@export var peak_height: String
@export var bar_release_ms: String
@export var show_frequencies: String
@export var show_reflection: String
@export var show_curve: String
@export var show_lower_curve: String
@export var show_upper_curve: String
@export var curve_width: String
@export var show_inner_curve: String
@export var show_outer_curve: String
@export var curve_samples: String
@export var curve_release_ms: String

@export_group("막대와 곡선 색상")
@export var color_mode: String
@export var single: String
@export var global_color: String
@export var per_bar: String
@export var bar_color: String
@export var bar_low_color: String
@export var bar_high_color: String
@export var bar_opacity: String
@export var curve_color: String
@export var curve_low_color: String
@export var curve_high_color: String

@export_group("화면 배치")
@export var display_x: String
@export var display_y: String
@export var display_width: String
@export var display_height: String
