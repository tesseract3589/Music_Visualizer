extends Resource

@export_group("파일 선택과 복원")
@export_multiline var choose_file: String
@export_multiline var midi_name: String
@export_multiline var audio_name: String
@export_multiline var audio_formats: String
@export_multiline var audio_formats_mobile: String
@export_multiline var image_filter: String
@export_multiline var open_midi: String
@export_multiline var open_audio: String
@export_multiline var open_photo: String
@export_multiline var open_cover: String
@export_multiline var image_loading: String
@export_multiline var crop_hint: String
@export_multiline var crop_hint_touch: String
@export_multiline var cover_failed: String
@export_multiline var preset_cover_missing: String
@export_multiline var preset_images_missing: String
## 두 파일 모두 복원하지 못했을 때 {midi}와 {audio}로 파일 종류를 표시합니다.
@export var restore_pair: String
## {files}에는 복원하지 못한 파일의 종류가 들어갑니다.
@export_multiline var restore_failed: String
@export_multiline var audio_failed: String
@export_multiline var photo_failed: String
## 주파수 막대에서 음원이 없을 때 표시합니다.
@export_multiline var drop_audio: String
## 원형 막대의 안쪽에 표시하는 짧은 안내입니다.
@export_multiline var drop_audio_circular: String
@export_multiline var select_audio_touch: String
@export_multiline var dialog_failed: String
## {path}는 설정 파일 경로입니다.
@export_multiline var preferences_failed: String

@export_group("장면 프리셋")
@export_multiline var preset_save: String
@export_multiline var preset_load: String
## {scene}은 현재 장면 이름입니다.
@export_multiline var preset_save_title: String
## {scene}은 현재 장면 이름입니다.
@export_multiline var preset_load_title: String
## {scene}은 현재 장면 이름입니다. 파일 확장자는 자동으로 붙습니다.
@export_multiline var preset_name: String
@export_multiline var preset_filter: String
## {scene}은 저장한 장면 이름입니다.
@export_multiline var preset_saved: String
## {scene}은 불러온 장면 이름입니다.
@export_multiline var preset_loaded: String
@export_multiline var preset_write_failed: String
@export_multiline var preset_read_failed: String
@export_multiline var preset_invalid: String
@export_multiline var preset_version: String
## {source}는 파일에 저장된 장면, {scene}은 현재 장면입니다.
@export_multiline var preset_mismatch: String
@export_multiline var preset_settings_invalid: String
@export_multiline var preset_photo_missing: String

@export_group("트랙과 예제")
## {number}는 MIDI 채널 번호입니다.
@export_multiline var channel_name: String
## MIDI 포트가 명시된 곡의 {port}와 {number}는 1부터 표시합니다.
@export_multiline var port_channel_name: String
## {name}은 원래 트랙 이름, {channel}은 포트와 채널 표기입니다.
@export_multiline var track_channel_name: String
## 트랙 이름이 없을 때 사용합니다. {number}는 트랙 번호입니다.
@export_multiline var track_name: String
## 색상 편집창에 표시합니다. {number}는 두 자리 트랙 번호입니다.
@export_multiline var track_color_title: String
@export_multiline var preview_left: String
@export_multiline var preview_right: String

@export_group("자동 싱크 보정")
@export_multiline var sync_start: String
## {percent}는 0~100 사이의 진행률입니다.
@export_multiline var sync_cancel: String
@export_multiline var sync_undo: String
@export_multiline var sync_start_failed: String
@export_multiline var sync_failed: String
@export_multiline var sync_few_notes: String
@export_multiline var sync_memory: String
@export_multiline var sync_audio: String
@export_multiline var sync_mismatch: String

@export_group("MIDI 읽기")
@export_multiline var midi_open: String
@export_multiline var midi_size: String
@export_multiline var midi_invalid: String
@export_multiline var midi_header: String
@export_multiline var midi_format: String
@export_multiline var midi_track: String
@export_multiline var midi_no_notes: String
@export_multiline var midi_event: String
@export_multiline var midi_meta: String
@export_multiline var midi_system: String
@export_multiline var midi_status: String
@export_multiline var midi_data: String
@export_multiline var midi_timing: String
@export_multiline var midi_truncated: String
@export_multiline var midi_vlq: String

@export_group("MIDI 저장")
@export_multiline var save_midi: String
## {filename}은 확장자를 뺀 원본 이름입니다. .mid는 자동으로 붙습니다.
@export var synced_midi_name: String
## 이름이 겹치면 {filename}에 위에서 만든 이름을, {number}에 2부터 시작하는 번호를 넣습니다.
@export var numbered_midi_name: String
@export_multiline var midi_saved: String
@export_multiline var midi_exists: String
@export_multiline var midi_create: String
@export_multiline var midi_incomplete: String
@export_multiline var midi_no_result: String
@export_multiline var midi_before_start: String
@export_multiline var midi_tempo: String
@export_multiline var midi_empty: String
@export_multiline var midi_gap: String
