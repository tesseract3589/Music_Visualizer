extends Resource

const Texts = preload("res://resources/localization.gd")

## 저장된 설정과 연결되는 ID입니다. 번역해도 바꾸지 않습니다.
@export var id: String
## 기본 한국어 제목입니다.
@export var title: String
## 언어 코드별 제목입니다. 예를 들어 영어 제목은 en에 입력합니다.
@export var localized_titles: Dictionary[String, String] = {}

var display_title: String:
	get:
		var translated: String = localized_titles.get(Texts.locale, "")
		return translated if translated else title
