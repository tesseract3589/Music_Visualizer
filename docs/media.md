# 미디어 처리와 배포

[개발 가이드](../AGENTS.md)

## 음원 디코딩

[audio_loader.gd](../music/audio_loader.gd)의 `EXTENSIONS`는 [main.gd](../main.gd)의 파일 선택 필터와 끌어 놓기에서 함께 사용합니다. 확장자의 대소문자는 구분하지 않습니다. 형식을 추가하면 [언어별 안내](localization.md)의 `audio_formats`와 [오디오 형식 검사](../tests/test_audio_formats.gd)도 확인합니다.

| 형식 | Windows에서 읽는 방법 | 변환 결과 |
| --- | --- | --- |
| MP3, WAV, OGG(Vorbis) | Godot에서 직접 엽니다. | 별도 변환 없음 |
| M4A(AAC·ALAC), AAC(ADTS), FLAC | [DecodeAudio.exe](../tools/windows/DecodeAudio.cs)가 Windows 기본 코덱을 사용합니다. | 44.1 kHz 스테레오 16비트 PCM |
| Ogg Opus(`.ogg`, `.opus`) | Windows x64용 [DecodeOpus.exe](../tools/windows/DecodeOpus.c)를 사용합니다. | 48 kHz 스테레오 16비트 PCM |

`.ogg`는 첫 패킷의 `OpusHead`로 Opus와 Vorbis를 구분합니다. 다른 데스크톱 운영체제에서 변환할 때는 PATH의 `ffmpeg`를 사용합니다. 변환된 임시 WAV를 메모리에 불러온 뒤 삭제하고 다음 실행에는 원본 경로를 사용합니다. 두 장면과 자동 싱크가 같은 음원 로더를 사용합니다.

## 배경과 커버 자르기

[artwork.gd](../artwork.gd)는 PNG, JPEG, WebP, BMP를 직접 읽습니다. GIF와 AVIF는 첫 프레임만 임시 PNG로 변환합니다. Windows에서는 [DecodeImage.exe](../tools/windows/DecodeImage.cs)와 해당 시스템 이미지 코덱을 사용하고, 다른 운영체제에서는 `ffmpeg`를 사용합니다. 긴 변이 4096px를 넘으면 비율을 유지하며 축소합니다.

- [자르기 화면](../ui/image_crop.gd)은 배경에 화면 비율의 사각형, 원형 막대의 커버에 원을 표시합니다. 창에 끌어 놓은 사진은 배경으로 처리합니다. 커버는 원형 유형의 **커버 아트 → 사진 선택**에서 지정합니다.
- 선택 영역을 끌어서 위치를 옮기고 휠로 크기를 바꿉니다. ✓ 또는 Enter로 적용하고 × 또는 Esc로 취소합니다. 파일명을 누르면 다시 자르고 폴더 버튼으로 다른 사진을 고릅니다. 커버 옆의 ×는 원본을 유지하고 커버만 제거합니다.
- [장면 설정](../scene_settings.gd)은 원본 경로와 0–1 범위로 정규화한 자르기 영역을 배경과 커버에 각각 저장합니다. 커버는 정사각형으로 잘라 [원형 마스크](../ui/image_crop.gdshader)를 적용합니다. 배경 사진의 밝기는 불러올 때 8 × 8개 지점을 샘플링해 계산합니다.

## 모바일 파일 선택과 형식

Android와 iOS의 [모바일 검증 절차](mobile.md)를 참고합니다. 외부 실행 파일을 사용할 수 없으므로 `AudioLoader.MOBILE_EXTENSIONS`와 `Artwork.MOBILE_EXTENSIONS`로 필터와 실제 로더를 제한합니다. MP3, WAV, OGG(Vorbis), PNG, JPEG, WebP, BMP를 지원하며 OGG 내부가 Opus이면 거절합니다. 모바일 사진은 디코딩 뒤 긴 변을 최대 2048px로 줄입니다. PC에서는 기존 4096px를 유지합니다.

[파일 경로](../media_path.gd)는 Android 문서 URI를 그대로 보존합니다. 확장자를 알 수 없어도 파일 앞부분으로 형식을 선택합니다. [자르기](../ui/image_crop.gd)에서 한 손가락으로 선택 영역을 옮기고 두 손가락 간격으로 영역 크기를 바꿉니다. 두 손가락을 오므리면 선택 영역이 작아져 적용한 사진이 더 확대됩니다.

## 릴리스 내보내기

[프로젝트](../project.godot)의 `config/version`은 Windows 파일 버전과 Android 버전 이름에 함께 쓰입니다. [내보내기 프리셋](../export_presets.cfg)은 `Windows Desktop`과 `Android`입니다. 내보내기 전에 같은 버전의 Godot 템플릿을 설치하고 출력 폴더를 만듭니다. `build/`는 Git에서 제외됩니다.

배포 시 [프로젝트 라이선스](../LICENSE)와 [폰트 라이선스](../assets/font/LICENSE)를 포함합니다. 사용한 Godot 버전의 [LICENSE.txt](https://github.com/godotengine/godot/blob/4.8-stable/LICENSE.txt)와 [COPYRIGHT.txt](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt)를 각각 `build/licenses/Godot-LICENSE.txt`와 `build/licenses/Godot-COPYRIGHT.txt`로 준비합니다. Android 프리셋은 이 네 파일을 APK에 포함합니다. Windows ZIP에는 네 파일을 `licenses/`에 담습니다.

## Windows 빌드와 배포

기본 Godot 에디터에서는 `tools/windows/`에 포함된 디코더를 바로 사용합니다. `Windows Desktop` 프리셋은 x64 실행 파일에 프로젝트 데이터를 포함하며 [Windows Audio Decoder 플러그인](../addons/audio_decoder/plugin.gd)이 아래 네 파일을 실행 파일 옆에 복사합니다. 배포할 때는 이 파일들과 `licenses/` 폴더를 함께 압축합니다.

- `DecodeAudio.exe`
- `DecodeOpus.exe`
- `DecodeImage.exe`
- [Opus-LICENSE.txt](../tools/windows/Opus-LICENSE.txt)

디코더를 다시 빌드할 때는 프로젝트 루트의 PowerShell에서 해당 스크립트를 실행합니다.

| 대상 | 명령 |
| --- | --- |
| Windows 기본 오디오 | `.\tools\windows\build.ps1` |
| Opus | `.\tools\windows\build_opus.ps1` |
| GIF와 AVIF | `.\tools\windows\build_image.ps1` |

[Opus 빌드](../tools/windows/build_opus.ps1)는 처음에 [libogg](https://www.xiph.org/downloads/), [libopus와 opusfile](https://opus-codec.org/downloads/), Zig를 `.godot/opus-build`에 내려받고 SHA-256 해시를 확인합니다. 빌드한 디코더는 오프라인에서 작동합니다.

## 개발 샘플과 폰트

로컬 음악과 이미지는 `DevSamples/`에 보관합니다. [Git 제외 목록](../.gitignore)에 있는 이 폴더는 저장소의 [MIT 라이선스](../LICENSE) 적용 대상에서 제외됩니다. 샘플별 검사 방법은 [검사 가이드](testing.md)에 있습니다.

프로젝트에 사용한 오픈소스 폰트는 [고스티 동글유령체](https://github.com/tesseract3589/Font_Ghosty_Round_Ghost/)입니다. [폰트 라이선스](../assets/font/LICENSE)를 따릅니다.
