# 미공개 PCK 검증 Draft

[Request verification draft](../../../.github/workflows/draft-release.yml)는 `workflow_dispatch`만 받습니다.
`main`의 workflow로만 실행합니다.
입력은 `vX.Y.Z-alpha.N` 또는 `vX.Y.Z-beta.N`과 소문자 40자리 source commit SHA입니다.
이 workflow는 검증한 요청 JSON만 Actions artifact로 올립니다. 제품 source는 실행하지 않습니다.
[Build verification draft](../../../.github/workflows/draft-build.yml)가 요청의 성공한 `workflow_run`을 받아 빌드와 미공개 Draft 생성을 수행합니다.
요청 실행의 성공은 접수 완료입니다. 후속 Build 실행의 성공이 Draft 생성 완료입니다.
최초 검증 후보는 `v0.1.0-alpha.1`입니다.
실행 전 [협업 규칙](../workflow.md)의 최종 head 승인 절차를 따릅니다.

## 실행 조건

1. 최종 PR의 독립 리뷰와 CI를 확인합니다.
2. 최종 head의 권한 변경과 Draft 생성에 대한 사람 승인을 받습니다.
3. 승인된 PR을 `main`에 병합합니다.
4. 병합 SHA의 `.github/workflows/godot.yml` `push` CI와 필수 `ci` 작업 성공을 확인합니다.
5. Actions에서 `Request verification draft`의 `main`을 선택합니다. 버전과 병합 SHA를 입력합니다.
6. 요청 실행과 연결된 `Build verification draft` 실행을 확인합니다. 요청만 성공한 상태를 Draft 완료로 처리하지 않습니다.

helper는 source SHA가 현재 `main`의 조상인지 확인합니다.
같은 SHA의 최신 `push main` CI만 인정합니다.
실패·취소·진행 중·누락된 CI는 허용하지 않습니다.
이미 있는 태그·Release·Draft 이름은 실패 처리합니다.
GitHub API 오류와 조회 한계도 실패 처리합니다.
모든 검증을 통과한 뒤에만 helper가 `GITHUB_OUTPUT`에 source SHA를 기록합니다.
제품 checkout은 raw 입력 대신 이 검증 출력만 사용합니다.
main 밖 SHA와 실패한 CI는 source 실행 전에 차단합니다.
`contents: read`만으로는 기본 브랜치 캐시 쓰기까지 차단하지 못하므로, source 검증을 생략하지 않습니다.

## 기존 버전의 미공개 Draft 갱신

위 실행 조건은 **신규 생성** 절차입니다. 같은 버전을 최신 source로 다시 만들 때는 기존 Draft를 백업으로 보존해 이름 충돌을 해소한 뒤 같은 workflow를 사용합니다. helper의 중복 거부·source·CI 검증과 권한은 그대로 유지합니다.

### 대상 확인과 백업

1. 사용자 승인 범위에 해당 버전의 재빌드와 미공개 Draft 갱신이 포함되는지 확인합니다. 버전·source 전체 SHA·산출물을 고정하고 해당 SHA의 `push main` CI와 필수 `ci` 성공을 확인합니다. 승인 범위가 부족하면 준비를 마친 뒤 workflow 실행 전에 승인을 받습니다.
2. `gh api repos/<owner>/<repo>/releases --paginate`에서 정확한 버전의 `name` 또는 `tag_name`을 찾고 release ID를 기록합니다. 한 건이어야 하며 `draft: true`, `prerelease: true`를 확인합니다. 공개 Release나 실제 Git tag가 있으면 이 절차로 교체하지 않습니다.
3. Draft 상세 조회는 `gh api repos/<owner>/<repo>/releases/<id>`를 사용합니다. `releases/tags/<version>`의 404만으로 Draft가 없다고 판단하지 않습니다.
4. 원본 Release JSON과 asset 전부를 작업 폴더 밖의 새 백업 폴더에 저장합니다. asset 크기·제공된 GitHub digest·`SHA256SUMS`, ZIP metadata의 기존 source SHA·엔진 pin·내부 파일 hash를 확인합니다. 로컬 묶음 검증은 `scripts/draft_release.py`의 `verify_bundle()`을 재사용할 수 있습니다. 이 함수에 전달하는 폴더에는 ZIP과 `SHA256SUMS` 두 파일만 둡니다.
5. 백업이 검증된 뒤에만 기존 Draft의 `name`과 `tag_name`을 고유한 백업 이름으로 바꿉니다. 예: `<version>-backup-<기존 source 앞 7자리>`. 기존 `target_commitish`와 asset을 보존하고 `draft: true`, `prerelease: true`를 유지합니다. 원래 버전과 백업 이름에 실제 Git tag가 없고, 다른 Release·Draft와 충돌하지 않는지 확인합니다.

### 재빌드와 완료 확인

1. 원래 버전과 승인된 새 source SHA로 `draft-release.yml`을 `main`에서 한 번 실행합니다. 요청이 성공하면 연결된 `Build verification draft`의 `build`·`draft` 완료를 기다립니다. 실행 중이면 같은 요청을 더 보내지 않고 기존 실행을 이어 확인합니다.
2. 새 Draft를 목록에서 찾고 새 release ID로 조회합니다. 원래 버전의 Draft가 한 건인지, 미공개 상태와 `target_commitish`가 맞는지 확인합니다.
3. 새 ZIP과 `SHA256SUMS`를 별도 폴더에 내려받습니다. source SHA·엔진 pin·내부 파일 hash와 asset 크기·제공된 GitHub digest를 다시 확인합니다. 저장소 밖의 임시 폴더에서 Godot 4.8 Standard `--headless --main-pack <PCK> --quit-after 3`으로 실행하고 종료 코드와 오류·경고 로그를 확인합니다.
4. 검수 Issue에 새 Draft 링크·source SHA·체크섬·요청/Build 실행과 백업 위치를 기록합니다. 사람의 직접 플레이·청취·가독성 확인은 기존 체크리스트에서 따로 확인합니다. headless 성공으로 사람 확인을 완료 표시하지 않습니다.

### 실패와 재시도

- 기존 Draft 이름을 바꾸기 전에 실패하면 원본을 그대로 둡니다.
- 이름을 바꾼 뒤 새 Draft가 생성되지 않았으면, 진행 중인 요청·Build와 실제 Git tag가 없고 이름 충돌도 없는 것을 확인한 뒤 백업 Draft의 원래 `name`·`tag_name`을 복원할 수 있습니다. asset은 검증한 백업과 대조합니다.
- 일부 asset만 올라간 새 Draft가 있으면 그 ID·상태·남은 파일을 기록하고 복구 범위를 정합니다. 완성된 이전 백업을 보존합니다. 부분 Draft가 남아 있는 상태에서 같은 버전의 신규 생성 재시도를 반복하면 중복 검사에 막힙니다.
- 원인과 현재 원격 상태를 확인한 뒤 재시도합니다. 이 절차는 공개 전환·실제 Git tag 교체·자동 덮어쓰기·자동 삭제를 허용하지 않습니다.

### 읽기 전용 로컬 검증 명령

백업 다운로드와 새 Draft 완료 확인에는 `scripts/verify_draft.py`를 사용합니다.
인증된 `gh`와 공식 Godot 4.8 Standard 실행 파일이 필요합니다. 저장소 밖의 새 폴더를 지정합니다.
release ID·버전·source SHA는 상세 조회한 값을 명시합니다. 최신 실행이나 Draft를 자동 선택하지 않습니다.

```sh
python3 scripts/verify_draft.py \
  --release-id RELEASE_ID --version v0.1.0-alpha.3 \
  --source-sha SOURCE_FULL_SHA --output /absolute/backup/new-draft \
  --godot /Applications/Godot.app/Contents/MacOS/Godot \
  --request-run-id REQUEST_RUN_ID --build-run-id BUILD_RUN_ID
```

run ID 두 옵션은 함께 지정합니다. 요청 artifact의 버전·source·run/attempt와 요청·Build의 workflow·event·main·성공 상태, Build의 `build`·`draft` 작업 성공을 확인합니다.
두 실행의 연결은 위 재빌드 절차에서 확인한 ID를 입력합니다. 이 명령은 API에 없는 부모 실행 관계를 추정하지 않습니다.
오래된 Draft 백업으로 요청 artifact가 만료되었으면 run ID 두 옵션을 함께 생략합니다. 이때 Actions 출처는 검증하지 않으며 `runs.json`은 비어 있습니다.

폴더에는 `identity.json`, `release.json`, `runs.json`, `assets/`, `runtime.log`, 성공 시 `result.json`을 남깁니다.
같은 명령은 다운로드 파일을 재사용하고 모든 검사를 다시 수행합니다. 다른 대상·변경된 asset·손상 파일·symlink는 거부합니다.
실패하면 이전 성공 결과를 지우고 종료 코드 1을 반환합니다. 손상 파일을 자동 덮어쓰지 않으므로 근거를 보존하고 새 폴더에서 다시 받습니다.

검사는 asset 크기·제공된 GitHub digest, `verify_bundle()`의 ZIP·엔진 pin·metadata·내부 hash와 SRD 권리 고지를 확인합니다.
PCK만 저장소 밖 임시 폴더에 꺼내 headless로 실행합니다. HOME·XDG 경로를 분리해 사용자 저장을 읽거나 덮어쓰지 않습니다.
이 명령은 GitHub GET만 사용합니다. Draft 이름 변경·workflow 실행·공개·삭제는 수행하지 않습니다.
성공 결과는 headless 실행 근거이며 사람의 직접 플레이·청취·가독성 확인을 대체하지 않습니다.

## 요청의 출처와 재실행

요청 artifact 이름은 `verification-request-<run_attempt>`입니다. 보관 기간은 7일입니다.
후속 helper는 run ID로 GitHub API를 조회합니다. 요청 workflow의 ID·path·활성 상태를 확인합니다.
저장소·`workflow_dispatch`·`main`·성공·완료·run attempt·head SHA를 확인합니다.
요청 head SHA도 현재 main에 포함되어야 합니다.
같은 run과 attempt의 정확한 artifact ID만 내려받습니다. 누락·중복·만료·출처 불일치는 거부합니다.
JSON은 helper checkout 밖의 임시 폴더에서 데이터로만 읽습니다.
`request.json` 하나와 4KiB 이하 크기, 허용한 필드·자료형을 검사합니다.
version·source SHA와 요청 run ID·attempt·head SHA를 다시 대조합니다.
읽기 build와 쓰기 draft는 원본 요청을 각각 다시 검증합니다. 쓰기 job은 build 출력의 source나 version만 신뢰하지 않습니다.
요청이 만료되거나 다른 attempt로 바뀌면 실패합니다. 실패한 검사나 이전 attempt의 요청을 재사용하지 않습니다.

## 패키지와 권한

읽기 권한 `build` 작업이 전체 SHA로 checkout합니다.
이 작업은 입력 source를 실행하지 않는 요청 workflow의 `workflow_run` 문맥에서 수행합니다.
GitHub는 이 문맥에 기본 브랜치 캐시의 읽기 권한만 부여합니다. source 실행은 공유 캐시를 쓸 수 없습니다.
캐시 읽기와 artifact 접근은 남습니다. token·Secret 전체 격리를 제공한다고 보고하지 않습니다.
tracked 변경이나 untracked 파일이 있으면 패키지를 만들지 않습니다.
Git LFS를 가져오고 `git lfs fsck`와 미해결 pointer 검사를 수행합니다.
기존 고정 Godot 4.8 설치 스크립트가 엔진 archive SHA-256을 확인합니다.
`Verification PCK` preset은 `--export-pack`에 필요한 exporter를 고릅니다.
`Verification PCK` preset은 기능 태그 `verification_draft`를 가집니다. 묶음은 공식 Godot 편집기 실행 파일로 열어 `OS.is_debug_build()`가 true이므로, 이 태그가 타이틀의 디버그 테스트 진입 메뉴(`TitleScreen.debug_entry`)를 끕니다([#557](https://github.com/minjunkim-labs/BGLike/issues/557)).
`Linux` preset은 제품의 Linux 지원 선언이 아닙니다.
엔진 바이너리와 export template은 패키지에 포함하지 않습니다.

PCK는 `scenes/combat/item_data.json`을 명시적으로 포함합니다.
source checkout 밖의 임시 폴더에서 PCK의 JSON을 source SHA-256과 대조합니다.
PCK에서 메인 장면과 타격음을 읽습니다.
`--headless --main-pack --quit-after 3`으로 메인 장면을 실행합니다.
명령 실패와 Godot `ERROR:`·`WARNING:`는 패키지 실패입니다.
ZIP에는 PCK, metadata, 실행 안내와 COPYRIGHT·THIRD_PARTY·Kenney·글꼴(`LICENSE-Pretendard.txt`, `LICENSE-Galmuri.txt`) 고지가 있습니다. 하나라도 없거나 비었으면 패키지를 만들지 않습니다. 엔진 바이너리를 넣지 않으므로 Godot 고지는 넣지 않습니다.
글꼴 라이선스 파일을 넣기 전에 만든 Draft는 `verify_draft.py`와 `qa_movement.py`가 그 파일이 없어도 확인합니다. 새 Draft를 올리는 단계는 그 파일이 없으면 거부합니다.
THIRD_PARTY 고지는 SRD 5.1의 CC-BY-4.0 출처 표기를 담습니다. `scripts/test_package_pck.py`가 그 문구를 확인합니다.
metadata는 버전, 실제 checkout SHA, 엔진 버전·archive hash, preset hash, LFS 근거와 파일 hash를 기록합니다.
`SHA256SUMS`는 ZIP의 SHA-256을 제공합니다.

별도 `draft` 작업만 `contents: write`를 받습니다.
이 작업은 신뢰한 workflow SHA의 release helper와 엔진 pin만 checkout합니다.
제품 source와 dependency를 checkout하거나 실행하지 않습니다.
다운로드 ZIP을 build 출력 digest와 비교합니다.
ZIP 내부 metadata와 파일 hash를 다시 확인합니다.
생성 직전에 source·CI·버전·태그를 다시 조회합니다.
Release API 입력은 항상 `draft: true`, `prerelease: true`입니다.
`target_commitish`는 source 전체 SHA입니다.
공개·덮어쓰기·삭제 입력은 없습니다.
생성 후 미공개 상태, source SHA, asset 이름·크기와 제공된 GitHub digest를 확인합니다.

## 확인과 한계

GitHub는 태그 조회·Draft 생성·asset 업로드를 하나의 transaction으로 묶지 않습니다.
후속 Build workflow의 저장소 단위 concurrency는 Draft 생성의 겹침을 막습니다.
요청 workflow는 별도 concurrency 그룹을 사용합니다. 대기 실행이 취소되면 완료로 처리하지 않습니다.
외부 사용자와의 race는 생성 후 중복 Draft·태그·asset 검사로 탐지합니다.
실패 시 일부 Draft가 남을 수 있습니다.
자동 삭제·공개 전환은 수행하지 않습니다.
사람이 남은 Draft를 확인합니다.

Draft 생성이 성공하면 사람이 asset을 내려받아 `SHA256SUMS`를 확인합니다.
ZIP metadata의 source SHA와 GitHub asset digest도 대조합니다.
Godot 4.8 Standard로 `Godot --main-pack bglike.pck`을 실행합니다.
headless smoke는 조작감·화면 가독성·OS 지원·출시 준비·공개 배포를 검증하지 않습니다.

Action pin은 [upload-artifact v7.0.2](https://github.com/actions/upload-artifact/releases/tag/v7.0.2)와 [download-artifact v8.0.2](https://github.com/actions/download-artifact/releases/tag/v8.0.2)의 공식 tag commit입니다.
Godot 명령은 [공식 command line 문서](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)를 따릅니다.
기본 브랜치 캐시의 신뢰 경계는 [CodeQL의 cache poisoning 설명](https://codeql.github.com/codeql-query-help/actions/actions-cache-poisoning-poisonable-step/)을 따릅니다.
`workflow_run`의 캐시 읽기 전용 기본값은 [GitHub의 dependency caching reference](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#cache-access-for-low-trust-workflow-triggers)를 따릅니다.
