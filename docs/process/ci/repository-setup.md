# GitHub 저장소 설정

대상은 `minjunkim-labs/BGLike` / ID `1397933288` / public / `main`이다. GitHub 품질 운영은 1인 개발 기준이다. 제품 협업·권리 기록은 유지한다.

## 기준선 검증

`.github/repository-settings.json`은 기대값이다. GitHub 자동 적용 파일이 아니다. 검사기와 적용 도구는 이 저장소에 복사하지 않고 공개 [`minjunkim-labs/repo-baseline`](https://github.com/minjunkim-labs/repo-baseline)의 `tools/`를 쓴다. 관리 설정 조회 권한이 있는 로컬 `gh` 인증으로, repo-baseline을 clone한 곳에서 실행한다.

```sh
python3 <repo-baseline>/tools/apply_github_settings.py <BGLike 경로>
```

인자 없이 실행하면 읽기만 한다. 다른 값마다 현재값 → 기대값과 고칠 쓰기를 보여 준다. 소유자만 결과를 확인한 뒤 같은 명령에 `--apply`를 붙여 적용한다. 에이전트는 `--apply`와 branch protection 쓰기를 실행하지 않는다.

## 공통 정책

서버 목표값은 기준선 파일을 따른다. 1인 개발의 필수 승인은 0명이다. 리뷰한 head를 머지 큐(`merge-queue` ruleset, SQUASH)에 넣고, 큐가 `main`과 합친 결과에서 필수 CI를 다시 돌려 병합한다. `allow_auto_merge`는 `false`다.
필수 체크 기대값은 판정 job `ci` 하나다(App `15368`, `strict` false). 공통값은 repo-baseline 템플릿(`templates/github/repository-settings.json`)이 주고, 이 저장소 파일에는 저장소마다 다른 값(이름·ID·필수 체크·허용 action)만 둔다. 이 파일은 기대값이며 branch protection을 쓰지 않는다. 기존 보호·보안·주간 Dependabot을 유지한다. 미래 공개 Release immutability를 켠다.

## CodeQL

CodeQL은 default setup이다(repo-baseline 템플릿 기본값 `configured`). 분석 대상인 Actions·Python은 default setup이 분석하므로 고급 설정 workflow를 두지 않는다. 필수 체크에 추가하지 않는다.
[공식 지원 목록](https://docs.github.com/en/code-security/concepts/code-scanning/codeql/codeql-code-scanning)에 GDScript가 없다. 게임 코드는 기존 Godot 검사와 독립 리뷰로 확인한다.
분석·업로드의 ref·SHA를 확인한다. PR과 main 경고를 구분한다. 결함은 수정하고 오탐은 기록한다. 자동 dismissal은 하지 않는다.

## 머지 큐 토큰

`/enqueue` 댓글로 큐에 넣는 `enqueue.yml`은 큐 호출에만 GitHub App 토큰을 쓴다. GitHub은 `GITHUB_TOKEN`이 만든 이벤트로 workflow를 시작하지 않아서, 그 토큰으로 넣으면 `merge_group` CI가 돌지 않고 큐 시간 제한 뒤 빠진다. 검사와 답 댓글은 그대로 `github-actions[bot]`이 한다.

- App: Repository permissions의 Contents, Pull requests, Merge queues를 Read and write로 둔다. Webhook은 끈다. 이 저장소를 설치 대상에 넣는다(조직·개인 계정 여러 곳에 쓰려면 Any account로 만들어 각 계정에 설치한다).
- Actions 변수 `ENQUEUE_APP_CLIENT_ID`: App의 Client ID. Secret이 아니라 변수(저장소 또는 조직 수준)로 둔다. App 토큰을 쓰려면 이 변수를 설정해야 하며, 없으면 토큰 단계를 건너뛰고 큐에 넣지 않으며 실행 실패로 답한다.
- Actions Secret `ENQUEUE_APP_PRIVATE_KEY`: App private key(.pem 전체). 저장소 또는 조직 수준 Secret으로 둔다. 토큰을 만들지 못하면 큐에 넣지 않고 실행 실패로 답한다.

이 저장소는 minjunkim-labs 조직에 설치한 App `minjunkim-enqueue`와 조직 수준 변수·Secret을 쓴다. 개인 계정 저장소는 조직 값을 받지 못하므로 같은 이름을 저장소 수준에 둔다. 토큰 전달은 repo-baseline에도 들어가 있어 `upgrade` 뒤에도 남는다.

## 리뷰·배포 경계

2026-10-26부터 Bugbot 전용 파일·검사·실행 요구를 제거하고 자체 리뷰를 사용한다. 고유 기준은 [REVIEW.md](../../../REVIEW.md)와 리뷰 자료 선택 표에 보존한다. 서버 서비스·계정 연결은 변경하지 않는다.
기존 [Draft 절차](draft-release.md)는 유지한다. 이번 작업에서 Draft를 실행하거나 공개하지 않는다. 공개·production job이 없어 Environment는 추가하지 않는다. 새 쓰기 권한은 사람이 최종 head를 승인한다.

## 공통 기준과 관측 기록

2026-11에 repo-baseline 재설계([repo-baseline#71](https://github.com/minjunkim-labs/repo-baseline/issues/71))에 맞춰 `Review status`·`PR policy` workflow와 그 검사기를 지웠다. 해시 복사(지금은 `.baseline/baseline.json`)는 repo-baseline 동기화([repo-baseline#165](https://github.com/minjunkim-labs/repo-baseline/pull/165))로 다시 쓴다. 그 manifest가 PR 양식과 `AGENTS.md` ops 블록을 맞추고, 동기화 PR은 `baseline/sync-…` 브랜치로 온다. 리뷰 기준은 [REVIEW.md](../../../REVIEW.md)다. 기준선의 `observations`는 설명용 관측 기록이며 감사 항목을 제외하지 않는다.

## 과거 Bugbot 확인 기록

2026-10-14 대시보드는 조회 오류로 미확인이었다. 당시 YAML은 실제 실행 방식·결제의 증거로 사용하지 않았다. 기존 기준선의 Cursor 조회 기록도 `observations`에 보존하며, 이 과거 미확인을 현재 설정이나 새 실행 요구로 바꾸지 않는다.
