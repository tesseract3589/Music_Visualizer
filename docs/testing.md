# 프로젝트 검사

[개발 가이드](../AGENTS.md)

## 카테고리별 실행

Godot에서 프로젝트를 가져온 뒤 프로젝트 루트의 PowerShell에서 [run.ps1](../tests/run.ps1)을 실행합니다. 먼저 목록을 확인한 다음 [검사 선택 규칙](../AGENTS.md#프로젝트-검사)에 따라 변경한 기능과 직접 영향을 받는 기능만 한 번에 지정합니다.

```powershell
.\tests\run.ps1 -List
```

예를 들어 언어 선택 UI와 저장·복원을 함께 수정한 경우 다음 명령으로 검사합니다.

```powershell
.\tests\run.ps1 -Category ui,settings
```

| 카테고리 | 검사 범위 | 실행 파일 이름(`.gd` 생략) |
| --- | --- | --- |
| `ui` | 상단 바, 피아노 설정, PC·모바일 조작법, 터치와 드래그, 안전 영역, 일시 정지, 리소스 문구, 번역 누락과 자리표시자, 언어 전환 | `test_visualizer`, `test_messages`, `test_localization`, `test_mobile` |
| `settings` | 프리셋, 이전 버전 호환, 재실행과 장면 전환, 노이즈 플로우 배경 사진 끌어 놓기와 자르기 복원 | `test_scene_presets`, `test_session` |
| `piano` | 타일, 건반 반응, 입자 수와 궤적, 충돌 빛의 시간과 색 혼합, 표시 순서 | `test_piano_render`, `test_impact_light` |
| `bars` | 주파수 분석, 막대 설정, 커버와 배경 자르기, 장면 간 배경 미리보기와 복사, 사진 누락 처리, 렌더링 | `test_frequency_bars`, `test_artwork`, `test_bar_render` |
| `flow` | 단색·사진 배경과 투명도, 밝은 배경의 입자 표시, MIDI 단독, 음원 단독, 동시 연결 시 입자 생성과 밝기, 비트 맵 재사용, 민감도, 밀집 구간과 긴 음표의 입자 수 배분, 색상 오차와 그라데이션, 무작위 위치, 어택과 릴리즈, 잔상 픽셀 비교, 트랙 숨김, 정지와 탐색 | `test_noise_flow` |
| `audio` | 파일 선택 필터, 오디오 형식과 디코더 | `test_audio_formats` |
| `midi` | MIDI 읽기와 쓰기 | `test_midi` |
| `sync` | 자동 싱크 보정과 보정된 MIDI 내보내기 | `test_auto_sync` |
| `performance` | 세 장면의 성능 측정 | `benchmark_piano_drop` |

카테고리를 생략하면 목록만 출력합니다. Godot을 찾지 못하면 `-Godot`에 콘솔 실행 파일 경로를 지정하거나 `GODOT` 환경 변수를 설정합니다. 실행 로그는 `.godot/<검사명>-<실행 모드>.log`에 남습니다.

기본적으로 그래픽 검사는 기본 렌더러와 OpenGL에서, 성능 측정은 기본 렌더러에서 한 번 실행합니다. 한 렌더러만 확인할 때는 `-Renderer default`, `-Renderer compatibility` 또는 `-Renderer mobile`을 지정합니다. `-Renderer all`은 그래픽과 성능을 세 렌더러에서 실행합니다. Mobile은 Vulkan을 지정하고 시작 로그에서 실제 렌더러 이름을 확인합니다. 나머지 검사는 한 번만 헤드리스로 실행합니다.

## 개별 실행

개발용 음악 없이도 검사할 수 있습니다. 특정 검사만 재현하려면 아래에서 해당 명령을 선택합니다.

```sh
godot --headless --quit-after 600 -s tests/test_midi.gd
godot --headless --quit-after 600 -s tests/test_visualizer.gd
godot --headless --quit-after 600 -s tests/test_audio_formats.gd
godot --headless --quit-after 600 -s tests/test_frequency_bars.gd
godot --headless --quit-after 1800 -s tests/test_artwork.gd
godot --headless --quit-after 600 -s tests/test_session.gd
godot --headless --quit-after 600 -s tests/test_scene_presets.gd
godot --headless --quit-after 600 -s tests/test_messages.gd
godot --headless --quit-after 600 -s tests/test_localization.gd
godot --headless --quit-after 600 -s tests/test_mobile.gd
godot --headless --quit-after 1800 -s tests/test_auto_sync.gd
```

### 로컬 샘플과 싱크 비교

- `audio`는 `DevSamples/TestSamples/`가 없으면 필터만 검사합니다. 폴더가 있으면 `sample-3s.*` 7개(MP3, WAV, OGG, AAC, FLAC, M4A, OPUS)와 `sample-3s-opus.ogg`, `sample-15s-alac.m4a`로 재생, 탐색, 주파수 분석, 노이즈 플로우의 비트 분석과 첫 비트의 밝기 반응, 싱크 분석과 원본 경로 복원을 검사합니다. MIDI 연결과 해제, 음원만 연 상태의 복원, 시차 적용 여부는 `settings`에서 검사합니다.
- `bars`는 `DevSamples/CoverSamples/`가 있으면 지원하는 사진 파일을 하나씩 엽니다.
- `sync`는 구간별 템포가 다른 연주를 생성해 보정 결과와 비교합니다. 생성된 `.godot/sync_test.wav`를 다른 코덱으로 변환한 뒤 위 `test_auto_sync.gd` 명령 끝에 `-- "변환한파일경로"`를 붙이면 같은 악보로 검사합니다.
- 실제 파일로 검사하려면 같은 명령 끝에 `-- "원본.mid" "음원.wav" "비교용.mid"`를 붙입니다. 비교용 MIDI는 원본과 같은 순서의 음표를 담아야 하며 분석 후 비교에만 사용합니다.

### 그래픽 검사

그래픽 창에서 픽셀을 비교합니다. 피아노는 타일 둥글기, 물방울 연결부와 꼬리 투명도, 일시 정지와 탐색 후의 표시 상태를 확인합니다. 막대는 모양, 반전, 회전, 굵기, 곡선 이음새, 중앙 정렬의 양쪽 길이와 곡선 조합, 원형 커버와 배경의 표시 순서를 확인합니다.

```sh
godot --windowed --resolution 1280x720 --audio-driver Dummy --disable-vsync --quit-after 600 -s tests/test_bar_render.gd
godot --windowed --resolution 1280x720 --audio-driver Dummy --disable-vsync --quit-after 600 -s tests/test_piano_render.gd
godot --windowed --resolution 1280x720 --audio-driver Dummy --disable-vsync --quit-after 600 -s tests/test_impact_light.gd
godot --windowed --resolution 1280x720 --audio-driver Dummy --disable-vsync --quit-after 600 -s tests/test_noise_flow.gd
```

OpenGL로 실행할 때는 `godot` 뒤에 `--rendering-method gl_compatibility`를, Mobile로 실행할 때는 `--rendering-method mobile --rendering-driver vulkan`을 추가합니다.

[모바일 입력 검사](../tests/test_mobile.gd)는 PC에서 모바일 UI를 구성해 Godot의 입력 큐로 터치 이벤트를 보냅니다. 시스템 파일 선택기와 실제 기기 동작은 [모바일 호환성](mobile.md)의 실기기 절차로 확인합니다. 아래 명령은 한국어와 영어의 조작법 화면 등을 `.godot/mobile_*.png`로 저장합니다.

```sh
godot --windowed --resolution 1280x720 --rendering-method mobile --rendering-driver vulkan --audio-driver Dummy --quit-after 600 -s tests/test_mobile.gd -- --capture
```

### 성능 측정

[벤치마크](../tests/benchmark_piano_drop.gd)는 피아노 드롭과 노이즈 플로우에서 기본 예제와 초당 음표 180개가 시작되는 합성 악보를 측정합니다. 피아노 드롭은 긴 저음이 겹치는 경우와 타일 모양별 결과도 측정합니다. 물방울 번개 꼬리와 주파수 막대 200개 미리보기에서는 두 진동 방식을 비교합니다. 각 조건에서 첫 30프레임을 제외한 120프레임의 프레임 시간 중앙값과 95백분위수, 준비 시간 중앙값, 평균 그리기 호출 수와 프리미티브 수를 출력합니다.

```sh
godot --windowed --resolution 1280x720 --disable-vsync --audio-driver Dummy --quit-after 2000 -s tests/benchmark_piano_drop.gd
```
