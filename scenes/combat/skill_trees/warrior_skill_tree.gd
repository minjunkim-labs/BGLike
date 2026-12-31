class_name WarriorSkillTree
extends CombatSkillTree
## 전사의 스킬 트리. 왼쪽 갈래는 힘, 오른쪽 갈래는 건강과 의지를 쓴다.


func _init() -> void:
	skills = ["sweep", "holy_veil", "cross_slash", "phalanx", "steel_charge", "counter", "brawn", "battle_cry"]
	ready_upgrades = skills.duplicate()
	ready_bonuses = ["sweep", "cross_slash", "battle_cry"]


func upgrade_text(skill: String, unit: CombatUnit) -> String:
	match skill:
		"sweep":
			return TranslationServer.tr("주변 8칸 모두 공격")
		"cross_slash":
			return TranslationServer.tr("처치 시 보조 행동 회복")
		"steel_charge":
			return TranslationServer.tr("명중 시 1턴 기절")
		"counter":
			return TranslationServer.tr("맞았을 때도 반격, 피해 절반")
		"holy_veil":
			return TranslationServer.tr("방어막이 있는 동안 명중 +2")
		"phalanx":
			return TranslationServer.tr("내성굴림에도 같은 보너스")
		"brawn":
			return TranslationServer.tr("빗나가도 대상의 이동력 절반")
		"battle_cry":
			return TranslationServer.tr("의지 단계만큼 피해도 증가 (+%d)") % CombatChecks.step(unit.get_ability_sides(CombatUnit.Ability.WILL))
	return ""


func bonus_text(skill: String) -> String:
	match skill:
		"sweep":
			return TranslationServer.tr("거리 2배, 14칸 공격")
		"cross_slash":
			return TranslationServer.tr("처치 시 행동 회복")
		"battle_cry":
			return TranslationServer.tr("3턴 지속")
	return ""
