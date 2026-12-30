extends Resource

@export_group("공통")
@export_multiline var close: String
@export_multiline var back: String
@export_multiline var close_touch: String
@export_multiline var back_touch: String

@export_group("상단 바")
@export_multiline var scene: String
@export_multiline var file: String
## 톱니바퀴 버튼에 마우스를 올리면 표시되는 설명입니다.
@export_multiline var settings: String
@export_multiline var hide: String

@export_group("재생")
@export_multiline var start: String
@export_multiline var play: String
@export_multiline var seek: String

@export_group("파일 선택")
@export_multiline var selected_file: String
@export_multiline var midi: String
## {formats}에는 지원하는 오디오 형식 목록이 들어갑니다.
@export_multiline var audio: String
## {formats}에는 지원하는 오디오 형식 목록이 들어갑니다.
@export_multiline var audio_only: String
@export_multiline var detach: String
@export_multiline var save_midi: String

@export_group("시간 조정")
@export_multiline var sync: String
@export_multiline var cancel_sync: String
@export_multiline var undo_sync: String
@export_multiline var offset: String
@export_multiline var edit_offset: String
@export_multiline var nudge: String
@export_multiline var reset: String

@export_group("UI 설정")
@export_multiline var ui: String
@export_multiline var theme: String
@export_multiline var language: String

@export_group("조작법")
@export_multiline var hide_touch: String
@export_multiline var play_touch: String
@export_multiline var start_touch: String
@export_multiline var controls_back: String
@export_multiline var controls_back_touch: String
@export_multiline var controls_bars: String
@export_multiline var controls_bars_touch: String
@export_multiline var controls_crop: String
@export_multiline var controls_crop_touch: String
@export_multiline var controls_offset: String
@export_multiline var controls_offset_touch: String
@export_multiline var photo_touch: String
@export_multiline var audio_only_touch: String
@export_multiline var apply_crop_touch: String
@export_multiline var cancel_crop_touch: String

@export_group("장면 설정")
@export_multiline var visual: String
@export_multiline var category: String
@export_multiline var reset_setting: String
@export_multiline var reset_scene: String
@export_multiline var save_preset: String
@export_multiline var load_preset: String
@export_multiline var fall_speed: String
@export_multiline var tile_opacity: String
@export_multiline var background_opacity: String
@export_multiline var other_background: String
@export_multiline var use_background: String
@export_multiline var show_guides: String
@export_multiline var guide_color: String
@export_multiline var guide_width: String
@export_multiline var guide_transparency: String
@export_multiline var reset_guide_color: String
@export_multiline var photo: String
@export_multiline var cover_art: String
@export_multiline var cover_size: String
@export_multiline var remove_cover: String
@export_multiline var edit_crop: String
@export_multiline var cancel_crop: String
@export_multiline var apply_crop: String
@export_multiline var color: String
@export_multiline var mode: String
@export_multiline var auto_color: String
@export_multiline var single_color: String
@export_multiline var track_color: String

@export_group("타일 모양")
@export_multiline var tile_width: String
@export_multiline var tile_shape: String
@export_multiline var tile_rectangle: String
@export_multiline var tile_diamond: String
@export_multiline var tile_roundness: String
@export_multiline var drop: String
@export_multiline var tile_tail: String
@export_multiline var basic_tail: String
@export_multiline var smoke: String
@export_multiline var smoke_wavelength: String
@export_multiline var smoke_period_ms: String
@export_multiline var lightning_tail: String

@export_group("트랙 설정")
@export_multiline var track_name: String
@export_multiline var tracks: String
@export_multiline var toggle_track: String
@export_multiline var all_tracks: String
@export_multiline var track_swatch: String

@export_group("건반 설정")
@export_multiline var key_mode: String
@export_multiline var key_tile: String
@export_multiline var key_brightness: String
@export_multiline var key_custom: String
@export_multiline var key_mono: String
@export_multiline var monochrome_strength: String
@export_multiline var key_depth: String
@export_multiline var show_octaves: String

@export_group("드롭 이펙트")
@export_multiline var effect_tile: String
@export_multiline var effect_custom: String
@export_multiline var spark_color: String
@export_multiline var spark_transparency: String
@export_multiline var spark_count: String
@export_multiline var spark_size: String
@export_multiline var spark_height: String
@export_multiline var spark_spread: String
@export_multiline var spark_lifetime_ms: String
@export_multiline var impact_color: String
@export_multiline var impact_brightness: String
@export_multiline var impact_width: String
@export_multiline var impact_height: String
@export_multiline var impact_attack_ms: String
@export_multiline var impact_release_ms: String

@export_group("노이즈 플로우")
@export_multiline var flow_speed: String
@export_multiline var flow_noise: String
@export_multiline var flow_trail_ms: String
@export_multiline var flow_attack_ms: String
@export_multiline var flow_release_ms: String
@export_multiline var flow_sensitivity: String
@export_multiline var flow_min_particles: String
@export_multiline var flow_max_particles: String
@export_multiline var flow_color_mode: String
@export_multiline var flow_palette: String
@export_multiline var flow_gradient: String
@export_multiline var flow_color_variation: String
@export_multiline var flow_low_color: String
@export_multiline var flow_high_color: String
@export_multiline var flow_add_color: String
@export_multiline var flow_edit_color: String
@export_multiline var flow_remove_color: String
@export_multiline var flow_last_color: String
@export_multiline var flow_audio: String
@export_multiline var detach_midi: String

@export_group("막대 유형과 모양")
@export_multiline var bar_type: String
@export_multiline var bar_rotation: String
@export_multiline var linear: String
@export_multiline var circular: String
@export_multiline var linear_centered: String
@export_multiline var circular_centered: String
@export_multiline var bar_inverted: String
@export_multiline var bar_width: String
@export_multiline var bar_shape: String
@export_multiline var rectangle: String
@export_multiline var triangle: String
@export_multiline var diamond: String
@export_multiline var lightning: String
@export_multiline var bar_roundness: String

@export_group("번개 공통 설정")
@export_multiline var bolt_spacing: String
@export_multiline var bolt_variation: String
@export_multiline var bolt_period_ms: String
@export_multiline var bolt_sync: String
@export_multiline var bolt_async: String

@export_group("주파수 막대")
@export_multiline var bar_count: String
@export_multiline var bar_root: String
@export_multiline var bar_peak_height: String
@export_multiline var bar_release_ms: String
@export_multiline var bar_mode: String
@export_multiline var bar_color: String
@export_multiline var bar_global: String
@export_multiline var bar_per_band: String
@export_multiline var bar_low: String
@export_multiline var bar_high: String
@export_multiline var bar_opacity: String
@export_multiline var show_frequencies: String
@export_multiline var show_reflection: String
@export_multiline var show_curve: String
@export_multiline var show_lower_curve: String
@export_multiline var show_upper_curve: String
@export_multiline var curve_width: String
@export_multiline var show_inner_curve: String
@export_multiline var show_outer_curve: String
@export_multiline var curve_mode: String
@export_multiline var curve_global: String
@export_multiline var curve_per_band: String
@export_multiline var curve_color: String
@export_multiline var curve_low_color: String
@export_multiline var curve_high_color: String
@export_multiline var reset_curve_color: String
@export_multiline var curve_samples: String
@export_multiline var curve_peak_height: String
@export_multiline var curve_release_ms: String
@export_multiline var display_position: String
@export_multiline var display_size: String

@export_group("색상 팔레트")
@export_multiline var swatch: String
@export_multiline var hex_color: String
@export_multiline var palette: String
