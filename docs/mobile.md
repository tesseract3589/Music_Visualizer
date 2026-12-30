# 모바일 호환성 점검

[개발 가이드](../AGENTS.md) · [검사 방법](testing.md) · [파일 형식](media.md)

Godot 4.8에서 세 장면의 Mobile 렌더링과 터치 입력을 Windows에서 확인했습니다. Android와 iOS 설치본은 아직 검증하지 않았습니다. 출시 전 우선순위는 **파일 열기·저장·재실행**, **장시간 재생 중 발열과 메모리**, **앱 전환과 오디오 장치 변경** 순입니다.

## 렌더러와 측정 결과

[프로젝트](../project.godot)는 PC에서 Forward+를 유지하고 모바일에서 Mobile을 사용합니다. 모바일은 초당 최대 60프레임으로 제한합니다. OpenGL 3 대체 경로를 허용하고 모바일용 ETC2/ASTC 텍스처 가져오기를 켰습니다. 대체 경로의 실제 사용 여부는 기기와 드라이버에 달려 있습니다. [Godot 렌더러 비교](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)와 [플랫폼별 최소 요구 사항](https://docs.godotengine.org/en/4.8/about/system_requirements.html)을 함께 확인합니다.

세 장면은 CanvasItem 셰이더, MultiMesh와 작은 데이터 텍스처를 사용합니다. Forward+ 전용 3D 조명이나 컴퓨트 셰이더에 의존하지 않습니다. 피아노 건반·타일과 충돌 빛, 주파수 막대·곡선·커버, 노이즈 플로우의 머리와 잔상 픽셀 검사가 세 렌더러에서 통과했습니다.

다음은 Windows, Intel Graphics, Godot 4.8 stable, 1280×720, 수직 동기화 해제, Dummy 오디오에서 [벤치마크](../tests/benchmark_piano_drop.gd)를 두 차례 실행한 결과입니다. 각 조건에서 준비 30프레임을 제외한 120프레임의 **95백분위 프레임 시간**을 두 실행의 범위로 표시했습니다. 휴대폰의 프레임 시간이나 배터리 소모량은 이 값으로 추정할 수 없습니다.

| 장면 | Forward+ · D3D12 | Mobile · Vulkan | Compatibility · OpenGL |
| --- | ---: | ---: | ---: |
| 피아노 드롭, 초당 음표 180개 | 2.52–2.72 ms | 1.94–2.05 ms | 2.97–3.14 ms |
| 주파수 막대, 번개 200개 동시 진동 | 1.09–1.34 ms | 0.82–1.03 ms | 3.39–3.64 ms |
| 노이즈 플로우, 밀집 구간 | 3.02–3.30 ms | 2.91–3.65 ms | 6.91–7.60 ms |

가장 많은 도형을 처리하는 장면은 [노이즈 플로우](noise-flow.md)입니다. 잔상 길이에 맞게 메시를 줄여 기본 1500ms 밀집 구간의 평균 프리미티브 수가 프레임당 307,074개에서 207,484개로 약 32% 줄었습니다. 그리기 호출은 2회입니다. 잔상 0·125·700·1500ms에서 전체 길이 메시와 픽셀을 대조합니다. 2400ms에서는 전체 메시가 필요합니다. 고해상도에서는 반투명 입자가 겹치는 면적과 주파수 막대의 반사광도 측정합니다.

## 화면과 입력

- 가로 화면의 양쪽 방향을 허용합니다. [메인 장면](../main.gd)은 [안전 영역](https://docs.godotengine.org/en/4.8/classes/class_displayserver.html#class-displayserver-method-get-display-safe-area)을 뷰포트 좌표로 바꿔 조작부에 적용합니다. 시각화는 전체 화면에 그립니다. [상단 바](../ui/toolbar.gd)는 최소 760×520 논리 영역을 확보하고 화면 비율에 따라 크기를 조절합니다. 실제 터치 영역의 물리 크기는 기기에 따라 다릅니다.
- 일반 버튼과 목록은 Godot의 GUI 입력을 사용합니다. 슬라이더와 팔레트에는 터치의 마우스 에뮬레이션을 사용합니다. [직접 처리하는 제스처](../ui/touch_gesture.gd)는 에뮬레이션 마우스를 무시하고 손가락 번호를 추적합니다. 두 손가락 중 하나만 남았을 때 이동을 재개하지 않습니다. 막대 배치와 사진 자르기에서만 두 손가락으로 크기를 바꿉니다.
- 장면 목록에 이름을 펼쳐 표시합니다. **UI → 조작법**은 모바일과 PC에 다른 안내를 표시합니다. 상단 바가 숨겨지면 탭이나 클릭 한 번으로 복원합니다. Android 뒤로 가기는 숨긴 바 복원, 메뉴 뒤로 가기, 앱 종료 순으로 처리합니다.
- [앱 일시 정지 알림](https://docs.godotengine.org/en/4.8/tutorials/inputs/handling_quit_requests.html)을 받으면 재생과 탐색 재개 예약을 멈추고 설정을 즉시 저장합니다. 복귀할 때 자동으로 소리를 내지 않습니다. 모바일에서 다시 재생할 때 오디오 출력 지연을 새로 읽습니다. 운영체제가 앱을 종료하면 다음 실행에서 재생 위치와 임시 싱크 결과는 복원되지 않습니다.

## 플랫폼별 파일과 내보내기

**Android**에서는 [시스템 문서 선택기](https://docs.godotengine.org/en/4.8/classes/class_displayserver.html#class-displayserver-method-file-dialog-show)를 사용합니다. `content://` URI는 선택한 문서의 식별자입니다. 일반 경로처럼 폴더나 확장자를 붙이지 않습니다. [파일 경로 처리](../media_path.gd)는 앞 12바이트로 음원·이미지 형식을 구별하고, MIDI와 음원을 연 뒤 또는 사진 자르기를 적용한 뒤 선택한 문서의 지속 접근 권한을 요청합니다. 전체 저장소 권한은 필요하지 않습니다.

- 제공자가 숫자 ID만 주면 표시명과 제안 파일명에 그 ID가 보일 수 있습니다. 제공자가 지속 권한을 지원하지 않거나 파일이 이동되면 다시 선택합니다. 프리셋은 원본 사진이나 접근 권한을 포함하지 않습니다. MIDI와 음원은 교체가 성공하거나 연결을 해제할 때 이전 URI의 지속 권한을 반환합니다. 사진은 다른 장면과 프리셋에서도 쓸 수 있어 유지합니다.
- 보정 MIDI를 저장할 때는 선택기가 만든 빈 대상만 허용합니다. 길이를 읽지 못하는 제공자에서는 저장이 거절될 수 있습니다. JSON도 저장 후 다시 열고, 취소·저장 공간 부족·클라우드 오프라인 상태에서 원본이 유지되는지 확인합니다.
- [Android 내보내기](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html)에 맞춰 Godot 버전과 일치하는 내보내기 템플릿과 Android 빌드 템플릿, OpenJDK 17, Android SDK를 준비합니다. [Android 프리셋](../export_presets.cfg)은 Gradle로 ARM64와 ARMv7용 APK 하나를 만듭니다. Godot 4.8의 `dataLib` 모듈이 Build Tools 35를 요청하면 해당 버전을 설치하거나 `android/build/dataLib/build.gradle`의 `android` 블록에서 `buildToolsVersion versions.buildTools`로 앱 모듈과 버전을 맞춥니다.
- 업데이트할 때는 패키지 ID `io.github.tesseract3589.musicvisualizer`와 릴리스 서명 키를 유지하고 `version/code`를 올립니다. 키 저장소 경로, 별칭, 암호는 [Godot 환경 변수](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html#class-editorexportplatformandroid-property-keystore-release) `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`로 전달할 수 있습니다. 키와 암호는 저장소와 배포본에서 제외합니다.
- `apksigner verify --verbose --print-certs`로 서명과 인증서를, `aapt2 dump badging`으로 버전과 지원 아키텍처를 확인합니다. APK에 [배포용 라이선스](media.md#릴리스-내보내기)가 들어 있고 개발용 샘플과 Windows 디코더는 없는지 확인합니다.

**iOS**에서는 Godot 4.8의 [네이티브 파일 선택기 지원 범위](https://docs.godotengine.org/en/4.8/classes/class_displayserver.html#class-displayserver-constant-feature-native-dialog-file)를 고려해 내장 파일 선택기를 앱의 Documents 폴더에서 엽니다. 경로를 얻지 못하면 앱 사용자 데이터 폴더를 사용합니다.

- [macOS와 Xcode에서 내보낼 때](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_ios.html) 프리셋의 [파일 앱 접근과 파일 공유](https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformios.html#class-editorexportplatformios-property-user-data-accessible-from-files-app) 옵션인 `user_data/accessible_from_files_app`, `user_data/accessible_from_itunes_sharing`을 켭니다. 앱 내부 설정 파일이 의도치 않게 노출되는지도 확인합니다. 다른 제공자의 파일은 먼저 앱 문서 폴더로 복사합니다. iCloud 등에서 바로 선택하려면 별도의 네이티브 문서 선택기 연동이 필요합니다.
- 앱 업데이트 후에도 저장한 문서 경로가 유효한지 확인합니다. Godot 사용자 데이터 경로는 가능한 경우 `user://` 상대 경로로 보관합니다. 외부 폴더의 절대 경로는 바뀔 수 있습니다.

## 실기기 출시 전 검사

| 우선순위 | 재현 방법 | 통과 기준과 남은 대응 |
| --- | --- | --- |
| 1 · 파일 | Android의 로컬 저장소와 클라우드, iOS의 파일 앱에서 한글·공백 파일명과 확장자 없는 문서 ID를 사용합니다. MIDI·음원·배경·커버를 연결하고 프리셋과 보정 MIDI를 저장한 뒤 앱을 종료하고 다시 엽니다. | 파일을 다시 읽고 원본 MIDI가 유지됩니다. 권한을 취소하거나 원본을 이동하면 오류 안내 후 다시 선택할 수 있어야 합니다. 권한이 누적되는지, 제공자가 쓰기와 길이 조회를 모두 지원하는지 확인합니다. |
| 1 · 메모리와 응답성 | 긴 WAV, 대형 사진, 밀집 MIDI를 번갈아 열고 노이즈 플로우 비트 분석과 자동 싱크를 함께 시작합니다. 파일을 교체하고 취소하는 동안 메모리 정점과 화면 멈춤 시간을 기록합니다. | 사진은 디코딩 후 2048px로 제한하지만 디코딩 직후에는 원본 메모리가 필요합니다. 48kHz 스테레오 16비트 WAV 10분은 PCM만 약 110MiB입니다. 자동 싱크의 160MiB 검사는 앱 전체 한도가 아닙니다. 중단이 발생하면 파일 읽기·디코딩의 비동기화와 디코딩 전 크기 검사부터 적용합니다. |
| 1 · 소리와 복귀 | 재생·탐색·분석 도중 잠금, 홈 전환, 전화, 이어폰 분리, Bluetooth 전환 후 복귀합니다. | 예기치 않은 재생과 재생 위치 점프가 없어야 합니다. 출력 장치가 바뀌면 지연을 재측정하고 오디오 포커스와 중단 알림을 기기별로 검증합니다. |
| 2 · 그래픽과 발열 | Android의 서로 다른 GPU에서 Vulkan과 GLES 3, iPhone·iPad에서 실제 선택된 드라이버를 기록합니다. 세 장면을 각 15분 이상 재생하며 첫 실행과 예열 후를 비교합니다. | 셰이더 오류, 검은 화면, 잔상 깨짐이 없어야 합니다. 60fps 목표에서는 95백분위 16.7ms를 기준으로 온도·전력·프레임 지연을 기록합니다. 초과하면 잔상 시간, 입자 수, 반사광을 낮춰 병목을 분리합니다. |
| 2 · 화면과 입력 | 가로 양방향, 노치와 홈 인디케이터, 태블릿·분할 화면, 가상 키보드에서 두 언어로 확인합니다. 버튼을 누른 채 스크롤하고 두 손가락을 서로 다른 순서로 뗍니다. | 조작부가 안전 영역에 있고 키보드 위로 입력값이 보여야 합니다. 스크롤할 때 뒤의 막대가 움직이지 않고 터치가 두 번 적용되지 않아야 합니다. |

로컬 회귀 검사는 [PowerShell 실행기](../tests/run.ps1)에서 `-Category ui,settings,piano,bars,flow,audio,midi,sync,performance -Renderer all`로 재현합니다. 시스템 선택기, 실제 권한 유지, 오디오 라우팅, 메모리 압박과 발열은 PC의 합성 입력 검사로 판정할 수 없습니다.
