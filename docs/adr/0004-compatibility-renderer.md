# 0004. 렌더러를 Forward+에서 Compatibility로 바꾼다

- 상태: 채택 (2026-12-01)
- 구분: 개발 결정. 소유자가 [#839](https://github.com/minjunkim-labs/BGLike/issues/839)의 평가를 보고 전환을 정했다. 배포 방식·최소 사양은 [0005](0005-release-target.md)에서 정했다.
- 관련: [평가 기록](https://github.com/minjunkim-labs/BGLike/issues/839#issuecomment-7304691650), [#836](https://github.com/minjunkim-labs/BGLike/issues/836)

## 맥락

`project.godot`에 렌더러 설정이 없어 Godot 4 기본값인 Forward+(Vulkan·Metal·D3D12)로 돌았다. 이 게임은 2D 전용이다. 셰이더는 `canvas_item` 3개(`scenes/combat/art/*.gdshader`)뿐이고, 3D 환경·글로우·GPU 파티클 같은 렌더러 고급 기능은 쓰지 않는다.

현재 방향은 Windows·macOS 데스크톱 배포다(확정은 #839). 실제 플레이할 사람 중 가장 약한 기기(오래된 PC·내장 GPU일 수 있다)에서도 돌아야 한다. Godot 4의 웹 내보내기는 Compatibility(OpenGL 3.3 / OpenGL ES 3.0 / WebGL 2)만 지원한다.

## 결정

`rendering/renderer/rendering_method`와 `.mobile`을 `gl_compatibility`로 둔다. 화면 직접 확인(`scripts/manual_qa.py`)도 같은 렌더러로 열고, 시작 로그에 `Compatibility`가 없으면 그 시도를 실패로 처리한다.

## 근거

2026-12-01, `main` 3bd1582. 렌더러만 실행 인자로 바꿔 비교했다.

- 화면: Linux llvmpipe 1280×720에서 `terrain_qa.gd`·`layout_qa.gd`·`preparation_qa.gd`가 두 렌더러 모두 실패 없이 통과했다.
  - 캡처 31장 중 정비·보상 화면은 채널 차이가 최대 1이었다.
  - 전투 화면의 큰 차이는 유닛 대기 애니메이션의 1픽셀 위치(캡처 시점 차이)와 점선 몇 픽셀뿐이었다.
  - 윤곽 셰이더(`fwidth`)와 sharp bilinear 그림은 같게 그려졌다.
- 프레임 시간: Apple M4 Pro, `tests/frame_time_qa.gd`, 1-1, 40칸, 각 3회.

| 해상도 | Forward+ (Metal) 칸 도착 중앙값 | Compatibility (OpenGL 4.1 Metal) 칸 도착 중앙값 | 16.7ms 초과 (Forward+ → Compatibility) |
| --- | --- | --- | --- |
| 1280×720 | 9.2–13.1ms | 5.5–6.0ms | 3–9 → 1 |
| 1920×1080 | 9.1–10.5ms | 6.1–9.5ms | 3–8 → 1 |

## 결과

- 웹 내보내기가 가능해진다. 낼지는 #839에서 정한다.
- Windows는 OpenGL 3.3 드라이버를 쓰고, 드라이버가 맞지 않으면 ANGLE(Direct3D 11)로 넘어갈 수 있다(`rendering/gl_compatibility/fallback_to_angle`). 실기 확인은 최소 사양 기기를 정한 뒤 한다.
- 이 날짜 이전 문서의 "Forward+" 캡처·측정 기록은 당시 렌더러의 기록으로 남긴다. 그 수치를 다시 쓸 때는 Compatibility에서 다시 잰다.
- 3D나 Forward+ 전용 효과가 필요해지면 새 ADR로 다시 정한다.
