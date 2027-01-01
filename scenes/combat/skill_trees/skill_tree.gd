class_name CombatSkillTree
extends RefCounted
## 직업 하나의 스킬 트리(능력치 기획서 6-3)와 강화·절대성공 보너스를 알리는 글. 직업마다 이 폴더의 파일 하나가 이어받는다.
## 스킬의 효과는 여기 없다. 강화한 스킬의 효과는 CombatUnit.has_upgrade()를 보고 그 스킬을 처리하는 곳이 정한다.

## 스킬 자리마다 먼저 배워야 하는 자리. -1은 시작할 때 가진 기본 스킬이다. 세 직업의 모양이 같다.
const NEEDS: Array[int] = [-1, -1, 0, 1, 2, 2, 3, 3]

## NEEDS 순서의 스킬 id. 직업의 class_actions에 없는 스킬은 아직 만들지 않은 것이라 배울 수 없다.
var skills: Array[String] = []
## 효과를 만든 강화. 여기 없는 강화는 화면에 `준비 중`으로 보이고 포인트를 쓸 수 없다.
var ready_upgrades: Array[String] = []
## 보너스를 만든 스킬. 여기 없는 절대성공 보너스는 화면에 적지 않는다.
var ready_bonuses: Array[String] = []
## 강화하면 늘어난 뒤의 막당·전투당 횟수. 효과가 횟수뿐인 강화는 여기 적으면 된다(CombatActionRules.full_uses).
var upgraded_uses: Dictionary[String, int] = {}
## 따로 배우지 않고 다른 스킬과 함께 얻는 동작(바위벽 해제).
var companions: Dictionary[String, String] = {}


## 강화하면 달라지는 점 한 줄. unit의 주사위에 따라 값이 다르면 그 값도 적는다.
func upgrade_text(_skill: String, _unit: CombatUnit) -> String:
	return ""


## 절대성공이면 얻는 보너스 한 줄. 보너스가 없는 스킬은 빈 글이다.
func bonus_text(_skill: String) -> String:
	return ""


## 강화하면 따로 붙는 이름. 빈 글이면 `이름+`로 적는다.
func upgraded_name(_skill: String) -> String:
	return ""


## 아직 만들지 않은 스킬의 [이름, 한 줄 소개]. 만들면 CombatActionRules와 CombatSkillGuide로 옮기고 여기서 지운다.
func coming_skill(_skill: String) -> PackedStringArray:
	return []


## 바로 위의 먼저 배울 스킬. 기본 스킬과 트리에 없는 동작은 빈 글이다.
func parent_of(skill: String) -> String:
	var place: int = skills.find(skill)
	return "" if place < 0 or NEEDS[place] < 0 else skills[NEEDS[place]]
