# 장면 등록과 공용 효과

[개발 가이드](../AGENTS.md)

## 장면을 추가할 때

1. [피아노 드롭](../resources/piano_drop.tres), [주파수 막대](../resources/frequency_bars.tres), [노이즈 플로우](../resources/noise_flow.tres)를 참고해 [SceneType](../resources/scene_type.gd) 리소스를 만듭니다. 고유한 `id`, `title`과 `localized_titles`, `icon`, 렌더링 씬 `renderer`, `categories`를 지정합니다. 오디오 전용 장면은 `audio_only`를 켭니다.
2. [main.tscn](../main.tscn)의 `Visualizer2D.scene_types`에 등록합니다. [main.gd](../main.gd)는 저장된 장면 ID를 우선하고 일치하는 장면이 없으면 배열의 첫 항목을 엽니다. 표시 이름과 저장용 ID는 [번역 규칙](localization.md)에 따라 구분합니다.
3. [디자인 지침](DESIGN.md)에 맞춰 메뉴와 설정을 구성합니다. 상단 바의 장면 버튼은 아이콘만 표시하고, 목록에서 가리킨 아이콘 옆에 이름을 펼칩니다. 현재 장면에는 체크 표시가 붙습니다.

### 렌더러 연결

`switch_scene()`은 재생을 일시 정지하고 기존 곡을 보관한 뒤 렌더러를 교체합니다. `Playback`과 `Toolbar`는 유지됩니다. [재생 시점](playback.md)을 변경할 때는 MIDI 장면과 오디오 전용 장면을 오갈 때의 동작도 확인합니다.

| 대상 | [main.gd](../main.gd)에서 사용하는 속성과 호출 |
| --- | --- |
| 모든 장면 | `prefs`로 현재 장면 설정을 공유합니다. `song`, `time`과 `set_song(song)`을 제공합니다. 설정 변경 시 `queue_redraw()`를 호출합니다. |
| MIDI 장면 | `playback.midi_time`에 따라 다시 그립니다. 선택적으로 `update_audio_level(stream, audio_time, use_beats)`에서 연결된 음원에 반응하고, `finish_effects(delta)`에서 곡이 끝난 뒤 남은 효과를 처리합니다. |
| MIDI와 비트를 모두 지원하는 장면 | `SceneType.detect_beats`를 켭니다. 음원만 있으면 `_update_playback_mode()`가 `Playback.audio_only`를 켜고 렌더러에 `audio_time`과 `use_beats = true`를 전달합니다. MIDI를 추가하면 음표를 사용합니다. |
| 오디오 전용 장면 | 매 프레임 `update_audio(player, editing, delta)`를 호출합니다. `editing`은 상단 바 표시 여부입니다. 현재 배치 편집에는 `preview_top`, `layout_changed` 시그널과 `layout.zoom_with_wheel`도 필요합니다. |

### 설정 항목 추가

[SettingsCategory](../resources/settings_category.gd)의 `settings`에 허용된 이름과 [toolbar.gd](../ui/toolbar.gd)의 `_add_setting()` 분기를 확인합니다. 각 장면 리소스의 `categories` 배열 순서가 실제 표시 순서입니다. 배경(`background`) 카테고리를 맨 앞에 놓고 각 카테고리 안에서는 `settings` 순서를 지정합니다. 모든 카테고리는 처음에 접혀 있으며 펼침 상태는 실행 중에만 장면별로 기억합니다. 저장할 값은 [설정 키와 프리셋](settings.md)에도 반영합니다.

`SceneType.has_setting()`으로 장면에 있는 항목을 확인합니다. `background`가 있으면 사진 끌어 놓기를 지원하고, `tile_color`가 있으면 트랙 목록에 색상 버튼도 표시합니다. 세 장면 모두 [Background.draw()](../effects/background.gd)로 검은 바탕 위에 단색이나 사진을 그립니다. 사진은 비율을 유지하며 화면을 채웁니다. 사진을 그리면 `true`를 반환하므로 단색 전용 효과를 구분할 수 있습니다.

**다른 장면의 배경 선택**은 현재 장면을 제외하고 `background`를 지원하는 장면을 등록 순서대로 표시합니다. [미리보기](../ui/background_preview.gd)는 사진을 별도 스레드에서 읽고 자른 영역의 긴 변을 최대 384px로 줄여 표시합니다. 선택하면 원본에 같은 자르기 영역을 적용합니다. 읽지 못한 사진은 해당 항목만 비활성화합니다.

## 공용 난수와 번개

[fast_random.gd](../effects/fast_random.gd)는 실행 중 처음 필요할 때 초기값을 한 번 뽑아 Xorshift32로 32비트 값 4,096개를 만듭니다. 이를 256 × 16 크기의 RGBA8 텍스처 한 장(16 KiB)에 담습니다. [공용 셰이더](../effects/fast_random.gdshaderinc)를 통해 두 장면의 [번개](../effects/lightning.gdshaderinc), 연기와 입자가 이 표를 읽습니다.

- 두 장면의 번개 설정은 별도로 저장합니다. 꺾임 간격은 4–80px(기본 16px), 간격 오차는 0–100%(기본 ±45%), 진동 주기는 40–2000ms(기본 140ms)입니다. 오차가 0이면 꺾임 간격이 일정합니다.
- 기본값인 **다같이 진동**에서는 모든 번개가 동시에 바뀝니다. **따로 진동**에서는 주기를 8등분해 각 음표나 막대의 변경 시점만 분산합니다. 일시 정지하면 패턴도 멈춥니다.
- 피아노 드롭은 악보의 음표 순서로 표를 읽습니다. 다른 트랙을 숨기거나 같은 시점으로 되돌아가도 남은 음표의 모양과 입자 궤적이 유지됩니다. 표를 순환하므로 일부 무늬가 반복될 수 있고, 재실행하면 초기값이 달라집니다.

[노이즈 플로우](noise-flow.md)는 흐름장 시드와 색상 모음의 기준색을 `FastRandom.word(index)`로 정합니다. 셰이더가 폭발 위치, 입자별 초기값과 RGB 오차를 읽는 텍스처도 이 배열로 만듭니다. 그라데이션은 소리 이벤트 강도로만 색을 정합니다. [렌더링 검사](testing.md)는 번개 셰이더 변경 시 `piano,bars`, 공용 난수 변경 시 `piano,bars,flow`를 포함합니다.
