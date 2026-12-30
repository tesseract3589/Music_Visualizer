extends RefCounted

const FONT = preload("res://assets/font/GhostyRoundGhost-Regular.ttf")
const ICONS := {
	"crop": '<path d="M6 2v16h16M2 6h16v16"/>',
	"save": '<path d="M12 3v12m-5-5 5 5 5-5M3 15v4a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-4"/>',
	"sync": '<path d="M3 10v4m4-8v12m5-15v18m5-13v8m4-6v4"/>',
	"piano": '<rect x="2" y="3" width="20" height="18" rx="3"/><path d="M9 4v16M15 4v16"/><path stroke-width="3.6" d="M9 5v7M15 5v7"/>',
	"down": '<path d="m6 9 6 6 6-6"/>',
	"right": '<path d="m9 6 6 6-6 6"/>',
	"back": '<path d="m15 6-6 6 6 6"/>',
	"check": '<path d="m4 12 5 5L20 6"/>',
	"folder": '<path d="M2 18V6a2 2 0 0 1 2-2h5l3 3h7a2 2 0 0 1 2 2v1M2 18l2-7h18l-2 7a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2Z"/>',
	"start": '<path stroke-width="2.4" d="M5 5v14"/><path fill="white" d="M18 5 9 12l9 7Z"/>',
	"play": '<path d="M7 4.6Q7 3 8.5 4l11 7q1.5 1 0 2l-11 7Q7 21 7 19.4Z" fill="white" stroke="none"/>',
	"pause": '<path d="M8.5 5.5v13M15.5 5.5v13" stroke-width="4"/>',
	"settings": '<path d="m10 2-.7 2.3-2 .95-2.4-.4-2 3.5L4.6 10v4l-1.7 1.65 2 3.5 2.4-.4 2 .95L10 22h4l.7-2.3 2-.95 2.4.4 2-3.5L19.4 14v-4l1.7-1.65-2-3.5-2.4.4-2-.95L14 2Z"/><circle cx="12" cy="12" r="3.5"/>',
	"sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1"/>',
	"moon": '<path d="M20.9 14A9 9 0 0 1 10 3.1 9 9 0 1 0 20.9 14Z"/>',
	"audio": '<path d="M9 17V5l11-2v12M9 9l11-2"/><ellipse cx="6" cy="17.5" rx="3" ry="2.5"/><ellipse cx="17" cy="15.5" rx="3" ry="2.5"/>',
	"photo": '<rect x="2" y="3" width="20" height="18" rx="3"/><circle cx="8" cy="9" r="2"/><path d="m4 20 5-5 2 2 5-6 6 6"/>',
	"tracks": '<path d="M3 6h9m4 0h5M3 12h4m4 0h10M3 18h12m4 0h2"/><circle cx="14" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="18" r="2"/>',
	"close": '<path d="m6 6 12 12M6 18 18 6"/>',
	"plus": '<path d="M5 12h14M12 5v14"/>',
	"trash": '<path d="M3 6h18M9 6V3h6v3M5 6l1 13q0 2 2 2h8q2 0 2-2l1-13M10 10v7m4-7v7"/>',
	"reset": '<path d="M3 4v6h6M3.5 10a9 9 0 1 1 1 7"/>',
	"eye": '<path d="M2 12Q12-3 22 12 12 27 2 12Z"/><circle cx="12" cy="12" r="3"/>',
	"hidden": '<path d="M3 3l18 18M6.5 6.5Q3.6 8.5 2 12q5.5 10 14.5 6M10 5.2Q17.5 4 22 12q-1.1 2.2-3 4M10 10a3 3 0 0 0 4 4"/>',
}

var fg: Color
var dim: Color
var panel: Color
var surface: Color
var edge: Color
var hover: Color
var _icons := {}


func icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" fill="none" stroke="white" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">%s</svg>'
		image.load_svg_from_string(svg % ICONS[key], 2)
		_icons[key] = ImageTexture.create_from_image(image)
	return _icons[key]


func box(color: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func make_theme(light: bool) -> Theme:
	fg = Color("191a1c" if light else "f5f5f6")
	dim = Color("66686d" if light else "a4a5a9")
	panel = Color("fafafa" if light else "222326")
	edge = Color("dadbde" if light else "404146")
	surface = Color("eaeaec" if light else "333438")
	hover = Color("dedfe2" if light else "424348")
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", fg)
	theme.set_color("font_color", "LineEdit", fg)
	theme.set_color("caret_color", "LineEdit", fg)
	theme.set_color("selection_color", "LineEdit", Color(dim, 0.4))
	theme.set_stylebox("normal", "LineEdit", box(surface, 9, 10))
	theme.set_stylebox("focus", "LineEdit", box(hover, 9, 10))
	var shell := box(panel, 17)
	shell.set_border_width_all(1)
	shell.border_color = edge
	shell.shadow_color = Color(0, 0, 0, 0.24)
	shell.shadow_size = 12
	shell.shadow_offset = Vector2(0, 4)
	theme.set_stylebox("panel", "PanelContainer", shell)
	var divider := StyleBoxLine.new()
	divider.color = edge
	divider.thickness = 1
	theme.set_stylebox("separator", "HSeparator", divider)
	divider = divider.duplicate()
	divider.vertical = true
	theme.set_stylebox("separator", "VSeparator", divider)
	var tip := box(fg, 9, 12)
	tip.content_margin_top = 8
	tip.content_margin_bottom = 8
	theme.set_stylebox("panel", "TooltipPanel", tip)
	theme.set_color("font_color", "TooltipLabel", panel)
	theme.set_font_size("font_size", "TooltipLabel", 14)
	theme.set_constant("separation", "VSeparator", 1)
	theme.set_constant("separation", "HSeparator", 1)
	_button(theme, "Button", Color.TRANSPARENT, hover, fg)
	_button(theme, "Raised", surface, hover, fg)
	_button(theme, "SceneButton", surface, hover, fg)
	theme.set_constant("icon_max_width", "SceneButton", 32)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var background := theme.get_stylebox(state, "SceneButton")
		background.content_margin_left = 6
		background.content_margin_right = 30 # Room for the chevron or selection check.
		theme.set_color("icon_" + state + "_color", "SceneButton", Color.WHITE)
	_button(theme, "Inverted", fg, fg.lerp(panel, 0.14), panel)
	_button(theme, "ResetAll", Color.TRANSPARENT, surface, Color("bd2735" if light else "ff858b"))
	var line := box(edge, 2)
	line.content_margin_top = 2
	line.content_margin_bottom = 2
	var filled := line.duplicate()
	filled.bg_color = fg
	theme.set_stylebox("slider", "HSlider", line)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	for state in ["grabber", "grabber_highlight"]:
		var dot := Image.new()
		var d := 12 if state == "grabber" else 16
		dot.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 16 16"><circle cx="8" cy="8" r="8" fill="#%s"/></svg>' % [d, d, fg.to_html(false)])
		theme.set_icon(state, "HSlider", ImageTexture.create_from_image(dot))
	theme.set_stylebox("scroll", "VScrollBar", box(Color.TRANSPARENT, 4, 4))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", box(edge, 4, 4))
	return theme


func _button(theme: Theme, type: String, bg: Color, over: Color, ink: Color) -> void:
	if type != "Button":
		theme.set_type_variation(type, "Button")
	theme.set_stylebox("normal", type, box(bg, 10, 10))
	theme.set_stylebox("disabled", type, box(Color(bg, 0.12), 10, 10))
	theme.set_stylebox("hover", type, box(over, 10, 10))
	theme.set_stylebox("pressed", type, box(over.lerp(ink, 0.12), 10, 10))
	theme.set_stylebox("hover_pressed", type, box(over.lerp(ink, 0.18), 10, 10))
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	theme.set_constant("h_separation", type, 9)
	theme.set_constant("icon_max_width", type, 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var color := ink if state != "disabled" else dim
		theme.set_color("icon_" + state + "_color", type, color)
		theme.set_color("font_" + state + "_color" if state != "normal" else "font_color", type, color)
