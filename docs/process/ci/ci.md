# CI 구성과 실행 범위

Godot 워크플로는 main push, main 대상 PR, 머지 큐(`merge_group`)와 수동 실행을 검사합니다.
문서 변경에도 워크플로 자체는 실행합니다. 워크플로 전체의 paths-ignore로 필수 상태 검사를 대기 상태에 두지 않습니다.

## 검사 선택

게임 검사 선택과 공백 검사는 `scope` job(`Select checks`)이 합니다. smoke는 이 job만 기다리고, 재사용 PR lint `policy / Conventions and script tests`(Python 테스트·actionlint·제목·브랜치)와 동시에 돕니다. 예전에는 smoke가 policy 전체(약 50초)를 기다렸습니다.
선택기는 PR 기준 SHA, 머지 큐의 `merge_group.base_sha` 또는 main push의 before SHA에서 가져옵니다. PR의 바뀐 파일은 GitHub이 만든 시험 병합 커밋의 첫 부모(지금의 main)와 비교합니다. PR 이벤트의 기준 SHA는 브랜치가 갈라진 지점일 수 있고, 그 뒤 main에 들어온 파일이 PR의 변경으로 잡혀 문서 PR도 smoke를 돌렸기 때문입니다([#681](https://github.com/minjunkim-labs/BGLike/pull/681)). PR이 수정한 선택기로 자신의 엔진 검사를 생략하지 않습니다.
기준 선택기가 없으면 엔진 검사를 선택합니다. 새 선택기 규칙은 main 반영 뒤 후속 변경부터 사용합니다.
`scope`는 전체 PR diff, 머지 큐의 base SHA와 main push의 before SHA를 기준으로 공백과 변경 범위를 확인합니다. policy는 Python 회귀 테스트를 실행하고, PR에서는 제목과 브랜치 규칙도 검사합니다. 머지 큐 실행은 브랜치 단계를 건너뛰고, 제목은 큐 커밋의 첫 줄(`<PR 제목> (#번호)`)에서 번호를 떼고 다시 검사합니다. PR을 연 뒤 제목만 고치면 `ci`가 다시 돌지 않으므로, 형식에 맞지 않는 제목은 머지 큐에서 막힙니다. 머지 큐 실행은 큐에 들어간 PR head가 PR 본문 Review 칸의 마지막 「리뷰한 head:」(v1 형식 「리뷰한 head와 되돌리기:」도 읽음) SHA와 같은지도 확인합니다(`scripts/reviewed_head.py`). v1 해시 복사 manifest를 지운 뒤로 이 스크립트는 저장소가 직접 고칩니다. 리뷰 뒤 커밋이 올라간 head나 그 줄이 없는 PR은 큐에서 빠집니다. Dependabot, repo-baseline 동기화 PR, 그리고 순수 문서 PR(`AGENTS.md`·`CLAUDE.md`·`REVIEW.md`·`SKILL.md`·`docs/agents/`·`.github/`·`.claude/`·`.agents/`·`.codex/`·`.cursor/`·`.baseline/`·`.mise/`·`mise/`·`prompts/`·`skills/`·`requirements*.txt`·`.env*`·symlink/submodule·비인쇄 경로 제외, `## Review`에 `쉬움`/`어려움` 등급 보고 없음)은 「리뷰한 head:」 칸이 비어 있거나 `해당 없음`·`없음`이면 통과하며, 다른 값을 적었으면 전체 40자 SHA 형식이고 현재 head와 일치해야 합니다. PR이 실수로 스크립트를 약하게 고쳐도 자기 판정은 바뀌지 않도록 base 커밋의 스크립트를 돌립니다. base 커밋을 읽지 못하면 실패하고, base에 스크립트가 없을 때만 PR 쪽 사본을 돌립니다. 이 검사는 보안 경계가 아닙니다. 큐 실행의 workflow와 앞 단계는 PR 쪽 판이고, PR 본문은 고칠 수 있는 사람이면 누구나 고칠 수 있습니다.

`baseline` job(`Baseline check`)은 `python3 -I .baseline/baseline.py check`와 `budget`을 돌립니다. repo-baseline 관리 파일, `.baseline/commands.json`과 `AGENTS.md` 명령 칸이 맞는지 봅니다. smoke는 `jdx/mise-action`으로 `.mise.toml`의 Python을 설치한 뒤 `baseline.py run setup`과 `run test`로 로컬과 같은 명령을 돌립니다. 판정 job `ci`는 policy·scope·baseline이 모두 성공해야 통과합니다.

로컬 `make repository-check`와 `make check`는 `scripts/check_whitespace.py`로
`origin/main`과 HEAD의 공통 기준점부터 커밋된 변경, 스테이징, 미스테이징 변경을 각각 검사합니다.
먼저 `git fetch origin main`으로 기준을 갱신합니다. 다른 기준은
`python3 scripts/check_whitespace.py --base <ref>`로 지정합니다. 기준 ref를 찾지 못하면 실패합니다.

policy와 `make repository-check`는 전체 scripts 탐색으로 Python 테스트를 실행합니다. 이 테스트에 `scripts/check_doc_links.py`가 있어서, 마크다운 링크·이미지·앵커와 코드·자동화 파일이 적은 `docs/` 파일 경로가 실제로 있는지 함께 검사합니다. 문서를 옮기거나 지우면 이 검사가 끊어진 곳을 알려 줍니다. Pillow가 필요한 그림 검사(다시 만든 결과와 커밋한 PNG 비교 등)는 Pillow가 없으면 건너뜁니다. policy는 `scripts/requirements-ci.txt`에 해시로 고정한 Pillow를 설치해 이 검사를 항상 돌립니다([#986](https://github.com/minjunkim-labs/BGLike/issues/986)). 로컬에서는 검사를 돌리는 Python에 같은 판을 설치하면 켜집니다. `baseline.py run check`는 mise의 Python을 쓰므로 `mise exec -- python3 -m pip install pillow==13.0.0`입니다. Pillow 판을 올리면 그림도 다시 만듭니다. 리뷰 기준은 [REVIEW.md](../../../REVIEW.md), 리뷰의 자료 선택과 사용자 요청 회고는 `docs/agents/review.md`를 따릅니다. PR 본문 형식과 리뷰는 CI가 검사하지 않습니다.

- Markdown, `docs/` 자료와 `scripts/ci_scope.py`에 명시된 관리 파일만 바뀌면 Godot 작업을 선택하지 않습니다.
- 게임 코드·장면·자산·프로젝트 설정, CI 선택기와 게임 검사 워크플로 변경은 모든 기존 Godot 검사를 선택합니다.
- 파일 이동은 이동 전·후 경로를 모두 확인합니다. 게임 파일을 문서 폴더로 옮겨도 게임 검사를 수행합니다.
- 알 수 없는 파일, 유효하지 않은 기준 SHA나 누락된 Git 이력은 게임 검사를 수행합니다.
- 수동 실행은 항상 Godot 검사를 수행합니다. PR의 edited 이벤트는 별도 PR lint workflow에서 처리합니다.
- 제목·본문 수정은 실행 중인 Godot workflow를 취소하거나 같은 이름의 smoke 검사를 skipped로 덮어쓰지 않습니다.
- main push 실행은 후속 문서 push로 취소하지 않습니다. PR 실행만 같은 PR의 후속 실행으로 취소합니다.
- main, 머지 큐와 수동 실행은 실행 ID별 concurrency 그룹을 사용합니다. 대기 중인 기능 검사도 후속 문서 push로 대체하지 않습니다.

제목 수정만으로 재사용 policy 검사의 과거 실패가 바뀌지는 않습니다.
제목 수정 후 새 커밋을 push하여 최신 제목의 policy 검사를 실행합니다. 기존 실행의 재실행은 과거 이벤트의 제목을 사용합니다.
edited 전용 lint 검사는 제목 변경을 빠르게 확인하는 보조 검사입니다. 제목을 바꾼 edited 이벤트는 제목만 검사합니다. 본문만 바꾼 edited 이벤트는 이 검사를 건너뜁니다.

Godot 작업은 headless import, 메인 장면 시작과 기존 전투·저장 회귀 테스트를 모두 수행합니다.
import와 메인 장면 검사 뒤 전투·저장 테스트를 세 자리에서 병렬 실행합니다.
가장 긴 `combat_save_test`는 스테이지를 둘로 나눠(`-- 0/2`, `-- 1/2`) 두 프로세스로 먼저 시작하고, 나머지 테스트는 빈 자리가 생기는 대로 차례로 실행합니다. 스테이지마다 시드와 전투를 새로 만들어 나눠 돌려도 검사 내용은 같습니다. `bash scripts/check_godot.sh tests/combat_save_test.gd`로 하나만 고르면 나누지 않고 전부 돌립니다.
각 테스트의 출력은 줄마다 `[테스트 이름 경과 초]`를 붙여 바로 내보냅니다. 시작과 종료 코드도 같은 형식으로 남깁니다. 두 테스트의 줄이 섞여도 접두어로 구분합니다. 테스트가 끝난 뒤 5초 안에 출력이 끝나지 않으면 실패로 처리합니다. 테스트가 `SCRIPT ERROR`나 `Failed to load script`를 출력하면 끝나기를 기다리지 않고 그 테스트의 프로세스 그룹을 멈추고 실패로 처리합니다. 런타임 스크립트 오류가 나면 테스트가 `quit()`에 닿지 않아 Godot가 끝나지 않기 때문입니다. 멈춘 뒤에 나올 출력은 남지 않습니다. 작업이 시간 제한으로 취소돼도 어느 테스트·단계까지 진행했는지 로그에 남습니다.
모든 테스트의 성공을 요구합니다.

CI는 검사 전에 `fonts-noto-cjk`의 글꼴을 Actions 캐시에서 받고(캐시가 없을 때만 apt로 설치합니다) `FONTCONFIG_FILE`로 fontconfig가 Noto CJK 폴더만 찾게 합니다. 메뉴·HUD·정비 화면은 프로젝트 글꼴 Galmuri11로 그리고, Galmuri11에 없는 글자와 맵 위 유닛 글자만 운영체제의 대체 글꼴로 그립니다([화면 확인 기준](../capture-verification.md)). Ubuntu 러너에는 한글 글꼴이 없습니다. 기본 글꼴 53개를 모두 찾게 두면 전투 장면 하나를 만드는 시간이 여러 배로 늘어, 장면을 수백 번 만드는 `combat_save_test`가 20분 제한에 닿았습니다([#430](https://github.com/minjunkim-labs/BGLike/issues/430)). 한글 글꼴만 더 설치하면 찾을 글꼴이 늘어 빨라지지 않습니다. 시스템 글꼴을 모두 끈 실행에서는 HUD 피해 팝업 위치 검사가 한 번 실패했고 원인은 확인하지 않았습니다. 그래서 Noto CJK 폴더의 글꼴만 찾게 해 화면 밖 확인과 같은 Noto Sans CJK의 실제 한글 글자 폭으로 검사합니다. apt 미러가 느려 설치에 15분이 걸려 smoke가 20분 제한에 닿은 적이 있어 매번 설치하지 않습니다. 글꼴은 캐시 키(`fonts-noto-cjk-ubuntu-24.04-v1`)가 바뀔 때까지 같은 파일입니다. 새 패키지를 받으려면 키의 `v` 숫자를 올립니다. 그때 글자 폭에 기대는 검사 결과가 달라지면 smoke 실패로 드러납니다. 글꼴을 받은 뒤 한국어 Noto Sans CJK가 보이지 않으면 이 단계가 실패합니다.
Godot는 스크립트 파싱 오류에도 0으로 끝납니다. 그래서 각 단계의 `SCRIPT ERROR`나 `Failed to load script` 출력도 실패로 처리합니다.

빠른 로컬 확인은 등록된 회귀 스크립트 한 개를 같은 검사기로 선택합니다.

```sh
bash scripts/check_godot.sh tests/combat_ai_test.gd
```

비표준 경로의 Godot을 쓰려면 앞에 `GODOT=<실행 파일 경로>`를 붙입니다.

엔진 확인·import·메인 장면 검사는 유지하고 선택한 회귀 검사만 실행합니다. 오류 로그·종료 코드·취소 정리도 전체 검사와 같습니다. 알려지지 않은 경로와 둘 이상의 인자는 Godot 실행 전에 거부합니다. `make check`와 CI는 인자 없이 기존 전체 검사를 실행합니다.

Ubuntu 24.04에서 로컬과 같은 `make godot-install`, `make godot-check`를 호출합니다.
엔진 버전·해시는 `scripts/godot.env`를 따릅니다. [공통 환경](environment.md)에 새 환경 설치와 캐시 없는 실행을 기록합니다.
검사 실패를 통과로 처리하지 않습니다. PR 병합 전에 판정 job `ci`를 확인합니다.
`ci` 작업은 `always()`로 policy·scope·baseline·smoke·export의 결과를 확인합니다. 먼저 policy와 scope가 성공인지 workflow 안에서 보고, 그다음 `scripts/ci_gate.py`가 smoke와 export를 판정합니다. 그래서 PR이 `ci_gate.py`를 고쳐도 policy·scope 실패를 통과시키지 못합니다.
policy·scope 성공과 `game=true`·smoke 성공 조합만 게임 검사를 통과합니다.
policy·scope 성공과 `game=false`·smoke skipped 조합만 문서 검사 생략을 허용합니다. scope는 `game`을 먼저 쓰고 공백 검사를 하므로, 공백 검사가 실패해도 `game=false`가 남습니다. 그래서 `ci`는 scope 결과도 성공이어야 통과시킵니다.
실패·취소·누락·알 수 없는 scope 또는 결과는 `ci`를 실패 처리합니다.
`smoke`는 문서 변경에서 skipped가 정상이라 `ci`가 `scope`가 고른 `game` 값으로 판정합니다. 서버의 필수 체크는 `ci` 하나입니다([저장소 설정](repository-setup.md)). 예전 판정 job `CI`는 서버가 `ci`만 요구하게 된 뒤 `ci`에 합쳤습니다.
재사용 작업의 실제 check 이름은 호출 작업 이름을 포함할 수 있습니다. GitHub의 해당 실행에서 이름을 확인한 뒤 보호 규칙에 지정합니다.
policy는 Python 회귀 검사 뒤 전체 workflow에 actionlint 1.7.12를 실행합니다.
공식 Linux x86_64 배포 파일의 SHA-256을 검사한 뒤 실행합니다.
Ubuntu runner의 ShellCheck로 workflow shell과 `scripts/*.sh`를 검사합니다. 도구가 없으면 실패합니다.
로컬 정적 검사 명령은 `actionlint -shellcheck=shellcheck`와 `shellcheck -x scripts/*.sh`입니다.
CI는 출시 OS 지원을 검증하지 않습니다. 검증용 PCK의 수동 미공개 Draft 절차는 [Draft CD](draft-release.md), itch.io 출시 빌드와 업로드는 [itch.io 출시](itch-release.md)를 따릅니다.
외부 Action은 전체 커밋 SHA로 고정합니다. Dependabot이 매주 수요일 Action 업데이트 PR을 엽니다.

## 출시 빌드 확인

`export` job(`Windows and macOS export`)은 [출시 빌드](itch-release.md)와 같은 `scripts/build_release.py`로 Windows와 macOS 빌드를 만들어 봅니다. 만든 파일은 올리지 않습니다. 설정 하나가 빠져 macOS 내보내기가 멈췄는데 PR 검사가 몰랐던 일([#1123](https://github.com/minjunkim-labs/BGLike/pull/1123))을 막습니다.
빌드가 되는지만 봅니다. 만든 앱을 Windows나 macOS에서 실행하지 않습니다.

`scope`가 고른 `export` 값이 `true`일 때만 돕니다. `project.godot`, `export_presets.cfg`, 빌드·설치 스크립트, 이 workflow처럼 빌드 여부를 정하는 파일이 바뀌면 고릅니다. 목록은 `scripts/ci_scope.py`의 `EXPORT_FILES`입니다. 비교할 기준을 모르거나 수동으로 실행하면 돌립니다. 기준 선택기가 이 검사를 더하기 전 판이라 `export`에 답하지 않아도 돌립니다.
smoke와 동시에 돌아서 smoke보다 빨리 끝나면 PR을 기다리는 시간은 늘지 않습니다. `ci`는 `export=true`면 성공을, `export=false`면 skipped를 요구합니다.
내보내기 템플릿(약 1.2GB)은 매번 받아 SHA-256을 확인합니다. PR마다 캐시에 넣으면 작은 캐시들이 밀려나기 때문입니다.

## 알림과 권한

CI는 Discord 같은 외부 채팅으로 알리지 않습니다. PR과 CI 결과는 GitHub에서 확인합니다.

GitHub Claude는 `baseline.py cross-review`가 다는 `@claude review` 댓글로 `.github/workflows/claude-review.yml`이 돌립니다. 로컬 독립 리뷰·필요한 보안 리뷰는 [협업 규칙](../workflow.md)을 따릅니다.

`.github/workflows/merge-queue-dequeued.yml`은 PR이 머지 큐에서 빠지면 GitHub이 준 이유와, 그 PR의 마지막 merge group 실행에서 실패·취소·시간 초과로 끝난 job을 PR에 댓글로 남깁니다(repo-baseline v2.8.2 사본, 아직 실제로 돌려 보지 않았습니다).
충돌이 있는 PR에서는 이 workflow가 돌지 않고, fork PR에서는 토큰이 읽기 전용이라 댓글을 달지 못하며, 큐를 떠나 병합된 PR에는 댓글을 달지 않습니다.
