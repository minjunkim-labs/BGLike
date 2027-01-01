# itch.io 출시 빌드와 업로드

[Release Build and itch.io Upload](../../../.github/workflows/release.yml)은 `main` 브랜치에서 `workflow_dispatch`로만 실행합니다.
[ADR 0005](../../adr/0005-release-target.md)에 따라 Windows x86_64(`windows` 채널)와 macOS universal(`mac` 채널) 빌드를 내보내고 검증한 뒤, 선택 시 `butler`로 itch.io에 올립니다.

## 실행 입력과 동작

1. GitHub Actions에서 `Release Build and itch.io Upload`를 선택하고 브랜치를 `main`으로 둡니다.
2. `version`에 SemVer 형식(`vX.Y.Z` 또는 `vX.Y.Z-alpha.N`·`beta.N`·`rc.N`)을 입력합니다.
3. `upload_to_itch`는 기본값이 `false`입니다. `false`로 실행하면 비밀값 없이 Windows·macOS 내보내기와 `SHA256SUMS`·`metadata.json` 검증만 수행하고 Actions artifact(`release-builds`)로 남깁니다. `true`로 실행하면 `build` 성공 뒤 `upload` 작업이 `butler push`를 수행합니다.

빌드 단계는 `scripts/godot.env`에 고정한 Godot 4.8과 내보내기 템플릿(`GODOT_TEMPLATES_SHA256`)의 SHA-256을 검증해 설치한 뒤 `scripts/build_release.py`로 `export_presets.cfg`의 `"Windows Desktop"`·`"macOS"` 프리셋을 내보냅니다.
`version`은 타이틀 화면에 그대로 보입니다. Windows·macOS 파일 정보에는 숫자만 받으므로 `v0.1.0-rc.1`도 `0.1.0`(Windows는 `0.1.0.0`)으로 넣습니다. 내보낸 파일의 버전이 다르면 빌드가 실패합니다.

### 라이선스 고지

빌드는 아래 고지 파일을 함께 넣습니다. 하나라도 없거나 비었으면 내보내기 전에 실패합니다(`scripts/license_notices.py`).

| 파일 | 내용 |
|---|---|
| `COPYRIGHT.md`, `THIRD_PARTY_NOTICES.md` | 저장소의 권리 고지 |
| `LICENSE-Galmuri.txt` | 글꼴 Galmuri9·Galmuri11·Galmuri11 Bold·Galmuri14의 SIL Open Font License 1.1 전문 |
| `kenney_license.txt` | Kenney 효과음의 CC0 고지 |
| `GODOT_LICENSES.txt` | Godot의 MIT 라이선스, 엔진에 든 외부 부품의 저작권과 라이선스 전문 |

`GODOT_LICENSES.txt`는 저장소에 두지 않습니다. 빌드할 때 고정한 Godot이 자기 안의 고지를 출력하므로 엔진 판을 올리면 내용도 따라 바뀝니다.
Windows는 `BGLike.exe` 옆 `licenses/` 폴더에, macOS는 `BGLike.zip` 안의 `BGLike.app` 옆 `licenses/` 폴더에 둡니다. 앱 안에 넣으면 서명이 깨지므로 밖에 둡니다.

## 저장소 설정 (`BUTLER_API_KEY`, `ITCH_TARGET`)

`upload_to_itch: true`를 쓰기 전에 GitHub 저장소 설정(`Settings` → `Secrets and variables` → `Actions`)에 두 값을 등록합니다.

| 종류 | 이름 | 값 |
|---|---|---|
| Secret | `BUTLER_API_KEY` | itch.io Account Settings → API keys에서 발급한 butler 업로드 키 |
| Variable | `ITCH_TARGET` | `<itch-사용자>/<게임-슬러그>` (예: `minjunkim/bglike`) |

업로드 작업은 고정한 버전(`15.32.0`)의 `butler` 아카이브 SHA-256을 검증한 뒤 `${ITCH_TARGET}:windows`와 `${ITCH_TARGET}:mac` 채널에 `--userversion <version>`으로 올립니다.

## itch.io 페이지 체크리스트

첫 출시([ADR 0005](../../adr/0005-release-target.md)) 전후로 itch.io 대시보드와 게임 페이지에 아래 항목을 확인합니다.

- **공개 범위**: [출시 태그와 버전 절차 3항](release.md#3-빌드-올리기)의 공개 범위대로 둡니다.
- **macOS·Windows 실행 안내**: [출시 태그와 버전 절차 4항](release.md#4-itchio-공지)의 비서명 실행 안내를 페이지에 적습니다.
- **0.x 저장 호환 안내**: [출시 태그와 버전 절차 4항](release.md#4-itchio-공지)의 저장 호환 안내를 페이지에 적습니다. 저장 파일 형식은 [ADR 0003](../../adr/0003-save-files.md)이 정합니다.
- **버그 제보**: 제보 장소는 두 곳입니다(2026-12-09 소유자 결정). 게임 안 출처 화면의 안내는 itch.io 게임 페이지 댓글을 가리키고, 이 페이지 설명에는 itch.io 댓글과 [GitHub Issues](https://github.com/minjunkim-labs/BGLike/issues)를 모두 적습니다. 적어 줄 것은 게임 버전, 운영체제, 재현 방법입니다. 로그 파일은 `user://logs/godot.log`이며 Windows는 `%APPDATA%\game.dice.tactics\logs`, macOS는 `~/Library/Application Support/game.dice.tactics/logs`, Linux는 `~/.local/share/game.dice.tactics/logs`입니다([ADR 0003](../../adr/0003-save-files.md)). 출시 빌드에서의 경로 확인은 첫 출시 때 합니다.
