# Music_Visualizer 개발 가이드

작업을 시작할 때 아래 표에서 변경할 기능과 직접 영향을 받는 기능을 찾고, 해당 문서의 관련 절만 읽는다. 이 파일의 문구 관리와 검사 규칙은 모든 기능에 적용한다.

Godot 4.8 프로젝트다. [main.tscn](main.tscn)의 루트 `Visualizer2D`에 연결된 [main.gd](main.gd)가 장면을 전환하고 `Playback`과 `Toolbar`를 연결한다. 첫 실행은 `scene_types`의 첫 장면인 피아노 드롭으로 시작한다.

## 작업별 참고 문서

| 작업 | 필요한 문서 | 주요 코드 |
| --- | --- | --- |
| UI 구성, 테마, 입력, 접근성 | [공통 디자인 지침](docs/DESIGN.md) | [상단 바와 설정](ui/toolbar.gd), [스타일](ui/style.gd) |
| 표시 문구, 번역 수정, 언어 추가 | [언어별 파일과 번역 방법](docs/localization.md) | [언어 선택](resources/localization.gd) |
| 장면 추가, 카테고리 구성, 공용 효과 | [장면 등록과 공용 효과](docs/scenes.md) | [장면 유형](resources/scene_type.gd), [카테고리](resources/settings_category.gd) |
| 피아노 드롭의 타일, 건반, 입자, 충돌 빛 | [피아노 드롭](docs/piano-drop.md) | [렌더러](piano_drop/piano_drop.gd) |
| 주파수 분석, 막대, 곡선, 커버, 화면 배치 | [주파수 막대](docs/frequency-bars.md) | [렌더러](frequency_bars/frequency_bars.gd) |
| 노이즈 플로우의 입자 흐름, 비트 분석, 민감도, 밝기, 잔상 | [노이즈 플로우](docs/noise-flow.md) | [렌더러](noise_flow/noise_flow.gd), [입자 수 배분](noise_flow/burst_plan.gd), [비트 분석](noise_flow/beat_detector.gd), [밝기](noise_flow/audio_level.gd), [잔상](noise_flow/trails.gdshader) |
| 설정 추가, 저장과 복원, 프리셋 호환성 | [세션과 프리셋 버전](docs/settings.md) | [환경 설정](preferences.gd), [장면 설정](scene_settings.gd), [프리셋](scene_preset.gd) |
| MIDI 읽기와 쓰기, 재생 시점, 자동 싱크 | [재생과 싱크 보정](docs/playback.md) | [재생](music/playback.gd), [보정](music/auto_sync.gd) |
| 파일 형식, 사진 자르기, 디코더 빌드, 배포와 라이선스 | [미디어와 배포](docs/media.md) | [음원](music/audio_loader.gd), [이미지](artwork.gd), [내보내기](addons/audio_decoder/plugin.gd) |
| 모바일 렌더러, 터치, 안전 영역, Android·iOS 파일 접근과 실기기 검증 | [모바일 호환성](docs/mobile.md) | [앱](main.gd), [터치](ui/touch_gesture.gd), [파일 경로](media_path.gd) |
| 검사 선택, 개별 실행, 로컬 샘플, 성능 측정 | [검사 가이드](docs/testing.md) | [PowerShell 실행기](tests/run.ps1) |

[README](README.md)에는 사용자가 알아야 할 실행 방법, 조작법, 지원 형식과 주의 사항만 **-습니다체**로 쓴다. 구현이나 검사 방법이 바뀌면 해당 주제 문서를 갱신하고, 새 주제가 생기면 위 표에 연결한다.

## 문구 리소스와 로컬라이징 필수 규칙

- 사용자에게 보이는 모든 문구는 `res://resources/`에서 관리한다. 스크립트, 씬, 셰이더에 한국어나 영어를 직접 쓰지 않는다. 메뉴, 접근성 설명, 툴팁, 오류, 파일 선택창과 제안 파일명, 예제·기본 이름, 단위와 직접 그리는 글자까지 포함한다. 코드 식별자, 파일 확장자, 사용자 파일명과 MIDI에 기록된 원래 이름은 번역하지 않는다.
- 기능을 추가하거나 수정하는 작업 안에서 지원 언어 전체를 함께 갱신한다. 기본 한국어는 `resources/`, 영어는 `resources/en/`에 둔다. 버튼과 설정명은 `labels.tres`, 안내·오류·저장 이름은 `messages.tres`, 도움말은 `tooltips.tres`, 숫자·단위·눈금은 `formats.tres`에 둔다. 필드 추가·삭제·변경 시 해당 `*_text.gd`와 모든 언어의 같은 리소스를 동시에 수정한다. 빈 번역이나 임시 대체 문구를 남기지 않는다.
- 장면과 카테고리는 장면 리소스의 `title`에 한국어, `localized_titles`의 각 언어 코드에 번역을 넣는다. 화면에는 `display_title`을 쓴다. ID, 설정 키, 프리셋 호환성 판단에 번역문을 사용하지 않는다.
- 문장·서식을 언어별로 완성해서 저장한다. 값은 `{filename}`, `{value}`처럼 이름을 붙인다. 언어마다 자리표시자 이름과 개수를 일치시키고 어순은 자유롭게 둔다. 문장 조각을 코드에서 이어 붙이거나 번역문을 비교해 동작을 결정하지 않는다.
- 실행 중에는 `resources/localization.gd`로 현재 언어의 리소스를 읽는다. 개별 언어 파일을 기능 코드에서 직접 불러오거나 번역을 상수로 고정하지 않는다. 새 언어는 `PACKS`에 등록하고 `language_name`에 해당 언어의 고유 명칭을 적는다. 언어 변경 시 표시 중인 UI, 캐시된 문구와 그림, 백그라운드 작업의 결과까지 갱신한다. 재생, 선택 파일, 장면 설정은 보존한다.
- 문구 변경 시 아래 검사에 `ui`를 반드시 포함한다. `tests/test_localization.gd`의 누락·자리표시자·전환 검사를 유지하고 새 문구 유형도 검증한다. 언어 저장·복원 변경 시 `settings`도 포함한다. 양쪽 언어로 해당 화면의 잘림과 겹침을 확인하고, 편집 위치나 언어 추가 절차가 달라지면 [번역 가이드](docs/localization.md)도 갱신한다.

## 프로젝트 검사

변경한 기능과 직접 영향을 받는 기능에 해당하는 카테고리만 선택한다. PowerShell에서 `.\tests\run.ps1 -List`로 분류를 확인하고 `.\tests\run.ps1 -Category ui,settings`처럼 한 번에 실행한다. 세부 범위와 개별 실행 방법은 [검사 가이드](docs/testing.md)에 있다.

- UI와 문구는 `ui`, 설정 저장과 복원은 `settings`를 선택한다.
- 장면 렌더링은 `piano`, `bars`, `flow` 중에서 선택한다. 공용 셰이더를 수정하면 그 셰이더를 쓰는 장면을 모두 확인한다.
- 파일 처리와 분석은 관련된 `audio`, `midi`, `sync`를 선택한다.
- 성능을 확인할 때는 `performance`를 추가한다.
