# 장면 등록과 공용 효과

[개발 가이드](../AGENTS.md)

## 장면을 추가할 때

1. [피아노 드롭](../resources/piano_drop.tres)과 [주파수 막대](../resources/frequency_bars.tres)를 참고해 [SceneType](../resources/scene_type.gd) 리소스를 만듭니다. 고유한 `id`, `title`과 `localized_titles`, `icon`, 렌더링 씬 `renderer`, `categories`를 지정합니다. 오디오 전용 장면은 `audio_only`를 켭니다.
2. [main.tscn](../main.tscn)의 `Visualizer2D.scene_types`에 등록합니다. [main.gd](../main.gd)는 저장된 장면 ID를 우선하고 일치하는 장면이 없으면 배열의 첫 항목을 엽니다. 표시 이름과 저장용 ID는 [번역 규칙](localization.md)에 따라 구분합니다.
3. [디자인 지침](../DESIGN.md)에 맞춰 메뉴와 설정을 구성합니다. 상단 바의 장면 버튼은 아이콘만 표시하고, 목록에서 가리킨 아이콘 옆에 이름을 펼칩니다. 현재 장면에는 체크 표시가 붙습니다.

### 렌더러 연결

`switch_scene()`은 재생을 일시 정지하고 기존 곡을 보관한 뒤 렌더러를 교체합니다. `Playback`과 `Toolbar`는 유지됩니다. [재생 시점](playback.md)을 변경할 때는 두 장면을 오갈 때의 동작도 확인합니다.

| 대상 | [main.gd](../main.gd)에서 사용하는 속성과 호출 |
| --- | --- |
| 모든 장면 | `prefs`로 현재 장면 설정을 공유합니다. `song`, `time`과 `set_song(song)`을 제공합니다. 설정 변경 시 `queue_redraw()`를 호출합니다. |
| MIDI 장면 | `playback.midi_time`에 따라 다시 그립니다. 선택적으로 `finish_effects(delta)`를 구현해 곡이 끝난 뒤 남은 효과를 처리합니다. |
| 오디오 전용 장면 | 매 프레임 `update_audio(player, editing, delta)`를 호출합니다. `editing`은 상단 바 표시 여부입니다. 현재 배치 편집에는 `preview_top`, `layout_changed` 시그널과 `layout.zoom_with_wheel`도 필요합니다. |

### 설정 항목 추가

[SettingsCategory](../resources/settings_category.gd)의 `settings`에 허용된 이름과 [toolbar.gd](../ui/toolbar.gd)의 `_add_setting()` 분기를 확인합니다. 각 장면 리소스의 `categories` 배열 순서가 실제 표시 순서입니다. 항목별 `expanded_by_default`와 `settings` 순서를 지정합니다. 저장할 값은 [설정 키와 프리셋](settings.md)에도 반영합니다.

## 공용 난수와 번개

[fast_random.gd](../effects/fast_random.gd)는 실행 중 처음 필요할 때 초기값을 한 번 뽑아 Xorshift32로 32비트 값 4,096개를 만듭니다. 이를 256 × 16 크기의 RGBA8 텍스처 한 장(16 KiB)에 담습니다. [공용 셰이더](../effects/fast_random.gdshaderinc)를 통해 두 장면의 [번개](../effects/lightning.gdshaderinc), 연기와 입자가 이 표를 읽습니다.

- 두 장면의 번개 설정은 별도로 저장합니다. 꺾임 간격은 4–80px(기본 16px), 간격 오차는 0–100%(기본 ±45%), 진동 주기는 40–2000ms(기본 140ms)입니다. 오차가 0이면 꺾임 간격이 일정합니다.
- 기본값인 **다같이 진동**에서는 모든 번개가 동시에 바뀝니다. **따로 진동**에서는 주기를 8등분해 각 음표나 막대의 변경 시점만 분산합니다. 일시 정지하면 패턴도 멈춥니다.
- 피아노 드롭은 악보의 음표 순서로 표를 읽습니다. 다른 트랙을 숨기거나 같은 시점으로 되돌아가도 남은 음표의 모양과 입자 궤적이 유지됩니다. 표를 순환하므로 일부 무늬가 반복될 수 있고, 재실행하면 초기값이 달라집니다.

공용 셰이더 변경 시 [렌더링 검사](testing.md)에 `piano,bars`를 함께 포함합니다.
