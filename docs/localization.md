# 문구 편집과 언어 추가

[개발 가이드](../AGENTS.md)

## 번역을 수정할 때

Godot의 **파일시스템**에서 아래 리소스를 더블클릭하고 **인스펙터**에서 해당 그룹을 펼칩니다. 텍스트 편집기를 사용한다면 양쪽 파일에서 같은 키를 찾아 따옴표 안의 값만 수정합니다. 리소스를 저장한 뒤 앱을 다시 실행해 확인합니다.

| 문구 | 한국어 | 영어 | 필드 정의 |
| --- | --- | --- | --- |
| 창 제목, 상단 바, 설정 탭, 버튼, 옵션, 슬라이더, 체크박스 | [labels.tres](../resources/labels.tres) | [en/labels.tres](../resources/en/labels.tres) | [label_text.gd](../resources/label_text.gd) |
| 파일 선택창, 안내와 오류, 제안 파일명, 기본 트랙명, 싱크 진행률 | [messages.tres](../resources/messages.tres) | [en/messages.tres](../resources/en/messages.tres) | [message_text.gd](../resources/message_text.gd) |
| 마우스를 올렸을 때 나오는 설명, UI 탭의 단축키와 터치 조작법 | [tooltips.tres](../resources/tooltips.tres) | [en/tooltips.tres](../resources/en/tooltips.tres) | [tooltip_text.gd](../resources/tooltip_text.gd) |
| 소수점과 부호, 색상 코드, 시간, 단위, 트랙 번호, 옥타브와 주파수 눈금 | [formats.tres](../resources/formats.tres) | [en/formats.tres](../resources/en/formats.tres) | [format_text.gd](../resources/format_text.gd) |

**장면명과 카테고리명**은 [piano_drop.tres](../resources/piano_drop.tres), [frequency_bars.tres](../resources/frequency_bars.tres), [noise_flow.tres](../resources/noise_flow.tres)에 있습니다. 장면 자체 또는 `categories` 안의 항목에서 한국어는 `title`, 영어는 `localized_titles`의 `en`을 수정합니다. 예를 들어 `Piano Drop`은 피아노 드롭 리소스 최상위의 **Localized Titles → en**에 있습니다. 화면에는 [display_title](../resources/titled_resource.gd)을 사용합니다.

창 제목은 `labels.tres`의 `window_title`에서 수정합니다. 프로젝트 이름을 바꾸면 사용자 설정 경로가 달라질 수 있습니다. 빗금 친 눈 버튼의 접근성 이름은 `hide_toolbar`, UI 탭의 조작법 제목은 `controls`입니다. 조작법 본문은 `tooltips.tres`에서 편집하며 터치 전용 설명은 `_touch`로 끝납니다. 모바일 지원 형식은 `messages.tres`의 `audio_formats_mobile`에도 반영합니다.

## 자리표시자와 서식

언어별로 자리표시자의 이름과 개수를 유지합니다. 어순과 띄어쓰기는 바꿀 수 있습니다. 예를 들어 `{visible} / {total}`은 `전체 {total}개 중 {visible}개`로 쓸 수 있습니다. `{value}px`를 `{value} px`로 바꾸면 슬라이더 값과 초기화 툴팁에 함께 적용됩니다.

| 자리표시자 | 값 |
| --- | --- |
| `{scene}`, `{source}` | `{scene}`은 현재 장면을 가리키며 배경 선택 도움말에서는 배경을 가져올 장면을 가리킵니다. `{source}`는 프리셋을 저장한 장면입니다. |
| `{percent}`, `{formats}` | 싱크 진행률, 지원하는 오디오 형식 목록 |
| `{minutes}`, `{seconds}` | 재생 시간의 분과 초 |
| `{low}`, `{high}` | 원형 눈금의 양 끝값 |
| `{filename}`, `{number}` | 보정 MIDI의 기본 이름 서식에는 확장자를 뺀 원본 이름을 넣습니다. 중복 이름 서식에는 제안한 이름과 일련번호를 넣습니다. 폴더와 확장자는 앱에서 처리합니다. |

## 기능이나 언어를 추가할 때

1. 새 필드는 표의 필드 정의와 지원하는 모든 언어의 리소스에 함께 반영합니다. 문구 관리 기준은 [공통 규칙](../AGENTS.md#문구-리소스와-로컬라이징-필수-규칙)을 따릅니다.
2. 언어를 추가할 때는 `resources/<언어 코드>/`에 네 리소스를 만들고 [localization.gd](../resources/localization.gd)의 `PACKS`에 등록합니다. `labels.language_name`에는 해당 언어의 고유 명칭을 씁니다. 모든 장면과 카테고리의 `localized_titles`에도 같은 코드를 추가합니다.
3. [main.gd](../main.gd)의 `_change_language()`가 언어를 선택하고 창과 파일 선택창, [상단 바](../ui/toolbar.gd)의 `refresh_language()`를 갱신한 뒤 저장합니다. 기능 코드에서는 현재 언어의 `Texts.labels`, `Texts.messages`, `Texts.tooltips`, `Texts.formats`를 읽습니다.
4. [test_localization.gd](../tests/test_localization.gd)의 누락, 자리표시자, 전환 검사를 유지합니다. 문구는 `ui`, 언어 저장과 복원까지 다루면 `ui,settings`를 [함께 실행](testing.md)합니다. 해당 화면을 각 언어에서 열어 잘림과 겹침도 확인합니다.
