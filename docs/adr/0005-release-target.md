# 0005. itch.io에 Windows·macOS 데스크톱 빌드를 무료로 낸다

- 상태: 채택 (2026-12-01)
- 구분: 제품 결정. 소유자가 [#839](https://github.com/minjunkim-labs/BGLike/issues/839)에서 정했다.
- 관련: [ADR 0002](0002-resolution.md), [ADR 0003](0003-save-files.md), [ADR 0004](0004-compatibility-renderer.md), [#836](https://github.com/minjunkim-labs/BGLike/issues/836)

## 맥락

지금까지는 "PC 화면"만 전제했다([ADR 0002](0002-resolution.md)). 플랫폼 내보내기, 실제 기기 검증, 출시 태그는 "대상 플랫폼을 정한 뒤"로 미뤘다. [#836](https://github.com/minjunkim-labs/BGLike/issues/836)에서 성능을 고칠 때 "얼마나 느리면 문제인가"를 판단할 기준 기기가 없었다. 렌더러는 [ADR 0004](0004-compatibility-renderer.md)에서 Compatibility로 정했다.

## 결정

1. 배포: itch.io 한 곳에 무료로 낸다. GitHub Releases, Steam, 모바일은 대상이 아니다.
2. 대상: Windows x86_64와 macOS universal(Apple Silicon·Intel)만 공식 대상으로 둔다. Linux 빌드는 공식 대상이 아니다.
3. 웹 빌드: 첫 출시에는 내지 않는다. 다시 정하는 일은 [#853](https://github.com/minjunkim-labs/BGLike/issues/853)에서 한다.
4. 서명: 유료 코드 서명과 Apple 공증은 하지 않는다. macOS는 Apple Silicon에서 실행되도록 ad-hoc 서명만 한다. itch.io 페이지에 실행 방법을 안내한다. macOS는 시스템 설정의 `그래도 열기`, Windows는 SmartScreen 추가 정보 → 실행이다. 2026-12-27에 macOS 방법을 우클릭 → 열기에서 바꿨다. macOS 15부터 우클릭으로는 경고를 넘길 수 없다([출시 절차 4항](../process/ci/release.md#4-itchio-공지)).
5. 최소 사양: 대리 사양을 기준으로 한다. Windows 10 64비트, Intel UHD 620급 내장 GPU(OpenGL 3.3 이상), RAM 8GB, 1920×1080 화면이다.
6. 프레임 예산: 최소 사양 기기의 1920×1080에서 60fps를 목표로 한다. `tests/frame_time_qa.gd`(창 실행 `--disable-vsync`, 1-1, 40칸, 3회)로 재고 합격선은 다음과 같다.
   - `step_spike_median_ms` ≤ 16.7ms: 칸 도착 프레임의 중앙값이 한 프레임 안에 든다.
   - `spike_max_ms` ≤ 33.3ms: 가장 긴 프레임도 두 프레임을 넘지 않는다.
7. 저장 폴더: 첫 출시 전에 `application/config/use_custom_user_dir`를 켜고 `custom_user_dir_name`을 `game.dice.tactics`로 둔다. macOS 앱 ID(`application/bundle_identifier`)도 같은 값이다. 게임 이름을 바꿔도, 출시한 뒤에도 이 값은 바꾸지 않는다([#900](https://github.com/minjunkim-labs/BGLike/issues/900)). 끄면 Godot은 `Godot/app_userdata/<게임 이름>` 아래에 저장한다.
8. 버전: 0.x SemVer를 쓰고 `v0.1.0`부터 시작한다. 태그는 출시한 `main` 커밋에 붙인다. 0.x 동안에는 저장 호환을 약속하지 않는다. 형식이 바뀌면 [ADR 0003](0003-save-files.md)에 따라 이전 저장은 "읽을 수 없음"이 된다.
9. 공개 범위: itch.io 페이지를 처음에는 Restricted(다운로드 키나 비밀번호를 받은 사람만)로 연다. 실기 검증을 통과하면 Public으로 바꾼다.

## 근거

- 플레이할 사람은 무료 데스크톱 게임을 받는다. itch.io는 무료로 올릴 수 있다. 업로드 도구 butler는 CI에서 쓸 수 있다. 채널을 하나로 두면 버전을 맞출 곳도 하나다.
- 유료 개발자 계정이 없다. 무료 배포라 경고 창은 실행 안내로 대신한다. Apple Silicon은 서명이 전혀 없는 실행 파일을 막는다. ad-hoc 서명은 Godot 내보내기의 기본값이라 비용이 없다.
- 웹 빌드의 렌더러 조건은 ADR 0004로 채웠다. 남은 걸림돌은 두 가지다.
  - 웹의 `user://`는 브라우저 저장소(IndexedDB)다. 캐시를 지우면 사라지고, ADR 0003의 원자적 바꿔치기는 웹에서 검증하지 않았다.
  - 최소 창 1280×720([ADR 0002](0002-resolution.md))이 itch.io 임베드보다 크다.
- 실제 최약 기기를 아직 모른다. 그래서 흔한 구형 노트북급 내장 GPU를 대리 사양으로 둔다. ADR 0004에서 Apple M4 Pro로 잰 1080p 값은 칸 도착 중앙값 6.1–9.5ms, 최대 18.4–21.9ms였다. 합격선은 그보다 약한 기기에서 여유가 있는지를 본다.
- 저장 폴더 이름은 출시 뒤에 바꾸면 기존 플레이어의 저장이 사라진 것처럼 보인다. 첫 출시 전에만 비용 없이 바꿀 수 있다. 정식 이름은 공개 전까지 정하므로 이름이 들어가지 않는 값을 먼저 고정한다. 앱 ID와 값을 하나로 맞추면 관리할 값이 하나이고, 다른 게임의 폴더와 겹칠 가능성이 낮다. 둘이 함께 만드는 게임이라 한 사람의 이름은 넣지 않는다. `dice`와 `tactics`는 정식 이름이 아니라 주사위 전술 게임이라는 뜻의 개발용 별명이다. `dice`는 능력치가 모두 주사위인 핵심 규칙([능력치와 주사위 판정](../design/combat/ability.md))에서 땄고, 정식 이름이 정해져도 그대로 둔다.

## 결과

- 후속 작업:
  - [#850](https://github.com/minjunkim-labs/BGLike/issues/850): 내보내기 프리셋, CI 패키징, butler 업로드, 저장 폴더 설정.
  - [#851](https://github.com/minjunkim-labs/BGLike/issues/851): 대리 사양 Windows와 macOS 실기 실행, 프레임 예산 측정.
  - [#852](https://github.com/minjunkim-labs/BGLike/issues/852): 출시 태그와 버전 절차 문서.
  - [#853](https://github.com/minjunkim-labs/BGLike/issues/853): 웹 빌드 재검토.
- 저장 폴더를 바꾸면 개발자가 편집기로 만든 기존 저장은 새 폴더에서 보이지 않는다.
- 아직 확인하지 않은 것: ad-hoc 서명 빌드의 Apple Silicon 실행, 대리 사양 기기의 실제 프레임 시간. 둘 다 #851에서 확인한다.
- 대상 플랫폼(Steam, 모바일, 웹)을 늘리면 새 ADR로 정한다.
