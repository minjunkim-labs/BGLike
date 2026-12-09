# itch.io 출시 빌드와 업로드

[Release Build and itch.io Upload](../../../.github/workflows/release.yml)은 `main` 브랜치에서 `workflow_dispatch`로만 실행합니다.
[ADR 0005](../../adr/0005-release-target.md)에 따라 Windows x86_64(`windows` 채널)와 macOS universal(`mac` 채널) 빌드를 내보내고 검증한 뒤, 선택 시 `butler`로 itch.io에 올립니다.

## 실행 입력과 동작

1. GitHub Actions에서 `Release Build and itch.io Upload`를 선택하고 브랜치를 `main`으로 둡니다.
2. `version`에 SemVer 형식(`vX.Y.Z` 또는 `vX.Y.Z-alpha.N`·`beta.N`·`rc.N`)을 입력합니다.
3. `upload_to_itch`는 기본값이 `false`입니다. `false`로 실행하면 비밀값 없이 Windows·macOS 내보내기와 `SHA256SUMS`·`metadata.json` 검증만 수행하고 Actions artifact(`release-builds`)로 남깁니다. `true`로 실행하면 `build` 성공 뒤 `upload` 작업이 `butler push`를 수행합니다.

빌드 단계는 `scripts/godot.env`에 고정한 Godot 4.7.2와 내보내기 템플릿(`GODOT_TEMPLATES_SHA256`)의 SHA-256을 검증해 설치한 뒤 `scripts/build_release.py`로 `export_presets.cfg`의 `"Windows Desktop"`·`"macOS"` 프리셋을 내보냅니다.

## 저장소 설정 (`BUTLER_API_KEY`, `ITCH_TARGET`)

`upload_to_itch: true`를 쓰기 전에 GitHub 저장소 설정(`Settings` → `Secrets and variables` → `Actions`)에 두 값을 등록합니다.

| 종류 | 이름 | 값 |
|---|---|---|
| Secret | `BUTLER_API_KEY` | itch.io Account Settings → API keys에서 발급한 butler 업로드 키 |
| Variable | `ITCH_TARGET` | `<itch-사용자>/<게임-슬러그>` (예: `minjunkim/bglike`) |

업로드 작업은 고정한 버전(`15.32.0`)의 `butler` 아카이브 SHA-256을 검증한 뒤 `${ITCH_TARGET}:windows`와 `${ITCH_TARGET}:mac` 채널에 `--userversion <version>`으로 올립니다.

## itch.io 페이지 체크리스트

첫 출시([ADR 0005](../../adr/0005-release-target.md)) 전후로 itch.io 대시보드와 게임 페이지에 아래 항목을 확인합니다.

- **공개 범위**: 처음에는 `Restricted`(비밀 링크가 있는 사람만 접근)로 둡니다. 실기 검증을 통과한 뒤 `Public`으로 전환합니다.
- **macOS 실행 안내**: 유료 Apple 공증 없이 ad-hoc 서명만 적용하므로, 처음 실행 시 **앱 우클릭 → 열기**로 실행하도록 페이지에 적습니다.
- **Windows 실행 안내**: 유료 코드 서명이 없으므로, SmartScreen 경고가 뜨면 **추가 정보 → 실행**을 누르도록 페이지에 적습니다.
- **0.x 저장 호환 안내**: `0.x` 버전 동안은 저장 파일 형식([ADR 0003](../../adr/0003-save-files.md))이 바뀔 수 있으며, 형식이 바뀌면 이전 저장을 이어할 수 없음을 안내합니다.
- **버그 제보**: 제보 장소는 두 곳입니다(2026-12-09 소유자 결정). 게임 안 출처 화면의 안내는 itch.io 게임 페이지 댓글을 가리키고, 이 페이지 설명에는 itch.io 댓글과 [GitHub Issues](https://github.com/minjunkim-labs/BGLike/issues)를 모두 적습니다. 적어 줄 것은 게임 버전, 운영체제, 재현 방법입니다. 로그 파일은 `user://logs/godot.log`이며 Windows는 `%APPDATA%\BGLike\logs`, macOS는 `~/Library/Application Support/BGLike/logs`, Linux는 `~/.local/share/BGLike/logs`입니다([ADR 0003](../../adr/0003-save-files.md)). 출시 빌드에서의 경로 확인은 첫 출시 때 합니다.
