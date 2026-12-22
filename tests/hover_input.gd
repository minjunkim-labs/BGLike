## QA 스크립트가 함께 쓰는 호버 입력(#964, #986). 스크립트 입력이며 OS 입력 검증은 아니다.

## 마우스를 control 가운데로 옮기고 tooltip이 뜰 때까지(최대 3초) 기다린다.
## 설명은 0.5초 뒤에 뜬다. 화면 밖 실행은 프레임이 느려 고정 대기 대신 뜰 때까지 기다린다.
## 이전 대상의 설명이 아직 떠 있을 수 있으므로 설명의 주인이 control로 바뀌었는지도 본다(#986).
static func hover(tree: SceneTree, control: Control, tooltip: HoverTooltip) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = tree.root.get_final_transform() * control.get_global_rect().get_center()
	event.global_position = event.position
	Input.parse_input_event(event)
	var waited: int = Time.get_ticks_msec()
	while not (tooltip.visible and tooltip._owner == control) and Time.get_ticks_msec() - waited < 3000:
		await tree.process_frame
