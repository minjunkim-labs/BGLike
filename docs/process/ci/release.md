# 출시 태그와 버전 절차

[ADR 0005](../../adr/0005-release-target.md)에 따라 itch.io에 Windows·macOS 무료 데스크톱 빌드를 내보내고 버전 태그를 관리하는 절차입니다.
미공개 PCK 검증용 Draft는 [미공개 PCK 검증 Draft](draft-release.md)를 따릅니다.
빌드 실행 입력, 업로드 설정과 itch.io 페이지 체크리스트는 [itch.io 출시 빌드와 업로드](itch-release.md)를 따릅니다.

## 1. 버전 정하기

버전은 0.x [Semantic Versioning](https://semver.org/)을 따르며 `v0.1.0`부터 시작합니다.

- **MAJOR(`0`)**: 0.x 동안 `0`으로 고정합니다. 정식 `v1.0.0` 전환은 별도 결정으로 정합니다.
- **MINOR(`0.x.0`)**: 기능 추가, 규칙 변경, 저장 형식 변경 등 플레이 경험이나 호환성이 달라지는 출시에 올립니다.
- **PATCH(`0.0.x`)**: 버그 수정이나 작은 조정처럼 호환성을 깨지 않는 수정 출시에 올립니다.

### 저장 호환과 Draft 구분

- 0.x 동안에는 이전 버전과의 저장 호환을 보장하지 않습니다. 저장 형식이 바뀌면 [ADR 0003](../../adr/0003-save-files.md)에 따라 이전 저장 파일은 "읽을 수 없음"으로 처리하며 변환하지 않습니다.
- 미공개 검증 Draft에 쓰는 `vX.Y.Z-alpha.N`, `vX.Y.Z-beta.N` 이름은 [미공개 PCK 검증 Draft](draft-release.md) 전용입니다. 실제 출시 태그는 프리릴리스 접미사 없는 `v0.x.y` 형식만 사용합니다.

## 2. 태그 붙이기

[브랜치와 커밋 규칙](../git-conventions.md)에 따라 `release/*`, `hotfix/*` 브랜치를 두는 Git Flow는 쓰지 않습니다. 출시는 `main` 커밋에 annotated tag를 붙여 표시합니다.

1. 출시할 `main` 커밋의 전체 SHA를 정합니다.
2. 해당 `main` 커밋의 `.github/workflows/godot.yml` `push` CI와 필수 `ci` 작업이 성공했는지 확인합니다. 실패·취소·진행 중·누락된 커밋에는 태그를 붙이지 않습니다.
3. 최신 `main`을 가져온 뒤 해당 커밋에 annotated tag를 만들고 원격 저장소에 push합니다.

```sh
git fetch origin main
git tag -a v0.x.y <main-commit-sha> -m "Release v0.x.y"
git push origin v0.x.y
```

### 수정과 태그 보호

- 출시 뒤에 고칠 점이 나오면 `main`에 수정 PR을 병합한 뒤 새 PATCH 태그(예: `v0.1.1`)를 붙입니다.
- 이미 원격에 push한 태그는 덮어쓰거나 삭제하지 않습니다.

## 3. 빌드 올리기

[ADR 0005](../../adr/0005-release-target.md)에 따라 itch.io 한 곳에 무료로 배포합니다.

- **공식 대상**: Windows x86_64와 macOS universal(Apple Silicon·Intel)만 올립니다. Linux와 모바일, GitHub Releases, Steam은 대상이 아닙니다. 웹 빌드는 첫 출시에 내지 않으며 [#853](https://github.com/minjunkim-labs/BGLike/issues/853)에서 다시 정합니다.
- **서명**: 유료 코드 서명과 Apple 공증은 하지 않습니다. macOS 빌드는 Apple Silicon에서 실행되도록 ad-hoc 서명만 적용합니다.
- **업로드 채널**: itch.io의 `windows`와 `mac` 채널에 `butler`로 올립니다. 내보내기 프리셋(`export_presets.cfg`)과 패키징·업로드 workflow(`release.yml`)는 있고, 실제 첫 업로드 확인은 [#850](https://github.com/minjunkim-labs/BGLike/issues/850)에 남아 있습니다.
- **공개 범위**: 첫 출시는 itch.io 페이지를 Restricted로 올립니다. 다운로드 키를 받은 사람이나 페이지 비밀번호를 아는 사람만 들어올 수 있습니다. 비밀 링크는 Draft의 기능이고 그 링크로는 게임을 내려받을 수 없으므로 배포에 쓰지 않습니다([itch.io 안내](https://itch.io/docs/creators/access-control)). [#851](https://github.com/minjunkim-labs/BGLike/issues/851)의 대리 사양 Windows·macOS 실기 검증과 프레임 예산 측정을 통과한 뒤 Public으로 전환합니다.

## 4. itch.io 공지

빌드를 올릴 때 itch.io 페이지와 출시 안내에 다음 항목을 함께 적습니다.

1. **버전과 변경 요약**: 출시 태그(`v0.x.y`)와 이번 버전에서 바뀐 핵심 내용.
2. **최소 사양**: Windows 10 64비트, Intel UHD 620급 내장 GPU(OpenGL 3.3 이상), RAM 8GB, 1920×1080 화면.
3. **비서명 실행 안내**:
   - macOS: 앱을 한 번 두 번 클릭해 열고, 경고 창을 닫습니다. **시스템 설정 → 개인정보 보호 및 보안**을 맨 아래까지 내려 **그래도 열기**를 누르고 로그인 암호를 입력합니다. 이 버튼은 앱을 열어 본 뒤 약 1시간만 보입니다. 다음부터는 바로 열립니다.
     - 우클릭 → 열기는 안내하지 않습니다. macOS 15부터 이 방법으로는 경고를 넘길 수 없습니다([Apple 공지](https://developer.apple.com/news/?id=saqachfa), [Apple 안내](https://support.apple.com/guide/mac-help/open-an-app-by-overriding-security-settings-mh40617/mac)).
   - Windows: SmartScreen 경고가 뜨면 **추가 정보**를 누른 뒤 **실행**을 선택합니다.
4. **저장 호환 안내**: 0.x 버전 동안에는 저장 형식이 바뀌면 이전 버전의 저장 파일을 이어할 수 없을 수 있습니다.
