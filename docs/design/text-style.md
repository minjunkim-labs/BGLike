# 화면 문구 말투와 영어 용어

게임 화면에 나오는 한국어와 영어 문구의 말투를 정합니다. 새 문구를 쓰거나 번역할 때 이 문서를 따릅니다. 번역 파일을 만드는 방법은 [ADR 0001](../adr/0001-gettext-localization.md)에 있습니다.

말투의 바탕은 이미 정한 규칙입니다. 문장은 `~합니다`, 플레이어에게 시키는 말은 `~하세요`(2026-12-30에 바꿈), 확인 질문은 `~하시겠습니까?`를 씁니다([전투 UI 「일반 안내 문구」](combat/combat-ui.md#일반-안내-문구-361), #361). 이 문서는 그 규칙을 나머지 문구와 영어로 넓힌 것입니다.

## 글을 줄이는 순서

2026-12-30에 정했습니다. 말투보다 먼저 봅니다. 글이 많거나 풀어 쓴 말이 낯설면 말투가 맞아도 읽히지 않기 때문입니다.

1. 플레이어의 다음 선택에 필요 없는 글은 다듬지 않고 지웁니다.
2. 그림, 숫자, 색, 자리로 이미 보이는 것은 글로 되풀이하지 않습니다.
3. 남은 글은 필요한 때에 맞춰 세 층에 나눕니다.

| 층 | 언제 보이나 | 무엇을 두나 |
| --- | --- | --- |
| 1 | 항상 | 그림, 숫자, 짧은 이름. 문장은 두지 않음 |
| 2 | 마우스를 올리면 | 이름, 핵심 효과 한 줄, 수치 |
| 3 | `F`로 고정하거나 용어에 올리면 | 조건과 예외, 계산, 용어의 뜻 |

장비 파손, 아군 피해처럼 되돌릴 수 없는 손해는 고르기 전에 1층에 보입니다. 튜토리얼은 한 단계에 한 가지를 한 줄로 알립니다.

## 목소리

**곁에서 차분하게 알려 주는 안내자**입니다. 친절하지만 수다스럽지 않습니다.

- 규칙과 숫자는 또박또박 적습니다. 농담을 섞지 않습니다.
- 재치는 이름과 직업 소개에만 둡니다. 스킬 설명은 무엇이 일어나는지만 적습니다.
- 놀라게 하거나 다그치지 않습니다. 느낌표를 쓰지 않습니다.
- 한 줄에는 한 가지만 적습니다.
- 게임에서 흔히 쓰고 뜻이 분명한 말은 그대로 씁니다. 쉬운 말로 풀면 오히려 길고 낯섭니다.
- 한국어와 영어가 같은 사람처럼 들려야 합니다. 영어는 낱말을 옮기지 않고 뜻을 새로 씁니다.

## 자리마다 쓰는 말투

| 자리 | 한국어 | 영어 |
| --- | --- | --- |
| 버튼·메뉴·이름 | 명사로 끝냅니다. 마침표 없음. `전투 시작`, `버리기` | 낱말마다 대문자, 마침표 없음. `Start Battle`, `Discard` |
| 직업 소개 | 명사로 끝냅니다. 마침표 없음. `서툰 마법 화살을 쏘는 말괄량이 활잡이` | 명사구, 마침표 없음. `A tomboy archer whose magic arrows rarely behave` |
| 스킬의 핵심 효과(적 스킬 포함) | `~합니다` 한 줄. 수치만 보면 아는 동작에는 두지 않음. `대상을 1칸 밀칩니다.` | 동사로 시작하는 한 문장. `Push a target 1 tile.` |
| 스킬 규칙 | `조건: 결과`. 조건은 짧게, 결과는 명사나 수치로 끝내고 마침표 없음. `탈출 실패: 그 턴의 이동력 0` | `When: result`. 조건은 한두 낱말, 마침표 없음. `Escape fails: Movement drops to 0 this turn` |
| 상태·능력치 설명 | 명사로 짧게 끊고 마침표 없음. 흔한 게임 용어(부여, 해제, 소멸, 판정)를 그대로 씁니다. `턴 시작 시 중첩당 피해 1d4` | 짧은 구, 마침표 없음. `Turn start: 1d4 damage per stack` |
| 용어와 상태의 뜻 | 명사로 짧게. 마지막 마침표 없음. `두 번 굴려 낮은 값 적용` | 평서문. 마지막 마침표 없음. `Roll twice and keep the lower result` |
| 고유 장비 효과 | 핵심 한 줄. 명사로 짧게 끊고 마침표 없음. 횟수는 괄호로 `(전투마다 1회)`. 조건과 예외는 다음 줄에 적고 `F`로 펼침. `보조 행동: 2칸 거리의 적을 모두 끌어옴 (전투마다 1회)` | 짧은 구, 마침표 없음. 상대는 `the target`, 플레이어 쪽은 `you` |
| 스킬 경고 | `~합니다` 온전한 문장. `아군도 걸립니다.` | 현재형 온전한 문장. `Allies are caught too.` |
| 수치 줄 | `이름: 값`. 마침표 없음. `사거리: 1~4칸` | `Name: value`. `Range: 1–4 tiles` |
| 안내·튜토리얼 | 한 단계에 한 줄, 한 가지. 시키는 말은 `~하세요`, 규칙은 `~합니다`. 화면에 보이는 것은 적지 않음. `밝은 칸을 우클릭하세요.` | 바로 시키는 말. 규칙은 평서문. `Right-click a bright tile.` |
| 확인 질문 | `~하시겠습니까?` `게임을 종료하시겠습니까?` | 짧은 질문. `Quit the game?` |
| 쓸 수 없는 이유 | 짧은 `~없음`·`~함`. 버튼과 설명 창에서 모두 같음. 마침표 없음. `집중 중에는 쓸 수 없음` | 짧은 구. 마침표 없음. `Can't use during concentration` |
| 오류 알림 | `~합니다`. 무슨 일인지 먼저, 할 일을 뒤에. | 같은 순서. `This save can't be read.` |
| 상태 이름·팝업 | 명사. `산만함`, `빗나감` | 한두 낱말. `Distracted`, `Miss` |
| 전투 기록 | `누가 무엇: 결과`. 명사로 끝내고 마침표 없음. `전사 휩쓸기: 대상 3명` | 한국어와 같은 순서, 마침표 없음. `Warrior Sweep: 3 targets` |

### 한국어에서 쓰지 않는 것

- `~한다`: 문장은 `~합니다`, 짧은 설명은 명사로 끝냅니다. 한 창에 두 말끝을 섞지 않습니다.
- 시키는 말을 `~합니다`로 적는 것. `밝은 칸을 우클릭합니다.`는 시키는 말인지 설명인지 알 수 없습니다.
- `~해 주세요`, `~할까요?`: 시키는 말은 `~하세요`, 질문은 `~하시겠습니까?`입니다. 플레이어에게 부탁하는 버그 제보 문구 하나만 `~주세요`를 씁니다.
- 줄여 만든 말(`강해짐`, `버팀`, `부림`, `쏨`). 아래 표의 게임 용어로 적습니다.
- 게임 용어를 풀어 쓴 말. 아래 표의 왼쪽을 씁니다.
- `행동1`, `최대3칸`처럼 낱말과 숫자를 붙이는 것. `행동 1`, `최대 3칸`으로 띄웁니다.
- 맵에 보이지 않는 칸 좌표(`3, 4`), `R1` 같은 줄임, 개발에서 쓰는 말(`위협`, `사선`, `입력 잠금`, `자원`). 방향은 `오른쪽 아래`처럼 화면에서 본 쪽으로, 칸은 수(`5칸`)로 적습니다.
- 다른 유닛의 상태 설명에 쓰는 `내 턴`, `나를`. 누구의 정보든 맞게 `이 유닛`으로 적습니다.

### 화면에 쓰는 게임 용어

| 쓰는 말 | 쓰지 않는 말 |
| --- | --- |
| 부여, 해제, 종료, 지속 | 걸림, 꺼짐, 끝, 만료 |
| 흡수, 소모, 발사, 소멸 | 막음, 씀, 쏨, 사라짐 |
| 저항(내성굴림 성공) | 버팀 |
| 반드시 명중 | 필중 |
| 부활, 발동 | 되살아남, 작동 |
| 판정 없음 | 굴리지 않고 |
| 주변(대각선을 포함한 8칸), 인접(대각선을 뺀 4칸) | 옆, 곁, 둘레 |
| 대상으로 지정 | 노림, 겨눔 |
| 강제 이동 | 밀리거나 끌려감 |
| 명중굴림 불리 | 공격이 불리 |
| 오브젝트 | 물체 |
| 최대 N발 | 발수, 쏘는 수 |
| 이동력 | 이동(수치의 이름일 때) |
| 막마다 N회, 전투마다 N회 | 막당, 전투당 |
| 대상 N명 | 맞을 적 N명 |
| 장착 중 | 착용 장비 |
| 절반 | ÷2 올림(올림은 `F`에서) |
| 이번 런 | 지금까지의 진행 |
| 파손 / 유지 / 성공(재련 결과) | 부서짐, 그대로, 좋아짐 |
| 베팅, 베팅 취소, 획득 | 건 조개, 거두기, 딴 조개 |

발더스 게이트 3, 메이플스토리, 던전앤파이터, 리그 오브 레전드, 월드 오브 워크래프트의 한국어 화면에서 쓰는 말과 견줘 골랐습니다(2026-12-30). 다른 화면의 문구는 고칠 때 이 표로 옮깁니다. 캐릭터 이름, 능력치 이름, `절대성공`, `절대실패`, `마법 슬롯`, `삐끗`은 기획자가 정한 말이라 그대로 씁니다.

### 영어에서 쓰지 않는 것

- 느낌표, 유행어, 줄임 낱말(`dmg`, `mvmt`). `HP`, `AC`만 줄여 씁니다. 예외로 정비의 능력치 칸은 여섯이 한 줄에 서므로 긴 이름을 세 글자(`Str`)로 줄이고, 호버 설명과 아래 설명 칸에 다 적습니다. 내성은 `DC 4` 대신 `4 이상`으로 적습니다(2026-12-30, 처음 하는 사람이 모두 뜻을 몰랐음).
- `Please`, `You can`으로 시작하는 문장. 바로 동사로 시작합니다.
- 한국어 순서를 그대로 옮긴 문장. 뜻이 같으면 다시 씁니다.
- 성별을 정하는 `he`, `she`. 유닛은 이름, `the target`, `they`로 적습니다.
- 다른 게임의 고유 이름.

개수 뒤 명사는 하나일 때와 여럿일 때를 맞춥니다(`1 turn`, `2 turns`). 코드가 `tr_n()`을 쓰지 않는 문구는 `Turns: 2`처럼 개수와 상관없는 모양으로 씁니다.

좁은 칸에서는 뜻이 분명한 짧은 낱말을 씁니다. 능력치 창의 이동력은 `Move 4/4`, 도움말 탭은 `Dice`처럼 적습니다.

## 줄바꿈과 빈자리

좁은 카드에서 글이 말의 가운데에서 끊기거나 창의 절반이 비면, 글을 억지로 나누기 전에 아래 순서로 고칩니다.

1. 글을 줄여 한 줄에 넣습니다.
2. 두 줄이 필요하면 뜻이 나뉘는 곳에서 줄을 바꿉니다. 조건과 결과를 나눕니다. `높이 2 위:` / `원거리 공격`
3. 마지막 줄에 낱말 하나만 남기지 않습니다.
4. 적을 것이 없는 칸은 테두리까지 숨기고, 카드의 남는 높이는 그림의 자리로 씁니다.

## 대표 문구

| 자리 | 한국어 | 영어 |
| --- | --- | --- |
| 버튼 | 턴 종료 | End Turn |
| 직업 소개 | 지하 굴착 도시에서 쫓겨난 두더지 인간 측량사 | A mole-folk surveyor exiled from the city below |
| 스킬의 핵심 효과 | 주사위에 따라 물이나 화염 화살을 쏩니다. | Shoot a water or fire arrow, decided by a die. |
| 스킬 규칙 | 막힌 칸, 보스: 피해만 | Blocked or a boss: Deals damage only |
| 아이템 | 전투 시작 시 마법 슬롯 1칸 추가 회복 | Restores 1 extra spell slot when battle starts |
| 튜토리얼 | 한 번 더 우클릭하면 이동합니다. | Right-click again to move. |
| 확인 | 이 저장을 지우고 새 게임을 시작하시겠습니까? | Delete this save and start a new game? |
| 이유 | 이동력을 이미 씀 | Movement already spent |
| 오류 | 저장 파일을 읽을 수 없어 게임을 이어서 할 수 없습니다. | This save can't be read, so there's no game to continue. |
| 기록 | 궁수 은신 해제 | Archer leaves Stealth |

## 영어 용어

한국어 용어의 뜻은 [GLOSSARY](../../GLOSSARY.md)를 따릅니다. 능력치 이름은 [능력치 기획서](combat/ability.md)에서 정한 영문입니다. 나머지는 개발 담당의 제안이며 기획자가 바꿀 수 있습니다.

### 규칙

| 한국어 | 영어 | 한국어 | 영어 |
| --- | --- | --- | --- |
| 힘 / 민첩 / 솜씨 | Strength / Agility / Finesse | 지능 / 의지 / 건강 | Intelligence / Will / Health |
| 행동 | action | 보조 행동 | bonus action |
| 반응 | reaction | 이동력 | movement |
| 턴 / 라운드 | turn / round | 막 / 스테이지 | act / stage |
| 칸 | tile | 높이 | height |
| 명중굴림 | attack roll | 내성굴림 | save |
| 유리 / 불리 | advantage / disadvantage | 절대성공 / 절대실패 | absolute success / absolute failure |
| 주사위 강화 | die upgrade | 스킬 포인트 | skill point |
| 스킬 강화 | skill upgrade | 배우기 / 배움 | learn / learned |
| 피해 / 회복 | damage / healing | 방어막 | shield |
| 기본 공격 | basic attack | 기회 공격 | opportunity attack |
| 마법 슬롯 | spell slot | 집중 | concentration |
| 엄폐 | cover | 곡사 | arcing shot |
| 중첩 | stack | 전투 불능 | downed |
| 낭떠러지 | pit | 장판 | ground effect |
| 정비 | gear up | 가방 | bag |
| 골드 | gold | 재련석 | refining stone |
| 상점 | shop | 흥정 / 감정 | haggle / appraise |
| 조개 수집 동아리 | Shell Club | 조개 | shell |
| 구매가 / 판매가 | buy price / sell price | 정비로 이동(거점 시설) | To Gear Up |
| 재련소 | Forge | 재련 / 분해 | refine / dismantle |
| 강화(재련으로 붙은 합) | refined | 고정 / 고정됨(재련) | hold / held |
| 파손(재련) | break, broken | 유지 / 성공(재련) | keep / success |
| 착용 조건 | requires | 내구도 | durability |
| 낙사 | fatal fall | 저항(내성굴림 성공) | resisted |
| 나무 상자 / 바위 | wooden crate / boulder | 적 공격 범위(문서의 위협 범위) | enemy attack range |
| 삐끗(장난스러운 화살) | Fizzle | N발 | arrows |
| 턴 묶음 | turn group | 명중 가산, 명중 보너스(전투의 함성) | hit bonus (칸에는 `Hit +1`) |
| 방어 가산 / 피해 보정 | defense bonus / damage bonus | 능력치 보너스(문서의 능력치 가감) | bonus |
| 부여 / 해제 / 종료 | added / removed / ended | 인접 | adjacent |
| 주변 | surrounding | 벽 모서리 | wall corner |

### 상태

| 한국어 | 영어 | 한국어 | 영어 | 한국어 | 영어 |
| --- | --- | --- | --- | --- | --- |
| 화상 | Burn | 독 | Poison | 기절 | Stunned |
| 넘어짐 | Toppled | 산만함 | Distracted | 은신 | Stealth |
| 과부하 | Overload | 기절·밀림 면역 | Stun & Push Immune | 모래갑옷 | Sand Armor |
| 물 칸 | Water Tile | 독 면역 | Poison Immune | | |

### 유닛

| 한국어 | 영어 | 한국어 | 영어 |
| --- | --- | --- | --- |
| 전사 | Warrior | 궁수 | Archer |
| 마법사 | Mage | 돌멩이 요정 | Pebble Fairy |
| 풋내기 야만인 | Rookie Barbarian | 풋내기 궁수 | Rookie Archer |
| 고철로봇-1000 | Scrapbot-1000 | 새끼 거미 | Spiderling |
| 엄마 거미 | Mother Spider | 독안개 거미 | Fog Spider |

### 스킬

| 한국어 | 영어 | 한국어 | 영어 |
| --- | --- | --- | --- |
| 휩쓸기 | Sweep | 십자 베기 | Cross Slash |
| 강철 돌진 | Steel Charge | 성스러운 장막 | Holy Veil |
| 전투의 함성 | Battle Cry | 반격 | Counter |
| 팔랑크스 | Phalanx | 괴력의 사내 | Brute Strength |
| 애기살 | baby arrow | 애기살 급조 | Whittle Arrows |
| 애기살 퍼붓기 | Baby Arrow Barrage | 활 후려치기 | Bow Bash |
| 기름병 던지기 | Oil Toss | 장난스러운 화살 | Trick Arrow |
| 장난 아닌 화살 | No-Joke Arrow | | |
| 폭죽 화살 | Firework Arrow | 반사신경 | Quick Reflexes |
| 효시 | Whistling Arrow | 은신 | Stealth |
| 무빙샷 | Moving Shot | 쐐기돌 | Keystone |
| 바위벽 | Rock Wall | 지각 해일 | Crust Wave |
| 개미지옥 | Antlion Pit | 모래폭풍 | Sandstorm |
| 바위 썰매 | Rock Sled | 모래갑옷 | Sand Armor |
| 덩굴 끌기 | Vine Pull | 두 우물 | Two Wells |
| 밀치기 | Shove | 점프 | Jump |
| 숨 고르기 | Catch Breath | 물러서며 쏘기 | Fighting Retreat |
| 새끼 낳기 | Spawn | 만능팔 | Utility Arm |
| 회전회오리 | Whirlwind Spin | 독안개 | Poison Fog |

### 아이템

| 한국어 | 영어 | 한국어 | 영어 |
| --- | --- | --- | --- |
| 철검 | Iron Sword | 단궁 | Shortbow |
| 회복 물약 | Healing Potion | 마나 물약 | Mana Potion |
| 기름병 | Oil Flask | 독안개 병 | Poison Fog Flask |
| 물병 | Water Flask | | |
| 놀부네 곳간 | Nolbu's Granary | 명예 회복 | Honor Restored |
| 고사리 갑주 | Bracken Armor | 바람 활 | Wind Bow |
| 오죽 통아 각궁 | Black Bamboo Horn Bow | 유유자적 | Wanderer's Ease |
| 지하수의 인도자 | Groundwater Guide | 흑요석 로브 | Obsidian Robe |
| 아홉 번째 목숨 | Ninth Life | | |
