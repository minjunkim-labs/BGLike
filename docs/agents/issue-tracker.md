# Issue tracker: GitHub

작업은 GitHub `minjunkim-labs/BGLike`의 Issues에서 관리합니다. GitHub 작업에는 `gh` CLI를 사용합니다. GitHub Actions의 실행 권한과 명령 제한은 [협업 규칙](../process/workflow.md)을 따릅니다.

기획의 규칙과 수치는 `docs/` 문서가 기준입니다. Issue에는 목표, 완료 조건, 문서 링크, 결정과 진행을 기록합니다.

## Conventions

먼저 [AGENTS.md](../../AGENTS.md), [협업 규칙](../process/workflow.md), [브랜치와 커밋 규칙](../process/git-conventions.md)을 읽습니다.

- 작업할 Issue의 본문, 라벨과 코멘트를 읽습니다. Issue에 연결된 기획 문서도 직접 엽니다.
- 새 Issue는 [Issue 양식](../../.github/ISSUE_TEMPLATE/task.md)의 `목표`, `완료 조건`, `범위와 참고` 제목을 사용합니다.
- 기존 Issue의 목표나 범위를 본문에서 다시 쓰지 않습니다. 결정과 변경은 코멘트에 남깁니다. 큰 범위 변경은 새 Issue로 나눕니다.
- 분류 역할의 이름은 [triage-labels.md](triage-labels.md)를 따릅니다. GitHub Claude 호출용 라벨은 실행 요청으로 사용하지 않습니다. 이 설정 작업은 원격 라벨을 만들거나 Issue에 붙이지 않습니다.
- 최신 `main`에서 짧은 브랜치를 만듭니다. PR은 [PR 양식](../../.github/pull_request_template.md)을 사용합니다. 관련 Issue는 `Refs #번호`, 해당 Issue를 끝내는 마지막 PR은 `Closes #번호`를 씁니다.
- Issue는 완료 조건과 검수 결과를 확인한 뒤 닫습니다. 다단계 작업은 한 단계가 끝났다는 이유만으로 닫지 않습니다.
- 우선순위와 일정은 조직의 Restricted Issue 필드(Priority, Start date, Target date)에 사람이 적습니다. 에이전트는 이 필드에 쓰지 않습니다. 도구가 필드 값을 돌려줘도 출력하거나 인용하지 않고, Issue 제목·본문·코멘트·PR·커밋에 옮기지 않습니다. `gh api`로 Issue를 읽으면 `--jq`로 필요한 칸만 고릅니다.
- 릴리스 범위는 Milestone으로 묶습니다. Milestone 이름은 버전만 씁니다(예: `v0.1.0`). 마감일을 두지 않고 설명에 날짜·우선순위·내부 판단을 쓰지 않습니다. Issue 순서를 손으로 정렬하지 않습니다.
- 리뷰 봇·리뷰 앱에게 Issue 필드 값을 묻지 않습니다. 봇 댓글에 값이 나오면 답하거나 인용하지 않고 댓글 주소를 소유자에게만 알립니다. 공개하지 않을 내부 판단은 이 저장소의 Issue·PR·커밋에 적지 않습니다. 일정 문서의 예외는 [AGENTS.md](../../AGENTS.md)에 있고, 그 밖의 규칙은 repo-baseline [WORKFLOW 「계획 관리」](https://github.com/minjunkim-labs/repo-baseline/blob/main/WORKFLOW.md#계획-관리)를 따릅니다.

저장소는 `git remote -v`로 확인합니다. 명령의 저장소가 모호하면 `--repo minjunkim-labs/BGLike`를 지정합니다.

## CLI operations

여러 줄의 본문이나 코멘트는 정확한 내용을 파일에 저장하고 `--body-file`로 전달합니다.

```sh
gh issue view <번호> --repo minjunkim-labs/BGLike --json number,title,body,labels,comments,state
gh issue list --repo minjunkim-labs/BGLike --state open --json number,title,body,labels
gh issue create --repo minjunkim-labs/BGLike --title "<제목>" --body-file <본문 파일>
gh issue comment <번호> --repo minjunkim-labs/BGLike --body-file <코멘트 파일>
gh issue edit <번호> --repo minjunkim-labs/BGLike --add-label "<라벨>"
gh issue edit <번호> --repo minjunkim-labs/BGLike --remove-label "<라벨>"
gh issue close <번호> --repo minjunkim-labs/BGLike
```

## Pull requests as a triage surface

**PRs as a request surface: no.**

기능 요청과 작업의 입력은 Issue입니다. PR은 변경을 검토하고 병합하는 곳입니다. GitHub에서 Issue와 PR은 번호를 공유하므로, 번호가 가리키는 대상을 확인합니다.

## When a skill says "publish to the issue tracker"

정해진 Issue 양식으로 GitHub Issue를 만듭니다. 기존 Issue에 기록할 결정이나 진행이면 본문을 바꾸지 않고 코멘트를 남깁니다.

## When a skill says "fetch the relevant ticket"

`gh issue view <번호> --repo minjunkim-labs/BGLike --json number,title,body,labels,comments,state`를 실행합니다. 코멘트의 결정 기록과 연결된 기획 문서도 읽습니다.

## 명세·티켓 의존성

`to-spec`·`to-tickets`·`implement-spec`는 [개발 절차](development.md)로 연결한다. 승인된 티켓은 부모 명세와 연결하고 GitHub native sub-issue·dependency를 사용한다. 지원되지 않으면 부모 참조와 명시적인 `Blocked by`를 기록한다. 선행 티켓의 실제 완료 상태와 담당자를 확인하고 준비된 작업만 선택한다. 기존 본문·코멘트·착수 소유권 규칙을 유지한다. 명세 작성·티켓 분해만으로 부모를 닫지 않으며, 구현·통합 검증·기존 병합 조건을 충족한 뒤 tracker의 완료 관례를 따른다.
