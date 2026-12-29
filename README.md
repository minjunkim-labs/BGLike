# BGLike

두 사람이 만드는 Godot 4 싱글 플레이 전술 RPG의 개발 작업명입니다. 게임의 정식 이름과 세계관은 첫 플레이 가능 구간을 만든 뒤 결정합니다.

개발 중인 상업용 PC 게임입니다. 아직 출시하지 않았습니다. 기능과 화면은 변경될 수 있습니다.

## 저작권과 사용 조건

Copyright © 2026 김민준, 정이건. All rights reserved.

자체 코드와 콘텐츠에는 모든 권리를 유보합니다. 별도의 재사용 라이선스를 제공하지 않습니다.
소스 공개는 외부의 제품 출시·판매, 수정·재배포를 허락하는 의미가 아닙니다.
GitHub 약관에서 허용하는 열람·fork와 적용 법률의 예외는 유지됩니다.
영어 안내는 [LICENSE](LICENSE), 상세 조건은 [COPYRIGHT](COPYRIGHT.md), 외부 구성 요소와 자산의 조건은 [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES.md)를 참조합니다.

## 시작

- Godot 4.8 Standard와 Git LFS가 필요합니다. 이미 설치돼 있으면 그대로 씁니다.
- `git lfs install`을 한 번 실행하고 저장소를 복제합니다.
- 저장소 안에서 `git config core.hooksPath .githooks`를 한 번 실행합니다. 커밋 제목 검사·push 대상 브랜치 이름 검사·Git LFS hook이 함께 켜집니다.
- `project.godot`을 Godot에서 엽니다.
- `git pull`이나 브랜치 전환 뒤에는 실행하기 전에 편집기로 프로젝트를 한 번 열고 오른쪽 아래의 가져오기(import)가 끝날 때까지 기다립니다. 명령줄에서는 `godot --headless --path . --import`가 같은 일을 합니다. 건너뛰면 예전 그림이 나오거나 전투 화면이 비어 보입니다.
- F6으로 현재 장면을, F5로 메인 장면을 실행합니다. `scenes/combat/battle.tscn`을 F6으로 바로 실행하면 자동 저장하지 않습니다([ADR 0003](docs/adr/0003-save-files.md#전투-칸-281)).

명령줄에서는 다음으로 확인합니다.

```sh
make godot-install
make check
```

`make check`는 `.cache/godot`, macOS `/Applications/Godot.app`, `PATH`의 `godot` 순서로 설치된 4.8 편집기를 자동 탐색합니다. 다른 위치에 둔 실행 파일은 `GODOT=<실행 파일 경로> make check`로 지정합니다.
플랫폼별 설치, 버전 검사와 캐시 없는 실행은 [공통 환경](docs/process/ci/environment.md)을 따릅니다.
전투 캡처의 차례 복귀 검사와 에이전트의 화면 직접 확인(기본은 Docker 화면 밖 실행)은 [캡처 검증](docs/process/capture-verification.md)을 따릅니다.

카메라·경로 탐색·많은 유닛은 기능 테스트용 큰 맵(28×20)에서 바로 확인합니다. 저장소 루트에서 실행합니다.

```sh
godot --path . --script res://tests/large_map_battle.gd
```

`godot`은 설치한 Godot 4.8 실행 파일입니다. 이 세션만 1-1 자리에 큰 맵을 넣고 자동 저장을 끕니다. 규칙과 배치는 [맵 기준](docs/design/stages/terrain-maps.md#기능-테스트용-큰-맵-394)을 따릅니다.

실제 9개 스테이지 중 하나로 바로 들어가려면 편집기로 실행한 디버그 빌드의 타이틀에서 맨 아래 `테스트 진입 (디버그)`를 열고 `1-1`~`3-3`을 고릅니다([#512](https://github.com/minjunkim-labs/BGLike/issues/512)). 캐릭터 2명을 고르면 유니크 장비를 종류마다 하나씩 고른 막의 수치로 굴려 가방에 넣고 정비 화면부터 엽니다. 원하는 장비를 낀 뒤 `전투 준비`를 누르면 그 스테이지의 전투로 갑니다. 파티는 첫 레벨, 가득 찬 HP로 시작하고 물약은 없습니다. 이 전투는 자동 저장을 꺼서 사용자의 저장 파일을 읽거나 쓰지 않으므로 `이어하기`로 돌아올 수 없습니다. 검증용 Draft 묶음과 출시(release) 빌드에서는 이 메뉴를 만들지 않습니다.

문서·관리 파일만 바뀌면 공백과 Python 검사를 수행합니다. CI의 엔진 선택과 알림 조건은 [CI 구성](docs/process/ci/ci.md)을 따릅니다.

전투 코드에서 공간 판단은 [CombatGrid](scenes/combat/grid.gd)가 맡습니다. 경로·도달 비용·점유·사거리와 공격 미리보기를 같은 유닛 배열에서 계산합니다.
[CombatSelection](scenes/combat/selection.gd)은 동작·대상·이동 미리보기의 선택·취소·확정을 맡습니다. [battle.gd](scenes/combat/battle.gd)는 입력 좌표·화면·연출을 연결합니다.
[CombatMap](scenes/combat/map.gd)은 바닥 높이의 표시와 입력 좌표를 맞춥니다. `CombatStage.heights`에 없는 칸의 높이는 0입니다. `CombatStage.pits`는 바닥이 없는 낭떠러지 칸입니다.
턴 자원·반응·피해 실행은 [CombatActions](scenes/combat/actions.gd), 적의 선택 우선순위는 [CombatEnemyAi](scenes/combat/enemy_ai.gd)에 둡니다.

## 협업 규칙

- 처음이라면 [참여 안내](CONTRIBUTING.md)를 읽습니다. Issue, 브랜치, 커밋, 문서, 개발 규칙을 한 장으로 요약했습니다.
- 작업은 GitHub Issue에 목표와 완료 조건을 적고 시작합니다. 작은 브랜치에서 PR을 열고 필수 CI와 리뷰 지적을 처리한 뒤 squash merge합니다. 동료 승인은 필수가 아닙니다.
- [협업 절차](docs/process/workflow.md)와 [AI 에이전트 지침](AGENTS.md)을 따릅니다. Claude Code와 Codex는 `AGENTS.md`의 공통 지침을 사용합니다.
- `main`에는 보호 규칙이 있습니다. 필수 검사 `ci`(정책·smoke 결과를 모아 판정)를 통과해야 병합할 수 있습니다. 자세한 운영 규칙은 협업 절차에 있습니다.
- `.godot/` 캐시는 커밋하지 않습니다. 장면과 스크립트 등 원본 파일은 커밋합니다. `.gitattributes`에 지정된 바이너리는 Git LFS로 관리합니다.

PR의 실행 검증은 GitHub Actions가 수행합니다. [Godot 캐시 설명](docs/process/ci/ci-cache.md)은 CI 검사 서버와 Codex 원격 구현 환경의 역할을 구분합니다.

## 현재 범위

새 게임부터 3막 졸업까지 이어서 플레이할 수 있습니다. 전사·궁수·마법사 중 두 명을 골라 9개 스테이지를 차례로 싸우는 턴제 전투이고, 판정은 능력치 주사위로 합니다. 전투 사이에는 정비 화면에서 아이템을 나누고, 막 사이에는 거점 시설에 들릅니다. 이야기와 대화는 아직 없습니다.

게임 규칙과 수치는 이 README에 적지 않습니다. 아래 문서가 기준이므로, 규칙을 바꾸면 해당 문서를 고칩니다. 전체 목록은 [문서 색인](docs/README.md#3-문서-색인)에 있습니다.

| 찾는 내용 | 문서 |
| --- | --- |
| 막과 스테이지 진행, 저장과 이어하기, 막마다 회복하는 것 | [게임 구조 기획서](docs/design/game-structure.md) |
| 맵의 높이, 걷기, 점프, 낙하, 낭떠러지 | [사각 높이 격자](docs/design/game-structure.md#6-사각-높이-격자) |
| 상자·바위·물, 엄폐, 대각 이동 | [환경요소](docs/design/combat/environment.md), [은/엄폐](docs/design/combat/cover.md), [대각 이동](docs/design/combat/diagonal.md) |
| 턴 순서, 동작, 기회 공격, 상태 이상, 적의 공통 행동 규칙 | [전투 시스템 기획서](docs/design/combat/combat.md) |
| 명중굴림, 내성굴림, 피해 계산 | [능력치와 주사위 판정 기획서](docs/design/combat/ability.md) |
| 전투 화면의 배치와 조작 | [전투 화면 정보 정리](docs/design/combat/combat-ui.md#화면과-조작) |
| 직업별 능력치와 스킬 | [전사](docs/design/characters/warrior.md), [궁수](docs/design/characters/archer.md), [마법사](docs/design/characters/mage.md) |
| 몬스터마다의 수치와 행동 | [몬스터 목록](docs/design/monsters/README.md#6-몬스터-목록) |
| 스테이지별 적과 시작 위치, 지형 | [스테이지 배치](docs/design/stages/README.md), [맵 기준](docs/design/stages/terrain-maps.md) |
| 드랍, 장착, 가방, 물약, 정비 | [드랍·장착과 정비](docs/design/growth/items-loot.md) |
| 골드, 상점, 조개 수집 동아리, 재련소 | [골드와 거점](docs/design/growth/gold-hub.md) |
| 파티의 주사위 레벨 | [주사위 육성](docs/design/growth/dice-growth.md#4-주사위-레벨) |
| 게임 용어의 뜻 | [GLOSSARY](GLOSSARY.md) |

유닛 그림을 만드는 외부 제작자는 [유닛 이미지 납품 규격](docs/design/pixel-art.md#유닛-이미지-납품-규격)을 따릅니다. Windows·macOS 내보내기는 [출시 태그와 버전 절차](docs/process/ci/release.md)를 따릅니다.
