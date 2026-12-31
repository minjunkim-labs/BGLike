class_name MageSkillTree
extends CombatSkillTree
## 마법사의 스킬 트리. 왼쪽 갈래는 모래(의지), 오른쪽 갈래는 바위(솜씨)다. 피해는 모두 지능을 쓴다.
## 지각 해일, 모래폭풍, 두 우물은 아직 class_actions에 없어 배울 수 없다.
## 지금은 지각 해일을 건너뛰고 그 아래를 배울 수 있으므로, 지각 해일을 넣는 판은 저장 형식을 올린다. 올리지 않으면 그런 저장을 순서가 틀린 것으로 거부한다.


func _init() -> void:
	skills = ["stone_armor", "rock_wall", "antlion", "crust_wave", "sandstorm", "two_wells", "stone_fairy", "rock_sled"]
	ready_upgrades = []
	ready_bonuses = []
	companions = {"rock_wall_dismiss": "rock_wall"}


func upgrade_text(skill: String, _unit: CombatUnit) -> String:
	match skill:
		"stone_armor":
			return TranslationServer.tr("전투마다 %d회") % 3
		"antlion", "sandstorm", "crust_wave", "stone_fairy":
			return TranslationServer.tr("전투마다 %d회") % 2
		"two_wells":
			return TranslationServer.tr("두 번째 집중에 마법 슬롯 소모 없음")
		"rock_wall":
			return TranslationServer.tr("동시에 3개")
		"rock_sled":
			return TranslationServer.tr("전투마다 첫 번째는 마법 슬롯 소모 없음")
	return ""


func bonus_text(skill: String) -> String:
	return TranslationServer.tr("그 턴에 밀치기 1번 더") if skill == "stone_fairy" else ""


func coming_skill(skill: String) -> PackedStringArray:
	match skill:
		"crust_wave":
			return [TranslationServer.tr("지각 해일"), TranslationServer.tr("앞 3칸의 적과 아군을 2칸 밀칩니다.")]
		"sandstorm":
			return [TranslationServer.tr("모래폭풍"), TranslationServer.tr("안에서 턴을 시작하면 피해를 주는 모래바람을 부릅니다.")]
		"two_wells":
			return [TranslationServer.tr("두 우물"), TranslationServer.tr("집중을 2개까지 유지합니다.")]
	return []
