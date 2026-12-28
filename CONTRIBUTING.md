# BGLike 참여 안내

처음 들어온 사람이 한 번 읽고 바로 일할 수 있게 정리한 한 장짜리 요약입니다. 세부 규칙은 각 절의 링크 문서가 기준입니다.

개발 중인 상업용 PC 게임입니다. 자체 코드의 [저작권과 사용 조건](COPYRIGHT.md)을 먼저 확인합니다.
외부 기여를 받을 때 사용·공개·배포 권한을 확인합니다. 기여 사실만으로 저작권 양도를 간주하지 않습니다.

## 1. 처음 할 일

1. Godot 4.8 Standard를 설치하고 `git lfs install`을 한 번 실행합니다.
2. 저장소를 복제하고 `project.godot`을 엽니다. 실행 확인은 [README](README.md)의 명령으로 합니다.
3. 저장소 hook을 켭니다. 커밋 제목 검사와 Git LFS hook이 함께 켜집니다. 저장소 안에서 한 번만 실행합니다. 이 설정은 이 저장소에만 적용되고, 다른 저장소의 hook은 그대로입니다.
   ```sh
   git config core.hooksPath .githooks
   ```
4. Discord BGLike 서버에 들어갑니다. 짧은 질문은 `#일반`, 화면을 같이 볼 때는 음성 `플레이테스트`입니다.

repo-baseline은 공통 규칙과 검사기의 원본이며 공개 저장소입니다. 개발, 빌드, PR, CI에는 필요 없습니다. 기여자는 정식 리뷰를 할 때만 https://github.com/minjunkim-labs/repo-baseline 로컬 클론이 필요합니다(소유자의 저장소 설정 확인은 [설정 기준선](docs/process/ci/repository-setup.md#기준선-검증)).

## 2. 역할

| 역할 | 하는 일 |
|---|---|
| 기획 | 기획서와 개발 요청서를 `docs/`에 쓰고, 검수 기준대로 직접 플레이해 확인합니다 |
| 개발 | 개발 요청서를 보고 개발 계획(Issue)을 쓰고, 구현해 PR을 엽니다 |
| 모두 | 필요하면 상대의 PR을 검토합니다. 동료 승인은 필수가 아닙니다. Issue 하나에 담당자는 한 명입니다 |

## 3. 일의 흐름

```
기획 논의 → 기획서·개발 요청서 PR → 개발 Issue → 브랜치 → PR → 리뷰 → squash merge → 기획 검수 → 회고
```

사람은 목표·합격 기준을 정합니다. 필수 CI와 합격 기준을 충족하면 소유자 병합 PR은 사람이 병합하거나 소유자가 PR 번호로 지시하면 로컬 에이전트가 머지 큐에 넣고, 자동 병합 PR은 에이전트가 [AGENTS.md](AGENTS.md#병합)의 상시 지시대로 머지 큐에 넣습니다. 새 Draft 쓰기 권한은 [Draft Release 절차](docs/process/ci/draft-release.md)를 따릅니다. 자세한 절차는 [협업 규칙](docs/process/workflow.md)에 있습니다.

## 4. Issue

- 코드를 바꾸는 일은 Issue부터 엽니다. 본문에 **목표, 완료 조건, 관련 문서 링크**를 적습니다. 양식이 자동으로 뜹니다. 문서나 설정만 바꾸는 작은 작업은 Issue 없이 PR만 열어도 됩니다.
- 본문은 처음 합의한 기록이므로 **고치지 않습니다.** 바뀐 것은 코멘트로 쌓습니다. 범위가 크게 바뀌면 새 Issue를 열고 옛 Issue는 링크를 남기고 닫습니다.
- 열린 Issue 목록이 곧 작업판입니다. 보드는 쓰지 않습니다. 릴리스 범위만 Milestone으로 묶습니다([Issue tracker](docs/agents/issue-tracker.md)).
- 실제 자동 AI 리뷰만 GitHub workflow·App·리뷰 설정에서 확인하고 이 저장소 범위에서 정리합니다. 외부 리뷰의 요청과 판정은 repo-baseline [POLICY §3](https://github.com/minjunkim-labs/repo-baseline/blob/main/POLICY.md)을 따릅니다. 로컬 독립 리뷰와 직접 수정을 유지합니다. 계정 탐색과 다른 저장소 연결 변경은 제외합니다. [협업 규칙](docs/process/workflow.md)을 따릅니다.

## 5. 코멘트

| 상황 | 어디에 | 어떻게 |
|---|---|---|
| 회의·채팅에서 결정 | 해당 Issue | 결정한 날짜, 결정, 이유 한 줄. 우선순위·일정과 공개하지 않을 내부 판단은 적지 않습니다([Issue tracker](docs/agents/issue-tracker.md)). 문서를 고쳐야 하면 문서 PR 링크 |
| 범위 변경 | 해당 Issue | "변경 전 → 후" 표 |
| 기획에 질문 | 해당 Issue | 선택지와 내 추천을 함께. 답이 오면 문서에 옮김 |
| 코드 리뷰 | PR | 위치·실패 조건·영향·수정 근거를 기록. 독립 리뷰와 수정은 로컬 앱에서 수행 |
| 남의 PR 브랜치에 커밋 추가 | 그 PR | 무엇을 더했는지 한 줄 |

## 6. 브랜치

- 오래 사는 브랜치는 `main` 하나입니다. `main`은 항상 Godot에서 열리고 실행됩니다.
- 모든 작업은 **최신 `main`에서 만든 짧은 브랜치**에서 합니다. 1~2일 안에 병합합니다. 길어지면 Issue를 나눕니다.
- 이름은 `<type>/<issue번호>-<짧은-설명>`입니다. 소문자, 숫자, `-`만 씁니다. 예: `feat/12-combat-base`, `docs/issue-flow`.
- 병합은 squash만 됩니다. 병합된 브랜치는 자동으로 지워집니다.

## 7. 커밋과 PR 제목

```
<type>(<scope>): <영어 명령형 설명, 소문자 시작, 마침표 없음, 72자 이내>
```

| type | 쓰는 경우 |
|---|---|
| `feat` | 플레이어가 느끼는 기능, 장면, 규칙 |
| `fix` | 버그 수정 |
| `docs` | 문서만 |
| `refactor` | 동작 그대로, 구조 정리 |
| `test` | 검증 스크립트 |
| `build` / `ci` / `chore` | 프로젝트 설정 / 워크플로우 / 그 밖의 유지 작업 |

- **PR 제목이 곧 `main`의 커밋 제목**이 됩니다. 같은 형식으로 씁니다. 예: `feat(combat): add initiative turn order`
- 본문은 한국어로 써도 됩니다. 무엇을 왜 바꿨는지 적고, 끝에 `Refs #12` 또는 마지막 PR이면 `Closes #12`를 적습니다.
- 자세한 규칙과 예시는 [브랜치와 커밋 규칙](docs/process/git-conventions.md)에 있습니다.

## 8. 문서

| 문서 | 내용 |
|---|---|
| [README](README.md) | 설치와 실행 |
| 이 문서 | 참여 방법 요약 |
| [AGENTS.md](AGENTS.md) | 구현·리뷰 문서 길잡이와 승인 경계 |
| [docs/process/workflow.md](docs/process/workflow.md) | Issue 운영, 검토와 병합, 에이전트 사용법 |
| [docs/process/git-conventions.md](docs/process/git-conventions.md) | 브랜치 이름, 커밋 메시지 |
| [코딩 규칙](docs/process/coding-standards.md), [독립 리뷰 절차](docs/agents/review.md) | Standards·Spec·Security 리뷰, 검사 근거와 사용자 요청 회고 |
| [Draft Release 절차](docs/process/ci/draft-release.md) | 미공개 Draft CD와 최종 head 승인 |
| `docs/` 기획 문서 | 전투 기획서, 개발 요청서 |
| [GLOSSARY.md](GLOSSARY.md) | 용어집. 코드, 문서, 대화에서 같은 말을 씁니다 |

- **문서는 "무엇이 정답인가"(규칙, 수치), Issue는 "지금 무엇을 하는가"(진행, 결정 기록)**입니다.
- 기획 문서도 PR로 올립니다. 필요하면 상대에게 검토를 요청합니다. 아직 정하지 않은 것은 문서 하단 `## 미정` 표에 적습니다. 본문에는 ✅·❓ 같은 마커를 쓰지 않습니다.
- 문서와 코드가 다르면 문서가 기준입니다. 다르게 만들어야 하면 먼저 Issue에 질문을 남깁니다.

## 9. 개발할 때

- 관련 Issue와 Issue가 링크한 문서를 먼저 읽습니다. 가장 작은 변경을 만듭니다.
- Godot 파일과 폴더는 `snake_case`, 새 GDScript는 타입을 명시합니다. 전역 Autoload와 추상화는 실제로 쓰는 곳이 생길 때 만듭니다.
- 같은 `.tscn`이나 LFS 바이너리를 두 사람이 동시에 고치지 않습니다. 먼저 담당을 나눕니다.
- `.godot/` 캐시와 개인 설정은 커밋하지 않습니다. 큰 바이너리는 LFS 규칙(`.gitattributes`)을 따릅니다.
- PR을 열기 전에 공백과 Python 검사를 수행합니다. 게임 변경에는 Godot import·실행·회귀 테스트를 추가합니다. [CI 범위 규칙](docs/process/ci/ci.md)을 따릅니다. 플레이가 바뀌면 편집기에서 직접 조작해 보고 PR에 적습니다. CI 통과가 조작감 확인을 대신하지 않습니다.
- PR 본문에는 변경 내용, 실행한 검증, **확인하지 못한 것**을 구분해 적습니다. 양식이 자동으로 뜹니다.
- 구현과 다른 컨텍스트에서 [REVIEW.md](REVIEW.md)로 변경분을 검토합니다. 확실한 결함을 수정·커밋한 뒤 CI를 확인합니다. 병합은 [협업 규칙](docs/process/workflow.md#브랜치와-병합)대로 머지 큐로 합니다.

## 10. 자동으로 되는 것

| 항목 | 방식 |
|---|---|
| PR 제목·브랜치 이름·공백·검사 범위 | Godot workflow가 재사용 `pr-lint`를 호출. 형식이 틀리면 CI 실패 |
| 머지 큐 리뷰 head 검사 | `merge_group`에서 `scripts/reviewed_head.py`가 본문 `## Review`의 `리뷰한 head:` SHA를 확인. 순수 문서 PR(지침·에이전트·설정·의존성·symlink 제외, 등급이 비었거나 `자동 병합`·옛 이름 `문서`. `자동 병합`이면 `docs/`와 README·CHANGELOG·CONTRIBUTING만)은 칸을 비우거나 `해당 없음`·`없음`으로 적어도 통과하나 다른 값을 적었으면 전체 SHA가 현재 head와 일치해야 함 |
| 커밋 메시지 검사, Git LFS | `.githooks/`. 1절의 설정 한 줄로 둘 다 켜짐 |
| squash merge만 허용, 병합 후 브랜치 삭제 | 저장소 설정 |
| Godot import·메인 장면·전투 회귀 검사 | GitHub Actions `godot`. 문서만 바뀌면 엔진 작업은 생략 |
| GitHub AI 리뷰 | PR을 연 세션이 PR마다 한 번 `@coderabbitai review` 댓글로 요청(자동 병합하는 문서 PR과 upgrade PR은 제외). 선택이라 병합을 막지 않음(POLICY §3). 자동 리뷰는 현재 GitHub 연결·설정에서 실제 연결만 정리. 다른 저장소·계정 연결은 유지 |
| 로컬 리뷰 / 회고 | 다른 컨텍스트에서 `REVIEW.md` 기준, 소유자 병합 PR이면 Security 추가 / 사용자 요청 시 Matt Pocock retro |
| Issue·PR 양식 | `.github/` 템플릿 |

동료 승인은 필수가 아닙니다. main 보호의 현재 적용 상태와 필수 검사 조건은 [협업 규칙](docs/process/workflow.md#현재-github-제약)을 참조합니다.
