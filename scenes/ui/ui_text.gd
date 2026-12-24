class_name UiText
extends RefCounted
## 줄이 바뀌는 글과 확인 창을 화면마다 같은 모양으로 맞춘다.

## ICU 줄바꿈 옵션. 기본값(`ko`)은 한글을 글자 사이에서도 끊어 "던집니/다."처럼 낱말이 갈라진다.
## phrase는 띄어쓰기에서만 끊고, 한 낱말이 줄보다 길 때만 autowrap 설정대로 낱말 안에서 끊는다. 영어 줄바꿈은 그대로다.
const PHRASE_BREAKS: String = "ko@lw=phrase"
## 확인 창 뒤의 어두운 막.
const SHADE_COLOR: Color = Color(Color("0d0f14"), 0.7)


## root와 그 아래 모든 글자의 낱말을 가르지 않게 한다.
static func keep_words(root: Node) -> void:
	_keep(root)
	for node: Node in root.find_children("*", "", true, false):
		_keep(node)


## 확인 창은 화면과 다른 뷰포트라 프로젝트의 nearest 필터를 물려받지 않아 테두리와 버튼이 뿌옇게 보인다.
static func prepare_dialog(dialog: AcceptDialog) -> void:
	dialog.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_keep(dialog.get_label())
	keep_words(dialog)


## 확인 창이 열려 있는 동안 뒤의 화면을 어둡게 해 창만 보이게 한다. 부모에 넣은 뒤에 부른다.
static func shade_behind(dialog: AcceptDialog) -> void:
	var shade: ColorRect = ColorRect.new()
	shade.name = "%sShade" % dialog.name
	shade.color = SHADE_COLOR
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.visible = dialog.visible
	dialog.add_sibling(shade)
	dialog.visibility_changed.connect(func() -> void: shade.visible = dialog.visible)


static func _keep(node: Node) -> void:
	if node is Label:
		(node as Label).language = PHRASE_BREAKS
	elif node is RichTextLabel:
		(node as RichTextLabel).language = PHRASE_BREAKS
