class_name ArcherSkillTree
extends CombatSkillTree
## 궁수의 스킬 트리. 왼쪽 갈래는 솜씨, 오른쪽 갈래는 민첩을 쓴다.


func _init() -> void:
	skills = ["aegisal", "firework_arrow", "bow_bash", "trick_arrow", "whistle", "stealth", "oil_throw", "reflex"]
	ready_upgrades = skills.duplicate()
	ready_bonuses = ["aegisal", "bow_bash"]
	upgraded_uses = {"firework_arrow": 2, "whistle": 2, "stealth": 2, "oil_throw": 2, "reflex": 2}


func upgrade_text(skill: String, _unit: CombatUnit) -> String:
	match skill:
		"aegisal":
			return TranslationServer.tr("한 번에 2발")
		"firework_arrow":
			return TranslationServer.tr("막마다 %d회") % upgraded_uses[skill]
		"bow_bash":
			return TranslationServer.tr("2칸 밀침")
		"trick_arrow":
			return TranslationServer.tr("항상 화염 속성")
		"whistle", "stealth", "oil_throw", "reflex":
			return TranslationServer.tr("전투마다 %d회") % upgraded_uses[skill]
	return ""


func bonus_text(skill: String) -> String:
	match skill:
		"aegisal":
			return TranslationServer.tr("두 피해를 더함")
		"bow_bash":
			return TranslationServer.tr("대상이 넘어짐")
	return ""


func upgraded_name(skill: String) -> String:
	return TranslationServer.tr("장난 아닌 화살") if skill == "trick_arrow" else ""
