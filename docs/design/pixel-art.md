# 도트 아트와 지형 제작

기준 작업은 [#193](https://github.com/minjunkim-labs/BGLike/issues/193)이다. 2026-10-21 사용자가 실제 도트 에셋과9개 지형 맵을 요청했다. 사용자는 필요한 선택을 에이전트의 권장안으로 위임했다. 이 문서는 그 위임에 따른 아트 방향과 제작 기준을 기록한다. 구현·검증 결과는 각 티켓과 아래 상태에 구분해 기록한다.

## 방향

따뜻한 석재, 황토 길, 이끼와 초록 식생, 청록 물을 사용한다. 레퍼런스는 소드 오브 콘발라리아와 슬롯바운드이며, 두 게임에서 가져올 부분을 아래 [레퍼런스별 역할](#레퍼런스별-역할)로 나눈다. 바닥과 높이 측면을 구분한다. 유닛이 서 있는 층과 접근 가능한 경로를 읽을 수 있어야 한다. 원본 게임의 캐릭터·지형 이미지를 복제하지 않는다.

유닛의 기능을 실루엣으로 구분한다. 전사는 둥근 강철 투구·방패 없는 중갑·한손검·금색 테두리 인디고 망토를 쓴다(기준 그림은 PixelLab v1, [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014)). 궁수는 가벼운 활동복·짧은 청록 스카프·굽은 전통 각궁·허리 기름병을 쓴다. 풋내기 야만인은 도끼·털 어깨띠·적갈색 옷을 쓴다. 풋내기 궁수는 작은 활·황토 옷·적갈색 후드를 쓴다. 거미는8개 다리와 몸통 크기로 구분한다. 고철로봇1000/2000/3000은 짧은 집게·긴 만능팔·넓은 회전 날 팔로 구분한다. 이는 표시를 위한 권장 선택이다. 이름·세계관·전투 수치를 새로 정한 내용이 아니다.

### 레퍼런스별 역할

2026-12-15 사용자가 정했다. 두 레퍼런스에서 가져올 부분을 나눈다.

- 소드 오브 콘발라리아: 무대와 화면 연출을 맡는다. 아이소메트릭 시점, 높낮이가 있는 지형, 조명과 빛 번짐 같은 화면 연출을 참고한다.
- 슬롯바운드: 유닛을 맡는다. 2.5~3등신 유닛 그림체, 탁한 배경 위에 채도 높은 유닛을 띄우는 색 대비, 팀 색 외곽선, 스킬 글로우를 참고한다.
- 톤: 땅과 배경은 어둡게 둔다. 유닛만 밝고 선명하게 해서 바닥 위에 뜨게 한다. 콘발라리아의 밝은 전체 색감은 따르지 않는다. 전체를 밝히면 슬롯바운드식 대비가 약해지고 BGLike의 어두운 분위기가 사라진다.

이 절은 목표 방향이다. 유닛 12종의 그림은 [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014)에서 이 방향(2.5~3등신, 어두운 바닥 위의 밝은 유닛)으로 바꿨다(아래 [제작과 납품](#제작과-납품)). 팀 색은 지금 발밑 마름모와 HP 막대에 쓴다([#1003](https://github.com/minjunkim-labs/BGLike/issues/1003)). 유닛 외곽선은 아직 아래 [도트 규칙](#도트-규칙)의 어두운 외곽선 한 가지이고, 팀 색 외곽선·스킬 글로우와 전투 화면의 조명·빛 번짐 연출은 없다. 그 두께와 색값·조명 수치는 반영 작업에서 정하고 이 문서에 적는다. 두 게임의 그림을 복제하지 않는다.

## 제작과 납품

런타임 파일은 아래 [유닛 이미지 납품 규격](#유닛-이미지-납품-규격)을 따른다. 각 유닛은 idle/move/attack과 left/right의 여섯 조합을 가진다. 첫 납품은 조합마다2프레임이다. idle은3fps, move는24fps, attack은12fps가 기본값이다. 전체 속도 0.7([#516](https://github.com/minjunkim-labs/BGLike/issues/516))에서는 move 16.8fps, attack 8.4fps로 재생하고 idle은 그대로다. 이동 한 칸의 기본 0.09초(0.7 기준 약 0.129초) 안에 두 보행 자세를 표시한다. 공격은 한 번 재생하고 대기로 돌아간다. 실제 이동은 기존 이동 연출의 위치와 높이를 따른다. 턴 순서의 초상은 같은64×64 대기 이미지를32 논리px 폭으로 표시한다.

아군 궁수의 화살 출발점은 발밑에서 화면 방향8 논리px·위16 논리px다. 64px 원본의 오른쪽 프레임(48,24), 왼쪽 프레임(16,24)에 해당하며, 손으로 그린 공격 프레임에서 시위에 건 화살의 높이다(`unit_definitions.gd`의 `arrow_height`). 풋내기 궁수는 같은 방식으로 위17 논리px, 64px 원본의 (48,22)·(16,22)에서 쏜다. `arrow_height`가 없는 직사 유닛은 위12 논리px에서 쏜다. 높이를 더한 뒤 실제 활 위치에서 발사한다. 날아가는 화살은 공격 그림 000(시위를 당김)이 한 장(12fps) 보인 뒤, 001(쏜 뒤)로 바뀔 때 생긴다. 유닛의 깊이 정렬 원점은 바닥에 유지한다. 기본 공격은 유닛뿐 아니라 상자·바위에도 같은 방향·공격 자세와 궁수 화살을 표시한다. 날아가는 화살은 `effects/arrow/arrow.png`(16×5, 오른쪽을 향함, 위아래 대칭)를 유닛처럼 0.5배로 그린다. 공용 팔레트로 손으로 찍었고(나무 화살대·회색 촉·밝은 깃·검은 외곽선), 왼쪽은 비행 방향 회전으로 뒤집힌다(#1014).

HP·상태·피해 팝업은 그 유닛의 실제 그림 높이를 기준으로 배치한다. 작은 거미에 사람 크기의 빈 여백을 적용하지 않는다. 유닛의 모든 프레임 중 가장 높은 그림을 사용하므로 프레임 교체만으로 표시 위치는 흔들리지 않는다. 걷기와 점프에서는 몸통의 수직 이동을 함께 따른다.

아군은 오른쪽, 적은 왼쪽을 보며 시작한다. 실제 이동·공격 때는 목적지의 화면 방향을 본다.

원본은 생성 모델로 제작한다. 11개 유닛은 Antigravity 이미지 생성기(Nano Banana Pro)로, 독안개 거미(`fog_spider`)는 Codex CLI 이미지 생성으로 만들었다(유닛별 기록은 `scenes/combat/art/sources/unit_generation.json`). 기준 시안을 고른 뒤 같은 유닛의 전체 상태·방향 시트를 한 번에 생성한다. 왼쪽 프레임은 [좌우 반전 규칙](#좌우-반전)을 따른다. 전사(`warrior`)는 [#978](https://github.com/minjunkim-labs/BGLike/issues/978)에서 기준 시안과 동작 5장을 따로 생성해 시트로 묶었고, 왼쪽 열은 오른쪽 프레임을 좌우 반전한 원본 그림이다. 시트는4열×3행이다. 행은 idle/move/attack이다. 열은 right000/right001/left000/left001이다.

유닛 12종 모두(아군 4종 `warrior`·`archer`·`mage`·`stone_fairy`, 그다음 적 8종)의 게임 프레임은 [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014)부터 시트가 아니라 PixelLab으로 만든 오른쪽 기준 그림 1장(`sources/units/<id>-base.png`)에서 나온다. `expand_unit_base.py`가 그 그림에서 12프레임을 만든다. 이동·공격은 스크립트 변형이고, 왼쪽은 오른쪽의 좌우 반전이다. 12종 모두 이동·공격은 스크립트 변형 대신 PixelLab 애니메이션에서 고른 손그림 프레임(`sources/units/<id>-move0.png`·`move1`·`attack0`·`attack1`)을 `--frame`으로 넣는다. 스크립트가 피벗에 맞추고 외곽선을 칠하며, 왼쪽은 여전히 좌우 반전이다. 전사·궁수 다음 10종은 게임 속 idle 그림을 기준으로 그린 프레임이라 `--keep-x`로 그린 자리의 열을 그대로 두고 가장 낮은 줄만 발밑(55번째 줄)에 맞춰, 걸음·공격 중에 몸이 옆으로 튀지 않는다. 넣기 전에 알파를 0·255로 나누고, 몸과 떨어진 5px 이하 조각을 지우고, 팔레트 밖 색을 `unit_palette`의 가장 가까운 색으로 바꿨다(유닛별 고른 프레임은 `unit_generation.json`의 `base.motion`). 유닛마다 쓴 동작 옵션(`--strike`·`--lunge` 등)은 `unit_generation.json`의 `base.frames`에 있다. 무기가 길어 발을 피벗에 두면 캔버스 밖으로 나가는 유닛(풋내기 야만인·고철로봇2000·3000)은 무기가 캔버스 끝에 닿게 안으로 밀어 넣어, 발이 피벗에서 그만큼(3px) 비킨다. 이 유닛들은 `unit_generation.json`에 `"frames_from": "base"`로 적혀 있고, `normalize_units.py`는 예전 시트로 이 프레임을 덮어쓰지 않도록 거절한다. 예전 시안·시트와 아래 시트 정규화 규칙(고정색 포함)은 기록으로 남는다.

시트를 자르고 공통 배율로 줄인다([#959](https://github.com/minjunkim-labs/BGLike/issues/959)). 출력 칸마다 그 칸이 덮는 원본 영역에서 6×6 점을 뽑는다. 불투명한 점이 절반을 넘을 때만 칸을 칠한다. 칸의 색은 가장 많은 색 구간(RGB를 16 단위로 묶은 구간)에 든 점의 평균이다. `SPECK_UNITS`(풋내기 야만인·풋내기 궁수)는 이 단계에서 몸과 떨어진 4px 이하 불투명 조각을 지운다. 그다음 유닛의 12프레임을 함께 써서 16색 이하로 줄인다(median cut 뒤 k-means 보정, 디더 없음). 프레임끼리 색이 같다. 엄마 거미의 주황 눈·송곳니, 독안개 거미의 연두 무늬·흰 눈, 고철로봇의 눈·가슴 핵처럼 작은 강조색은 고정색으로 남긴다. 주변 4칸과 모두 다른 외톨이 점은 주변의 가장 흔한 색이 가까울 때만 그 색으로 바꾼다. 멀리 떨어진 색은 눈 같은 특징이라 남긴다. 마지막으로 실루엣 가장자리 칸을 외곽선색 `#090B0E`로 바꾼다. 새끼 거미·엄마 거미·독안개 거미는 그 위에 윗가장자리 불투명 픽셀 1px를 밝은 상아색(`#E2D0A0`)으로 칠하는 림을 `unit_rim.py`가 더한다. 값과 고정색은 `unit_generation.json`의 `normalization.resampling`에 있다. 1텍셀 폭인 거미 다리·활시위·송곳니는 외곽선이 되어 검게 보인다. 최종 프레임은64×64 RGBA다. 발밑 기준점은(32,56)이다. 최대 크기(폭×높이)는 `expand_unit_base.py`의 `MAX_CONTENT`와 `unit_generation.json`의 `*_max_content`에 있다. 마법사·돌멩이 요정과 적 8종은 [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014) 손그림 동작을 넣은 12프레임의 실제 최대 크기로 정했다: 돌멩이 요정32×44, 마법사44×49, 새끼 거미34×26, 엄마 거미52×50, 독안개 거미54×49, 풋내기 야만인47×56, 풋내기 궁수43×51, 고철로봇1000 49×40, 2000 48×54, 3000 55×56. 전사·궁수는 최대60×56이다. 시트 시절 한도는 새끼 거미48×30, 독안개 거미60×50, 다른 적60×56이었다. 같은 유닛은 모든 프레임에 같은 축소 배율을 쓴다. 개별 캔버스를 잘라내서 납품하지 않는다.

사용자는2026-10-21에32px 결과의 가독성과 선명도 개선을 요청했다. [#194 결정](https://github.com/minjunkim-labs/BGLike/issues/194#issuecomment-6305982882)에 따라 원본에서64px로 재추출한다. 32px를 두 배로 확대한 파일을 납품하지 않는다. Sprite scale0.5로 기존 논리 표시 크기와 피벗(16,28)을 유지한다. 기본 레이아웃640×360, 창1280×720, Nearest와 정수 배율을 유지한다. `canvas_items`는2D와 글꼴을 실제 창 해상도에서 렌더한다. 따라서1280×720에서64px 이미지의 세부를 보존한다. 640×360의 축소 화면에서는 같은 세부를 모두 구분할 수 없다. 그래서 [#263](https://github.com/minjunkim-labs/BGLike/issues/263)에서 정한 최소 창은1280×720이다([해상도 ADR](../adr/0002-resolution.md)). [Godot 공식 렌더 설명](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html)을 따른다.

[#256](https://github.com/minjunkim-labs/BGLike/issues/256): 유닛 윤곽 셰이더(`unit_outline.gdshader`)는 이웃 픽셀을 1텍셀과 1화면 픽셀 중 큰 간격으로 샘플한다. 640×360에서는 1텍셀이 0.5화면 픽셀이라 1텍셀 윤곽이 픽셀 사이로 빠져 끊긴 점으로 보였다. 이제 윤곽은 2텍셀(1화면 픽셀) 두께로 이어진다. 1280×720 이상에서는 1텍셀이 1화면 픽셀 이상이라 모양이 그대로다. 가림·선택·미리보기 윤곽과 사물 미리보기 윤곽이 같은 셰이더를 쓴다. 팀색과 윤곽 클릭 규칙은 바꾸지 않는다. 표시 두께만 화면 배율에 맞춘다.

[#264](https://github.com/minjunkim-labs/BGLike/issues/264): 유닛·지형·사물·아이콘은 sharp bilinear 셰이더로 그린다. 원본을 0.5배로 쓰므로(유닛·지형·사물 64px, 아이콘 48px) 1920×1080(정수 배율3)에서는 1텍셀이 1.5화면 px이다. Nearest만 쓰면 1px과 2px 도트가 섞인다. 셰이더는 텍셀 안쪽을 Nearest처럼 한 색으로 칠하고, 텍셀 경계만 화면 1픽셀(`fwidth`) 폭으로 섞는다. 1텍셀이 1화면 픽셀 이하면 섞지 않는다. 그래서 1280×720과 2560×1440의 모양은 그대로다. 공용 샘플은 `scenes/combat/art/pixel_art.gdshaderinc`의 `SHARP_TEXTURE`다. `pixel_art.tres`(유닛·사물 Sprite, 초상·스킬·아이템 아이콘), `unit_outline.gdshader`(#256 윤곽), `terrain_detail.gdshader`(지형 칸)가 함께 쓴다. 윤곽도 같은 샘플의 알파를 읽어 그림 가장자리와 맞는다. 두께(1텍셀과 1화면 픽셀 중 큰 쪽)와 팀색은 그대로다. `tests/combat_loot_test.gd`가 실제 전투·정비 화면에서 도트 아트를 그리는 노드와 지형 칸의 셰이더를 검사한다. 측정과 캡처는 [해상도 ADR](../adr/0002-resolution.md#1080p-도트-표시-264)에 있다. 도트 경계가 조금 부드러워지므로

1920×1080 원본 Viewport의 4배 확대: [변경 전(Nearest)](images/pixel_art_1080p_before.png), [변경 후](images/pixel_art_1080p_after.png).

제작 원본과 프롬프트는 `scenes/combat/art/sources/`에 보존한다. 이 폴더는 Godot 리소스 가져오기에서 제외한다. `unit_generation.json`은 원본·프롬프트·가공 규격을 기록한다. `normalize_units.py`는 Pillow가 있는 Python에서 시트를 추출한다. Pillow 판이 같으면 같은 PNG 바이트를 만든다(지금 프레임은 Pillow 11.3.0으로 만들었다). 시스템 Python에 Pillow가 없으면 기존 Codex 번들 Python을 사용한다. 프로젝트의 실행 의존성을 추가하지 않는다. 런타임에는 개별 PNG 프레임을 연결한다. 생성 도구와 원본·가공 기록은 [자산 고지](../../THIRD_PARTY_NOTICES.md)에 기록한다.

다수결로 줄이고 점을 정리한 프레임이 완전히 비면, 도구는 그 프레임을 기존 Nearest 방식으로 줄인다. 그래도 비면 도구는 PNG를 쓰기 전에 작업을 멈춘다.

## 도트 규칙

[#959](https://github.com/minjunkim-labs/BGLike/issues/959)에서 정했다. 유닛 12종과 지형(바닥 4종·벽·개미지옥)·사물 6종에 적용한다.

- 밀도: 64px 원본을 0.5배로 그린다. 1280×720에서 그림 1텍셀이 창 1px이다. UI 프레임과 Galmuri 글꼴은 1배(창 2×2px)로 그리는 의도한 예외다.
- 팔레트: 유닛마다 16색 이하다. 외곽선색과 고정 강조색도 16색에 든다. 거미 림색은 따로 센다.
- 마스터 팔레트: [#981](https://github.com/minjunkim-labs/BGLike/issues/981)에서 정했다. 게임 그림 전체가 쓰는 55색이고 상한은 64색이다. `scenes/combat/art/sources/palettes/make_master_palette.py`가 만들고, 결과는 같은 폴더의 `master_palette.hex`·`master_palette.gpl`이다. 앞 32색은 [유닛 팔레트](#유닛-팔레트) 그대로이고, 맵 바깥·배경색 `#0D0F14` 1색과 땅 램프 22색을 더했다.
  - 램프: 재질마다 어두운 색에서 밝은 색으로 늘어선 묶음이다. OKLCH 밝기(L)는 한 칸마다 올라간다. 땅 램프는 4칸이고, 나무 잎 그늘만 2칸이다. 땅 램프는 채도(C)를 0.06 이하로 둔다. 유닛 램프는 금속 5칸, 금장·피부·가죽·청록 3칸, 돌·회색 천·남색 천·포도주 천·녹색 천·자주 몸 2칸이다(`make_master_palette.py`의 `UNIT_RAMPS`).
  - 색상 이동: 밝아질수록 색상이 노랑(95°) 쪽으로, 어두워질수록 파랑 보라(275°) 쪽으로 간다. 땅 램프는 양 끝이 기준 색상에서 각각 최대 10~12°(잎 그늘 6°) 움직여, 어두운 끝에서 밝은 끝까지 약 12~30° 차이 난다. 검사는 땅 램프의 차이가 8° 이상인지 본다. 유닛 램프는 #1006에서 정한 색이라 방향만 본다(2° 오차 허용). 회색에 가까운 색(C 0.02 미만)은 색상이 보이지 않아 따지지 않는다.
  - 풀 `#1F271C` `#2A3122` `#363C2A` `#444732`
  - 흙·길 `#3B2D22` `#473727` `#51422F` `#5B4E37`
  - 돌·벽 `#2B251F` `#3C372E` `#4F4A3E` `#615E50`
  - 물 `#0E2D36` `#113941` `#17444A` `#205053`
  - 나무 `#21150F` `#37281D` `#533D29` `#6E5638`
  - 잎 그늘 `#172316` `#2D3A21`
  - 지형·사물은 이 가운데 51색을 쓴다. `world_generation.json`의 `normalization.resampling.master_palette`가 그 목록이다. 유닛에만 쓰는 4색(팀 색 `#3B82F6`·`#EF4444`, 스킬 빛 `#FFE59A`·`#9EF0E6`)은 뺀다. 전술 의미색(`#F59E0B`·`#38BDF8`·`#EF4444`)은 지형이 의미색처럼 보이지 않게 넣지 않는다.
  - 배경과 유닛: 유닛은 어두운 바닥 위의 밝은 그림이다. 유닛 프레임마다 외곽선을 뺀 평균 밝기(OKLCH L)가 가장 밝은 바닥 타일의 평균보다 0.08 이상 높아야 한다. 지금 가장 밝은 바닥(돌)은 0.406이고 가장 어두운 유닛 프레임(고철로봇-3000)은 0.491이다. 여유가 0.005뿐이라 더 어두운 유닛을 넣으면 검사가 실패한다.
  - 유닛 12종의 모든 프레임은 유닛 팔레트 32색 안이다. 그래서 유닛은 다시 처리하지 않았다. 아이콘은 [#1010](https://github.com/minjunkim-labs/BGLike/issues/1010)에서 이 팔레트로 옮긴다. 이펙트 교체([#967](https://github.com/minjunkim-labs/BGLike/issues/967))도 이 팔레트를 써야 한다. 그 Issue 본문은 아직 #959 팔레트를 가리킨다. 주사위·UI 프레임과 코드의 UI 색은 아직 팔레트 밖 색을 쓴다.
  - 1280×720 비교 화면: [1-1 전](images/master_palette_before_1-1.png), [1-1 후](images/master_palette_after_1-1.png), [3-3 전](images/master_palette_before_3-3.png), [3-3 후](images/master_palette_after_3-3.png).
- 축소: 그림의 종류마다 다르게 줄인다.
  - 유닛과 사물은 실루엣 그림이다. 6×6 점의 색 구간 다수결로 줄이고 외톨이 점을 정리한다.
  - 바닥 타일·벽 텍스처·개미지옥 덧그림은 반복해서 까는 땅 질감이다. 칸마다 원본 한 점(Nearest)을 뽑고 외톨이 점을 정리하지 않는다. 다수결과 점 정리는 풀의 녹색 점을 지워 풀을 한 색 들판으로 만들었다.
- 외곽선: 실루엣 가장자리 1텍셀을 `#090B0E`로 칠한다. 실루엣은 커지지 않는다. 거미 3종은 그 위에 윗가장자리 림(`#E2D0A0`)을 덮는다.
  - 사물 6종은 유닛과 같은 외곽선을 쓴다.
  - 목표: 유닛은 이 외곽선 바깥에 팀 색 외곽선을 더한다([레퍼런스별 역할](#레퍼런스별-역할)). 두께와 색값은 반영 작업에서 정한다.
  - 바닥 타일·벽 텍스처·개미지옥 덧그림은 외곽선을 넣지 않는다. 이 그림은 다른 타일과 맞닿거나 반복해서 깔리므로, 가장자리에 선이 있으면 이음매가 보인다.
  - 외곽선은 어두운 바닥 위의 어두운 선이다. 바닥이 어두워서(평균 상대 휘도 약 5%) 사물 외곽선과 바닥 색의 대비비는 1.1~3.0:1이다. 사물은 외곽선 대신 지형보다 밝은 톤(밝기 0.7 대 0.5)으로 바닥과 구분한다. 유닛은 바닥보다 밝고 채도 높은 톤으로 바닥과 구분하는 것이 목표다([레퍼런스별 역할](#레퍼런스별-역할)).
- 광원: 왼쪽 위.
- 비율: 이 재처리는 원본 디자인을 바꾸지 않는다. 목표는 2.5~3등신이다([레퍼런스별 역할](#레퍼런스별-역할)). 유닛 12종은 [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014)에서 이 비율의 PixelLab 기준 그림으로 바꿨다. 예전 시트 원본은 5~6등신이었다(전사는 #978에서 약 4등신).
- 예외: UI 프레임과 글꼴(1배 밀도), 코드로 찍는 아이콘·이펙트·주사위(각 절의 팔레트와 윤곽), 밀도가 다른 표시 항목(능력치·판정 아이콘 0.25배, 바닥 전리품 표시 0.22배, 전투 HUD 초상 24 논리px, 정비·캐릭터 선택 초상 64 논리px 1:1).

공용 함수는 `pixel_rules.py`에 있다. `normalize_terrain.py`는 위 축소 규칙으로 원본을 줄인 뒤 지금처럼 어두운 톤을 입히고, 마스터 팔레트로 바꾼다. 크기·마름모 투영·피벗·아틀라스 배치는 그대로다. 런타임의 벽 옆면은 `map.gd`가 벽 텍스처를 방향별로 어둡게 해서 그리므로 화면의 벽 색은 마스터 팔레트 밖이다.

`scripts/test_normalize_units.py`가 모든 유닛 프레임의 캔버스·발밑 피벗·색 수·외곽선을 검사한다. `scripts/test_normalize_terrain.py`는 지형·사물의 모든 불투명 픽셀이 마스터 팔레트 안인지, 사물 실루엣 가장자리가 모두 외곽선색인지, 타일 가장자리에 외곽선색이 없는지, 바닥 타일에서 한 색이 70%를 넘지 않는지, 지형 팔레트가 64색 이하인지 검사한다. `scripts/test_master_palette.py`는 팔레트 파일이 생성기 결과와 같은지, 램프의 밝기·색상 이동, 땅 램프의 칸 수와 채도, 지형 목록에 전술 의미색이 없는지, 유닛 프레임이 유닛 팔레트 안이고 바닥보다 밝은지 검사한다. Pillow가 있으면 다시 만든 결과가 두 번 모두 커밋한 PNG와 같은 바이트인지(지금 지형·사물은 Pillow 13.0.0으로 만들었다. 판이 다르면 픽셀이 같아도 PNG 바이트가 달라 이 검사가 실패한다), 사물의 불투명 영역이 외곽선 전 축소 결과와 같은지, 바닥 재질의 평균색이 팔레트 없이 Nearest와 어두운 톤만 쓴 결과와 RGB 거리 10 안인지도 본다.

## 유닛 팔레트

2026-12-16 정했다. 유닛을 다시 만들 때 쓰는 32색이다. 유닛과 지형이 같은 세계로 보이도록 32색 가운데 15색은 그때 게임이 이미 쓰던 색이다. 유닛 12종은 [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014) 작업(#1019·#1020·#1029)으로 이 팔레트 안에서 다시 그렸다. 이 32색은 [마스터 팔레트](#도트-규칙)의 앞 32색이다.

![유닛 팔레트 32색](images/unit_palette.png)

- 파일: `scenes/combat/art/sources/palettes/`의 `unit_palette.hex`(색 목록), `unit_palette.gpl`(Aseprite·GIMP), `unit_palette_32x1.png`(한 줄 그림, 색을 그림으로 받는 도구용). 세 파일은 같은 순서로 같은 32색을 담는다.
- 함께 쓰는 색 15개: 예전(#959) 지형 팔레트의 12색(`#090B0E` `#20222E` `#3A4354` `#525E75` `#685E62` `#8A5C38` `#488084` `#E5A952` `#F2E9D8` `#5E7231` `#8F8D42` `#968C79`), UI 팀 토큰 2색(아군 `#3B82F6`, 적 `#EF4444`), 거미 림색 `#E2D0A0`.
- 유닛용으로 더한 색 17개: 금속 2색, 금장 그림자 1색, 피부 3색, 가죽 2색, 남색·포도주·자주 천 각 2색, 청록 밝음 1색, 스킬 빛 2색. 역할은 `unit_palette.gpl`의 이름 칸에 있다.
- 바닥 색은 뺐다: 풀·길·돌·물 색은 유닛 팔레트에 넣지 않는다. 유닛에 바닥 색을 쓰면 그 부분이 바닥에 묻힌다. 어두운 바닥 위에 밝은 유닛을 띄우는 [방향](#방향)에 따라, 색 묶음마다 가장 밝은 색은 돌바닥(평균 상대 휘도 0.075)과 대비 1.9 이상이다. 넓은 면은 밝은 톤으로, 어두운 톤은 그림자 자리에 쓴다.
- 한 유닛은 지금처럼 16색 이하다. 32색 가운데 그 유닛에 맞는 색만 고른다. 팀 색 2색은 코드가 그리는 발밑 링·체력 막대·팀 외곽선용이고, 유닛 그림 안에는 넣지 않는다. 그래야 같은 그림을 아군과 적이 함께 쓴다.
- 갑옷은 파랑 대신 금속 회색 묶음(`#3A4354` `#525E75` `#7F8A9C` `#B4BCC8` `#F2E9D8`)으로 칠한다. 채도 높은 파랑 갑옷은 따뜻한 올리브 돌바닥과 색상이 부딪치고 아군 팀색과도 헷갈린다. PixelLab으로 뽑은 기사(파란 갑옷)를 이 묶음으로 옮겼을 때 돌바닥 대비는 2.19에서 2.15로 거의 같았고 팔레트 밖 색은 0개였다. 지금 전사는 1.28이다.
- 생성 도구로 만들 때: 그 유닛에 쓸 색만 고른 팔레트를 도구에 넣고, 결과의 모든 픽셀이 이 팔레트 안인지 확인한다. 밖의 색은 가장 가까운 팔레트 색으로 바꾸되, 갑옷처럼 색상을 통째로 바꿀 부분은 밝기 순서대로 위 금속 묶음에 옮긴다.

## 유닛 이미지 납품 규격

플레이어와 몬스터가 함께 쓰는 유닛 이미지의 규격이다. 외부 제작자에게 이 절을 전달한다.
기준은 [Issue #125](https://github.com/minjunkim-labs/BGLike/issues/125)와 [위임된 결정](https://github.com/minjunkim-labs/BGLike/issues/125#issuecomment-6296693719)이다.
이 규격은 임시 규격이다. 캔버스·피벗·파일 형태·경로·납품 조건은 사용자의 선택 위임으로 채택한 초기 권장안이다. 기획자의 명시 수치와 구분한다.
#125에는 과거의 타일 20×20 설명이 있다. 지금 소스값은 64px 원본과 바닥 폭 32 논리px이므로 그 설명을 현재 값으로 읽지 않는다.
화풍, 프레임 수와 재생 속도는 위 절의 제작 기준을 따른다.

### 프레임과 피벗

| 항목 | 규격 |
|---|---|
| 적용 대상 | 플레이어와 몬스터 공통 |
| 프레임 캔버스 | 64×64px. 모든 상태·방향·프레임이 같은 크기 |
| 좌표 | 왼쪽 위가(0,0). 오른쪽이+x, 아래가+y |
| 발밑 피벗 | (32,56). 모든 프레임에서 고정 |
| 상태 | `idle`(대기), `move`(이동), `attack`(공격) |
| 방향 | `left`(화면 왼쪽), `right`(화면 오른쪽). `left`는 `right`를 좌우 반전한 원본 PNG가 기본([좌우 반전](#좌우-반전)) |

캔버스는 이미지를 담는 사각 영역이다. 타일의 논리 모양이나 바닥 면적이 아니다.
바닥 폭32 논리px에64px 원본을 scale0.5로 표시한다. 논리 피벗은(16,28)이다.
그림의 내용에 맞춰 캔버스를 잘라내거나 프레임마다 피벗을 옮기지 않는다.
발을 드는 자세에서도 피벗은 같은 바닥 기준점을 유지한다.
좌우 이미지는 아래 [좌우 반전](#좌우-반전) 규칙으로 만든다.

#### 좌우 반전

[#1015](https://github.com/minjunkim-labs/BGLike/issues/1015)에서 정했다.

- 기본: `right` 6장만 그리고, `left` 6장은 `right` PNG를 캔버스째 좌우 반전한 원본 PNG로 납품한다. 반전 축은 x = 32, 곧 발밑 피벗이라 발 위치가 바뀌지 않는다. 발 폭이 홀수 px면 가운데가 축에 놓일 수 없어 좌우를 바꿀 때 1px 옮겨진다. 궁수 화살 출발점 오른쪽·왼쪽(아군 궁수 (48,24)·(16,24), 풋내기 궁수 (48,22)·(16,22))도 이 축으로 대칭이다.
- 엔진의 `flip_h`는 쓰지 않는다. 코드는 지금처럼 `left`·`right` 파일을 따로 읽는다.
- 예외: 반전하면 어색해지는 유닛만 `left`를 따로 그린다. 방패와 한 손 무기를 함께 들어 반전 때 방패가 앞뒤로 바뀌는 유닛, 글자·숫자·한쪽에만 있는 문장이나 무늬가 화면에서 읽히는 유닛이다.
- 지금 유닛 12종에는 예외가 없다. 모두 반전으로 만든다. 무기를 든 손이 바뀌어도 무기는 계속 바라보는 쪽에 있고, 64px 원본에서 손이 바뀐 것은 거의 보이지 않는다.
  - 한 손 무기·한쪽 팔만 다른 유닛인 `novice_barbarian`(한 손 도끼)와 `scrap_robot_2000`(한쪽 집게 팔)은 새로 그릴 때 반전 결과를 한 번 보고 어색하면 예외로 바꾼다.
  - 새 유닛을 더할 때 위 예외 조건에 해당하는지 Issue에 적는다.
- 반전과 규격 검사는 `scenes/combat/art/sources/expand_unit_base.py`([#1016](https://github.com/minjunkim-labs/BGLike/issues/1016))가 한다. 이 도구는 `left`를 늘 반전으로 다시 쓴다. 예외 유닛은 도구를 돌린 뒤 따로 그린 `left` PNG로 바꾸고, 그 뒤에는 도구를 다시 돌리지 않는다.

![64×64 프레임과 발밑 피벗 좌표 가이드](images/unit_template_grid.svg)

위 그림은 좌표 가이드다. 제작할 유닛의 모습·비율·화풍이나 최종 아트 시안이 아니다.

### 파일과 위치

개별 PNG 프레임으로 받는다. 여러 프레임을 한 이미지 시트로 합치지 않는다.
PNG는64×64px, RGBA8, 투명 배경을 사용한다.
픽셀 좌표와 파일 크기를 정수로 유지한다. 투명 여백도 캔버스에 포함한다.

```text
scenes/combat/art/units/<unit_id>/<state>/<direction>/000.png
```

예: `scenes/combat/art/units/warrior/idle/left/000.png`.
Godot 리소스 경로는 앞에 `res://`를 붙인다.
프레임 번호는000부터 연속으로 붙인다. 001·002 순으로 이어가며 중간 번호를 비우지 않는다.
대기·이동·공격과 좌·우의 여섯 조합을 모두 납품한다.
프레임 수와 재생 속도는 제작 후 테스트나 레퍼런스 조사로 정한다. 여섯 조합의 프레임 수가 같아야 한다는 규칙은 두지 않는다.

`unit_id`는 기존 개별 기획 문서 파일명의 하이픈을 밑줄로 바꾼 값이다.
파일·폴더는 소문자 `snake_case`를 쓴다.
화면 표시이름은 가칭이므로 경로의 식별자로 사용하지 않는다. 코드의 임시 `Kind`도 자산 식별자가 아니다.

| unit_id | 현재 표시이름 | 기준 문서 |
|---|---|---|
| `warrior` | 전사 | [캐릭터](characters/warrior.md) |
| `archer` | 궁수 | [캐릭터](characters/archer.md) |
| `mage` | 마법사 | [캐릭터](characters/mage.md) |
| `stone_fairy` | 돌멩이 요정 (가칭) | [캐릭터](characters/mage.md#돌멩이-요정-소환), [도트 작업 지시서](../planning/dev-request-mage-sprite.md) |
| `spiderling` | 새끼 거미 | [몬스터](monsters/spiderling.md) |
| `mother_spider` | 엄마 거미 | [몬스터](monsters/mother-spider.md) |
| `novice_barbarian` | 풋내기 야만인 | [몬스터](monsters/novice-barbarian.md) |
| `novice_archer` | 풋내기 궁수 | [몬스터](monsters/novice-archer.md) |
| `scrap_robot_1000` | 고철로봇-1000 | [몬스터](monsters/scrap-robot-1000.md) |
| `scrap_robot_2000` | 고철로봇-2000 | [몬스터](monsters/scrap-robot-2000.md) |
| `scrap_robot_3000` | 고철로봇-3000 | [몬스터](monsters/scrap-robot-3000.md) |
| `fog_spider` | 독안개 거미 | [몬스터](monsters/fog-spider.md) |

이 표는 이 열 유닛의 대응표다. 최종 세계관 이름을 승인한 표가 아니다.
독안개 거미는 [#462](https://github.com/minjunkim-labs/BGLike/issues/462)에서 더한 열 번째 유닛이다. 새 유닛을 추가할 때는 문서·식별자 대응·실제 프레임을 함께 연결한다.

### 납품 확인

1. 여섯 상태·방향 조합의 파일과 연속 프레임 번호를 확인한다.
2. 모든 PNG의 크기·색상 모드·투명 배경과 고정 피벗을 확인한다. 프레임마다 투명 여백을 잘라낸 파일은 받지 않는다.
3. 배경·이름·HP 바·선택 표시를 이미지에 넣지 않는다. 피격·기절·사망 이펙트는 Godot에서 처리한다.
4. 제작자·출처·사용 권한을 확인한다. 실제 자산을 받을 때 [외부 자산 기록](../../THIRD_PARTY_NOTICES.md)에 남긴다. 레퍼런스 게임의 이미지를 복제하지 않는다.
5. 이미지를 게임에 연결할 때 [해상도 ADR](../adr/0002-resolution.md#결정)의 검증 해상도에서 움직임·발밑 정렬·가독성을 확인한다. 클릭 영역·HP·가림 윤곽·화살 출발점도 실제 이미지에 맞춰 확인한다. 유닛 프레임을 확인한 결과를 지형 검수로 쓰지 않는다.

선택·가림은 실제 프레임의 윤곽으로 표시한다. 클릭은 유닛·사물·지형 장식 모두 그 요소가 놓인 칸의 윗면 마름모(`CombatMap.contains_surface`)를 따른다([#735](https://github.com/minjunkim-labs/BGLike/issues/735)). 유닛의 깊이 정렬 원점은 바닥에 둔다. 높이와 이동 연출은 그림의 위치만 바꾼다. 그래픽 높이·크기별 타일 위 기준점은 [전투 화면 정보 정리](combat/combat-ui.md#타일-클릭-판정과-높이별-기준점-735)를 따른다. 실제 이미지 통합도 발밑 기준점과 이 분리를 유지해야 한다.

편 표시와 아군 밝기([#1003](https://github.com/minjunkim-labs/BGLike/issues/1003)): 맵 위 HP 막대와 발밑 마름모는 편 색이다. 아군은 `#3B82F6`, 적은 `#EF4444`로 초상 띠와 같다(`CombatUnit.TEAM_ALLY_COLOR`·`TEAM_ENEMY_COLOR`). 발밑 마름모는 옅은 면(알파 0.35)과 1px 선이다. 가려진 유닛의 발밑 마름모(`CombatMap`, 같은 `CombatUnit.foot_diamond()` 모양)와 가림 실루엣 테두리도 같은 편 색이다. 아군 그림은 `ally_unit_art.tres`(`pixel_art.gdshader`)로 그린다. 이 재질의 `lift`는 0이라 원본 PNG 색 그대로다. 예전 그림에서는 `lift = 1.0`으로 픽셀 색에 `1 + lift × (1 − 밝기)`를 곱해 어두운 아군을 밝혔다. [#1014](https://github.com/minjunkim-labs/BGLike/issues/1014) 새 그림은 원본이 이미 밝아 밝히면 전사가 하얗게, 궁수 머리·옷이 한 주황 덩어리로 떠서 0으로 내렸다. 새 그림의 idle 첫 프레임 평균 상대 휘도를 풀 원본 타일(`sources/terrain/grass.png`)과 비교하면(`(L유닛+0.05)/(L바닥+0.05)`) 궁수 0.74, 마법사 0.98, 돌멩이 요정 1.01, 전사 1.24이고, 같은 방법으로 잰 새 적 그림(새끼 거미 1.20, 엄마 거미 0.85, 독안개 거미 1.00, 풋내기 야만인 0.85, 풋내기 궁수 0.73, 고철로봇1000 0.88, 2000 0.83, 3000 0.75)과 비슷하다. 아군을 다시 밝혀야 하면 원본 PNG를 고치지 않고 이 값을 올린다. 빗나감·전투 불능 잔상도 같은 재질을 쓴다. 유닛 정보 패널의 HP 바와 회복 팝업은 초록 그대로다.

## 아이콘 공통 규칙 (#1010)

[#1010](https://github.com/minjunkim-labs/BGLike/issues/1010), 2026-12-17: 스킬 20개, 아이템 15개(유니크 전용 8개와 물약류 작은 아이콘 포함), 패시브 3개, 능력치 6개, 전투 수치 5개, 모두 49개를 유닛 도트와 같은 그림체로 다시 그렸다. 예전 아이콘의 모양과 색은 따르지 않고 유닛 그림체에서 새로 시작했다. 상태 아이콘(16px, [상태 아이콘](#상태-아이콘-963))은 바꾸지 않았다.

- 도구: `draw_skill_icons.py`·`draw_item_icons.py`·`draw_passive_icons.py`·`draw_ability_icons.py`·`draw_stat_icons.py`(모두 `scenes/combat/art/sources/icons/`)가 공용 그리기 도구 `icon_style.py`로 픽셀을 찍는다. Pillow가 필요하다. 생성 모델과 입력 이미지는 쓰지 않는다. 같은 명령은 같은 바이트를 만든다(Pillow 13.0.0에서 커밋한 PNG와 같은 바이트를 확인했다. 판이 다르면 픽셀이 같아도 PNG 바이트가 다를 수 있다). 명령과 아이콘별 설명은 각 `*_icon_generation.json`에 있다. `draw_stat_icons.py`는 기록 파일이 없고 명령은 [능력치 아이콘](#능력치-아이콘-795)에 있다.
- 윤곽: 그림의 모든 바깥 가장자리에 1px `#090B0E` 윤곽을 두고, 부품 사이(검날과 손잡이, 방패 테와 면 등)에 어두운 안쪽 선을 넣는다. 예전 2px 윤곽은 쓰지 않는다.
- 팔레트: [유닛 팔레트](#유닛-팔레트) 32색(`scenes/combat/art/sources/palettes/unit_palette.hex`)만 쓴다. 알파는 0 또는 255이고 안티앨리어싱이 없다. 팀 색은 쓰지 않는다.
- 광원과 음영: 빛은 왼쪽 위에서 온다. 재질마다 팔레트 램프의 3~4단계를 매끈한 띠로 칠한다(왼쪽 위 가장자리를 따라 밝은 띠, 오른쪽 아래 가장자리를 따라 어두운 띠). 디더링·체크무늬·외톨이 점은 쓰지 않는다. 작고 옅은 하이라이트는 하나만 둔다.
- 예외: 전투 수치 아이콘 중 `hp`·`ac`·`movement`는 화면 UI 색을 쓴다. 유닛 팔레트에 진짜 초록과 하늘색이 없어서다. HP는 HP 바 초록(`#38843E`·`#70C76D`·`#B2F0AE`, 가운데가 `CombatUnit.HEAL_COLOR`), AC와 이동력은 UI 하늘색 `AC_SKY`(`#2280C4`·`#5CC8FF`·`#BAECFF`)다. 이 색은 `draw_stat_icons.py`에서 아이콘마다 따로 허용한다(`hp`는 초록만, `ac`·`movement`는 하늘색만, `attack`·`range`는 유닛 팔레트만). 윤곽·강철·금색·가죽은 유닛 팔레트 그대로다.
- 검사: 생성기는 저장 전에 `icon_style.check_palette`로 팔레트를 확인한다. `scripts/test_icon_palette.py`는 `scenes/combat/art/icons/`의 다섯 폴더(`skills`, `items`, `passives`, `stats`, `abilities`)에서 모든 불투명 픽셀이 유닛 팔레트 색(위 세 수치 아이콘은 각자의 UI 색 포함)이고 알파가 255인지, 캔버스가 48×48(패시브와 `*_pip`는 32×32)인지, `skills/attack.png`와 `items/sword.png`가 같은 바이트인지 본다.

## 스킬 아이콘

스킬 아이콘은 아군 스킬과 공용 동작용으로 현재 `scenes/combat/art/icons/skills/`에 20개 파일이 있다(`aegisal`, `attack`, `battle_cry`, `bow_bash`, `counter`, `cross_slash`, `firework_arrow`, `holy_veil`, `jump`, `oil_throw`, `opportunity`, `potion`, `reflex`, `second_wind`, `shove`, `stealth`, `steel_charge`, `sweep`, `trick_arrow`, `whistle`). [#225](https://github.com/minjunkim-labs/BGLike/issues/225)의 초기 11종 임시 도형 아이콘을 [#384](https://github.com/minjunkim-labs/BGLike/issues/384)에서 도트 이미지로 다시 그렸고 이후 스킬 추가에 맞춰 늘렸다. 런타임 파일은 `scenes/combat/art/icons/skills/<동작 id>.png`다. 동작 id는 `CombatActionRules.NAMES`의 키다. `CombatActionRules.icon_of(id)`로 찾으며, 스킬 아이콘이 없는 물약류(`oil_bottle`)는 `items/<동작 id>.png`를 쓴다(#576). 해당 동작의 아이콘 파일이 없으면 null을 돌려준다(적 전용 스킬도 `second_wind`처럼 파일이 있으면 텍스처를 돌려준다). HUD 배치는 [#226](https://github.com/minjunkim-labs/BGLike/issues/226)에서 한다.

48×48 RGBA 원본을 0.5배로 쓴다. 유닛과 같은 2배 원본 규칙이다. 표시 크기는 아래 [표시 크기](#표시-크기-362)를 따른다. 테두리에 비용 자원 색을 넣지 않는다. 배경은 투명하다.

[#384](https://github.com/minjunkim-labs/BGLike/issues/384)에서 코드로 찍는 도트 아이콘이 되었고, [#1010](https://github.com/minjunkim-labs/BGLike/issues/1010)에서 `scenes/combat/art/sources/icons/draw_skill_icons.py`가 [아이콘 공통 규칙](#아이콘-공통-규칙-1010)대로 다시 그렸다. 가장자리마다 2px 빈 여백을 둔다. 공격과 물약은 장비의 검·물약과 같은 그림이다. 나머지는 효과를 그림으로 옮긴다. 아래 표는 #1010의 그림이다.

| 동작 | 효과 | 그림 |
|---|---|---|
| 숨 고르기 | HP 회복 | 오른쪽 아래의 둥근 붉은 하트와 왼쪽 위로 말려 오르는 청록 숨결 둘 |
| 휩쓸기 | 정면 반달 5칸 공격 | 금색·크림색 반달 궤적과 휘두름을 마친 왼쪽 아래의 검 |
| 십자 베기 | 기본 공격 2회 | X로 엇갈린 두 검, 금색 코등이와 교차점의 보석 |
| 강철 돌진 | 공격 뒤 밀치고 전진 | 오른쪽으로 밀고 나가는 방패와 뒤의 금색 속도선 |
| 성스러운 장막 | 방어막 | 강철 테의 남색 방패와 금색 십자·보석 |
| 전투의 함성 | 아군 명중 보너스 | 강철 띠와 붉은 술이 달린 금색 뿔나팔, 나팔 끝의 함성 표시 |
| 기회 공격 | 떠나는 적을 침 | 위쪽 절반을 채우는 큰 눈(크림 흰자, 청록 홍채)과 아래의 작은 검 |
| 애기살 급조 | 기본 공격 피해 굴림 2번 중 높은 값 | 비스듬히 놓인 황동 통아와 그 홈을 따라 나가는 짧은 화살, 옆에서 나는 둘째 화살 |
| 활 후려치기 | 인접한 적을 쳐서 1칸 밀침 | 몽둥이처럼 휘두른 활, 위쪽 끝의 속도선과 오른쪽 아래의 금색 타격 |
| 밀치기 | 1칸 밀기 | 강철 소맷부리 위의 가죽 주먹과 왼쪽의 금색 속도선 |
| 점프 | 1~2칸의 빈 바닥으로 점프 | 강철 발목과 금색 버클의 가죽 장화, 밑창 아래 먼지 |
| 기름병 던지기 | 칸 하나에 기름 장판 생성 | 왼쪽 위에 눕힌 호박색 기름병, 쏟아지는 금색 기름 줄기와 바닥의 얼룩 |
| 반격 | 빗나간 기회 공격에 되받아침 ([#435](https://github.com/minjunkim-labs/BGLike/issues/435)) | 왼쪽 위로 치는 검과 오른쪽을 돌아 나오는 금색 되돌림 화살표 |
| 반사신경 | 명중이 확정된 공격을 회피하고 상하좌우 1칸으로 이동 ([#700](https://github.com/minjunkim-labs/BGLike/issues/700)) | 왼쪽 위의 금색 번개와 오른쪽 위로 꺾여 피하는 청록 화살표, 회색 속도선 |
| 은신 | 다음 내 턴 시작까지 적의 지정 대상에서 제외 ([#700](https://github.com/minjunkim-labs/BGLike/issues/700)) | 남색 두건 망토, 그림자 진 얼굴의 빛나는 청록 두 눈과 금색 걸쇠 |

아이콘별 설명은 `skill_icon_generation.json`에 기록한다. [#528](https://github.com/minjunkim-labs/BGLike/issues/528)의 궁수 재디자인으로 표식·충격 화살·물러서며 쏘기 아이콘을 지우고 애기살 급조·활 후려치기를 더했다(풋내기 궁수의 물러서며 쏘기는 적 전용이라 아이콘이 없다). 아래 두 그림은 #384 당시의 11종이고 #1010 전의 기록이다.

아이콘 파일은 20개다(위 표의 15종과 공격·물약·장난스러운 화살·폭죽 화살·효시. 반사신경 `reflex.png`·은신 `stealth.png`은 [#700](https://github.com/minjunkim-labs/BGLike/issues/700)에서 추가). 숨 고르기는 #528 뒤 풋내기 야만인 전용이 되었지만 파일을 남긴다. [#560](https://github.com/minjunkim-labs/BGLike/issues/560), 2026-11-15: 적 동작을 HUD에 보일 때 다시 쓰므로 지우지 않는다. 대안은 적 전용 아이콘을 모두 지우는 것이다. [#560](https://github.com/minjunkim-labs/BGLike/issues/560), 2026-11-15: 궁수의 기름병 던지기는 전용 아이콘(기름이 흐르는 병과 바닥의 기름 얼룩)을 `skills/oil_throw.png`로 그렸고 물약 아이콘 대체(`CombatActionRules.ICON_ALIASES`)는 지웠다. 기름병 아이템과 스킬 바의 기름병 사용(`oil_bottle`)은 별도 아이템 아이콘 `items/oil_bottle.png`(작은 아이콘 `items/oil_bottle_pip.png`)를 쓴다(#576). 근거는 동작마다 아이콘이 하나라는 이 절의 원칙이다. 대안은 물약 아이콘을 계속 쓰는 것이다.

스킬 아이콘은 32×32 유닛과 같은 배율의 칸에서 읽히도록 윤곽색 `#090B0E`이 아닌 불투명 픽셀이 48×48의 10% 이상이다([#517](https://github.com/minjunkim-labs/BGLike/issues/517)). 공격은 장비 검 그림 그대로이고, 십자 베기·기회 공격·반격은 공격과 실루엣이 갈린다. `tests/combat_hud_test.gd`가 칠 비율, 공격·십자 베기·기회 공격·반격의 마스크 겹침(0.5 이하), 공격과 장비 검의 같음을 검사한다. 칸의 면·비용 기호·배지는 [스킬 바](combat/combat.md)를 따른다. 아이콘 생성기는 Pillow가 필요하며 `python3 scenes/combat/art/sources/icons/draw_skill_icons.py scenes/combat/art/icons/skills`로 같은 그림을 다시 만든다(Pillow 버전이 다르면 PNG 바이트가 달라도 픽셀은 같다). 아래 캡처는 #517 당시(#1010 전) 그림이다. 바꾸기 전·후 화면(1280×720)과 바꾼 뒤 화면(1920×1080. 바꾸기 전 캡처는 없다)은 아래와 같다. 둘 다 Linux llvmpipe 화면 밖 캡처다.

![스킬 칸 바꾸기 전·후: 1280×720의 준비 상태와 보조 행동을 쓴 상태, 1920×1080](images/skill_slots_517.png)

![스킬 아이콘11종: 위 #225 도형, 아래 #384 도트, 2배 확대](images/skill_icons_384.png)

![1280×720 실제 HUD의 스킬 버튼: 위 #225, 아래 #384](images/skill_icons_384_hud_1280x720.png)

## 패시브 아이콘

[#517](https://github.com/minjunkim-labs/BGLike/issues/517): 전투 HUD 패시브 칸은 이름 첫 글자 대신 32×32 RGBA 원본을 0.5배로 쓴 16 논리px 아이콘을 보인다. 칸이 22×34라 스킬 아이콘(24)은 들어가지 않는다. 칸 크기와 위치는 그대로 두고 좌우 여백만 4에서 3으로 줄여 내용 폭을 16으로 만든다. 같은 0.5배 규칙이라 배율 2·4에서 텍셀이 1·2 화면 px이고 배율 3은 #264 셰이더가 처리한다([표시 크기](#표시-크기-362)의 정비 물약 칸과 같다). 런타임 파일은 `scenes/combat/art/icons/passives/<패시브 id>.png`이고 `CombatActionRules.passive_icon_of(id)`로 찾는다. 파일이 없으면 null이라 칸은 이름 첫 글자로 돌아간다. 꺼짐·조건 미충족도 어둡게 하지 않는다.

`scenes/combat/art/sources/icons/draw_passive_icons.py`가 [아이콘 공통 규칙](#아이콘-공통-규칙-1010)대로 32px 캔버스에 직접 찍는다(#1010). 같은 명령은 같은 파일을 만든다. 아이콘별 설명과 명령은 `passive_icon_generation.json`에 기록한다.

| 패시브 | 효과 | 그림 |
|---|---|---|
| 팔랑크스 | 인접 아군이 있으면 전사와 그 아군의 AC +1 | 나란히 선 강철 테 방패 셋(남색 면, 금색 보석)과 방패마다 위로 솟은 창끝 |
| 괴력의 사내 | 기회 공격이 명중하면 대상의 이동력을 0으로 | 앞에서 본 쥔 가죽 주먹(마디마다 밝은 테)과 금색 보석이 박힌 강철 소맷부리 |
| 무빙샷 (유유자적 착용) | 행동 원거리 공격 뒤 1칸 도약 | 오른쪽으로 나는 화살(나무 대, 강철 촉, 청록 깃)과 그 아래 오른쪽 아래 화살촉으로 끝나는 금색 도약 호 |

방패 셋과 창끝(성스러운 장막은 방패 하나), 속도선 없는 주먹(밀치기는 같은 주먹에 왼쪽 금색 속도선), 화살과 호(점프는 장화)로 스킬 아이콘과 구분한다. 1280×720(배율 2)과 1920×1080(배율 3)의 실제 HUD 캡처(#517 당시 그림)는 [passive_icons_hud.png](images/passive_icons_hud.png)에 있다.

## 능력치 아이콘 (#795)

[#795](https://github.com/minjunkim-labs/BGLike/issues/795), 2026-11-25 ([`#824`](https://github.com/minjunkim-labs/BGLike/issues/824) 확장): [능력치와 주사위 판정 기획서 3-4절](combat/ability.md#3-4-대표-색과-아이콘)의 능력치 6종 아이콘을 `scenes/combat/art/icons/abilities/<ability_id>.png`에 둔다. 48×48 RGBA 원본을 0.25배(12 논리px)로 표시하며 sharp bilinear 셰이더(`pixel_art.tres`)를 적용한다. 유닛 패널 능력치 줄(2열 3줄, `[아이콘] 이름 d20` + 고대비 능력치 색), 주사위 굴림 연출(`CombatDiceRollView`, 주사위 왼쪽), 스킬 호버 설명과 전투 로그의 능력치 판정 표기(12 논리px 인라인 아이콘 + 어두운 패널 대비비 7+ 고대비 색), 정비 화면 캐릭터 카드에 적용한다. 같은 규격(48×48 RGBA, 12 논리px)의 전투 수치 5종 아이콘(`hp`, `ac`, `attack`, `range`, `movement`)은 `scenes/combat/art/sources/icons/draw_stat_icons.py`로 `scenes/combat/art/icons/stats/`에 생성한다.

`scenes/combat/art/sources/icons/draw_ability_icons.py`가 [아이콘 공통 규칙](#아이콘-공통-규칙-1010)대로 48px 캔버스에 찍어 같은 바이트를 만든다(#1010, Pillow 필요). 아이콘마다 대표 색의 램프를 주로 쓰고 대표 색 그 값을 남긴다. 규격은 `ability_icon_generation.json`에 기록한다.

```sh
python3 scenes/combat/art/sources/icons/draw_ability_icons.py scenes/combat/art/icons/abilities
```

전투 수치 5종은 같은 규칙으로 `draw_stat_icons.py`가 그리며, `hp`·`ac`·`movement`만 UI 색 예외를 쓴다. 기록 파일은 없고 명령은 아래와 같다.

```sh
python3 scenes/combat/art/sources/icons/draw_stat_icons.py scenes/combat/art/icons/stats
```

| 능력치 | 파일 | 대표 색 | 그림 |
|---|---|---|---|
| 힘 | `strength.png` | `#BE5A64` | 굽힌 팔 근육 |
| 민첩 | `agility.png` | `#8F8D42` | 달리는 사람 |
| 솜씨 | `finesse.png` | `#E5A952` | 반장갑을 낀 손 |
| 지능 | `intelligence.png` | `#6FB0A8` | 뇌 |
| 의지 | `will.png` | `#7270C8` | 연꽃 |
| 건강 | `health.png` | `#9A72AA` | 하트 |

대표 색과 그림자·밝은 면 모두 유닛 팔레트 32색 안의 색이다. 힘은 적 팀 색 `#EF4444`와 겹치지 않게 장밋빛 `#BE5A64`를 쓴다.

## 아이템 아이콘

[#224](https://github.com/minjunkim-labs/BGLike/issues/224): 아이템 아이콘은 48×48 RGBA 원본을 0.5배로 쓴다. 표시 크기는 [표시 크기](#표시-크기-362)를 따른다. [#1010](https://github.com/minjunkim-labs/BGLike/issues/1010)부터 [아이콘 공통 규칙](#아이콘-공통-규칙-1010)(1px `#090B0E` 윤곽과 안쪽 선, 유닛 팔레트 32색, 왼쪽 위 광원, 디더링 없는 3~4단 음영)을 따른다. 가장자리마다 2px 빈 여백을 둔다.

[#224](https://github.com/minjunkim-labs/BGLike/issues/224) 당시에는 무기 아이템이 하나였으나, [#846](https://github.com/minjunkim-labs/BGLike/issues/846)에서 무기 거리 유형(`range_type`) 조건을 도입해 일반 무기를 근접 `철검`(`sword`)과 원거리 `단궁`(`bow`)으로 분리했다. 제작은 생성 모델 대신 코드로 픽셀을 찍는다. 같은 결과를 다시 만들 수 있고 외부 권리 조건이 없다. 대안인 내장 `image_gen`은 이 작업 환경에 없었다.

아이콘은 `scenes/combat/art/icons/items/<icon_id>.png`에 둔다. 일반 아이템은 근접 `철검`이 `sword`, 원거리 `단궁`이 `bow`, 방어구가 `armor`, 회복 물약이 `potion`, 기름병이 `oil_bottle`이다. 유니크 7종은 아이템 id와 같은 이름의 전용 아이콘(`nolbu_granary`, `honor_recovery`, `bracken_armor`, `wind_bow`, `oji_bow`, `wanderer_armor`, `ninth_life`)을 쓴다(#1010). 아홉 번째 목숨의 `used_icon`은 점이 모두 꺼지고 회색으로 바랜 `ninth_life_used`이고, 사용 뒤에는 정비 칸에서 이 그림을 다시 흐리게 표시한다(물약류 작은 아이콘은 `potion_pip`, `oil_bottle_pip`). `item_data.json`에서는 `unit_icons` 없이 각 아이템의 `icon`이 파일을 직접 정하며, `loot.icon_path(item, unit_id)`(`CombatLoot` 인스턴스)는 선택 필드 `unit_icons`가 있을 때만 `unit_id`별로 덮어쓴다. 카탈로그에 없는 `id`면 빈 문자열이다. 정비 화면은 장착 칸에 `unit.get_art_id()`를 넘기고 보상·가방 칸은 소유자 없이 부른다([정비 화면 배치](growth/items-loot.md#정비-화면-배치)).

생성 모델 대신 `sources/icons/draw_item_icons.py`가 `icon_style.py`로 설명문대로 픽셀을 찍는다(Pillow 필요). `python3 scenes/combat/art/sources/icons/draw_item_icons.py scenes/combat/art/icons/items`가 같은 파일을 만든다. 설명문·팔레트·규격은 `sources/icons/item_icon_generation.json`에 기록한다. 유닛 시트처럼 축소하지 않으므로 별도 정규화 단계가 없다. 원본 폴더는 Godot 가져오기에서 제외한다.

아래 그림과 캡처는 #224 당시(#1010 전)의 기록이다.

![아이템 아이콘4종: 4배 확대, 1280×720의64 화면px, 640×360의32 화면px](images/item_icons.png)

2026-10-21 실제 1-1 전투 위에 아이콘을 놓고 원본 Viewport를 저장했다. [1280×720](images/item_icons_capture_1280x720.png)에서는 네 아이콘이 윤곽과 색으로 구분된다. [640×360](images/item_icons_capture_640x360.png)에서도 구분되지만 활시위와 1px 하이라이트 일부가 사라진다. 캡처의 글자 행은 검수용 배치다. 제품 화면 배치가 아니다.

## 상태 아이콘 (#963)

[#963](https://github.com/minjunkim-labs/BGLike/issues/963), 2026-12-13: 유닛 머리 위 상태 표시를 글자에서 아이콘으로 바꾼다. 표시 규칙(자리·최대 3개와 `+n`·순서·호버)은 [전투 화면 정보 정리](combat/combat-ui.md#유닛-위-상태-아이콘-963)에 있다. 아래는 그림 규칙이다.

- 밀도: 16×16 RGBA 원본을 최종 크기로 찍고 0.5배(8 논리px)로 표시한다. [도트 규칙](#도트-규칙)의 밀도와 같아 1280×720에서 텍셀 1개가 창 1px이다. 축소·재표본화를 하지 않는다. 표시는 `pixel_art.tres`를 쓰는 자식 노드(`StatusIcons`)가 맡아 배율 3에서도 텍셀 폭이 고르다.
- 외곽선: 모양의 비어 있는 4방향 이웃 1px을 `#090B0E`로 칠한다. [상태 이상 효과](#상태-이상-효과-635)와 같은 방식이다. 16px에서는 2px 윤곽이 모양을 덮으므로 쓰지 않는다.
- 광원: 왼쪽 위. 밝음·중간·어두움 세 단계에 외곽선을 더해 아이콘마다 4색이다.
- 팔레트: 효과가 있는 상태는 그 효과와 같은 색(`draw_skill_effects.py`), 나머지는 #1010 전 아이콘 색(`draw_stat_icons.py`에 남긴 예전 AC·공격 색 `AC_SKY`·`ATK_AMBER`, `draw_status_icons.py`에 남긴 예전 능력치 아이콘의 의지·지능 색)이다. [마스터 팔레트](#도트-규칙)와 #1010 아이콘 규칙으로 옮기는 일은 [#1040](https://github.com/minjunkim-labs/BGLike/issues/1040)에서 한다.
- 모양: 색만으로 구분하지 않는다. 그림 검사가 아이콘 두 개의 불투명 영역이 24px 이상 다른지 확인한다.

| 상태 | 파일 | 분류 | 모양 | 색 |
|---|---|---|---|---|
| 기절 | `stun.png` | 해로움 | 별 | 기절 효과의 황동·밝은 노랑·흰색 |
| 넘어짐 | `fallen.png` | 해로움 | 아래 화살표 | 넘어짐 효과의 강철·흰색 |
| 화상 | `burn.png` | 해로움 | 불꽃 | 화상 효과의 빨강 |
| 독 | `poison.png` | 해로움 | 물방울 | 독 효과의 초록 |
| 산만함 | `distracted.png` | 해로움 | 소용돌이 | 보라 `#8B5CF6` (예전 의지 색) |
| 은신 | `stealth.png` | 이로움 | 사선으로 가린 눈 | 청록 `#06B6D4` (예전 지능 색) |
| 방어막 | `shield.png` | 이로움 | 능선 있는 방패 | AC 하늘색 `#5CC8FF` |
| 전투의 함성 | `battle_cry.png` | 이로움 | 위 꺾쇠 둘 | 공격 호박색 `#F59E0B` |

`scenes/combat/art/sources/icons/draw_status_icons.py`가 아이콘마다 16×16 문자 지도를 표준 라이브러리 Python으로 찍는다. 같은 명령은 같은 바이트를 만든다. 모양·팔레트·규격은 `status_icon_generation.json`에 기록한다. `scripts/test_draw_status_icons.py`가 캔버스·알파 0/255·기록한 팔레트·가장자리 외곽선·모양 차이·커밋한 PNG와의 바이트 일치, 그리고 기록 순서와 `CombatUnit.STATUS_ICON_ORDER`(해로운 상태 먼저)가 같은지 검사한다.

```sh
python3 scenes/combat/art/sources/icons/draw_status_icons.py scenes/combat/art/icons/statuses
```

![상태 아이콘 8종: 8배 확대(초록·황토·어두운 바탕), 1배와 0.5배](images/status_icons.png)

확대 시트는 생성한 PNG를 세 바탕 위에 최근접 확대로 붙인 검수용 그림이다. 생성기가 만들지 않으므로 아이콘을 바꾸면 다시 만든다.

1280×720과 1920×1080 화면 밖 캡처로 체력 바 위 배치·`+1`·호버 설명을 확인했다. [1280×720 캡처](images/status_icons_capture_1280x720.png)는 실제 1-1 전투에 상태를 걸어 저장한 원본 Viewport다. 실제 플레이에서 읽기 쉬운지, 뒤 칸 유닛의 HP 막대와 겹침이 거슬리지 않는지는 사람이 판단한다.

## 타격 이펙트 (#559)

2026-11-15 프로젝트 소유자 위임, [#559](https://github.com/minjunkim-labs/BGLike/issues/559): 이펙트는 1 타격 섬광·빗나감 잔상, 2 스킬별 효과, 3 상태 이상, 4 전투 불능 순서로 만든다. 이번에는 1순위만 구현한다. 타격감은 히트스톱만 쓰고 화면 흔들림은 넣지 않는다(#306 결정 유지, [#982](https://github.com/minjunkim-labs/BGLike/issues/982)에서 바뀜: 아래 표의 화면 흔들림). 1순위 섬광은 스크립트로 직접 찍었다. 대안은 화면 흔들림을 절대성공에만 넣는 것이다.

2026-11-17 프로젝트 소유자 결정, [PR #639](https://github.com/minjunkim-labs/BGLike/pull/639): 외부 에셋(pixelfx 같은 이펙트 모음, 도트 이미지, 사운드)은 이 게임의 장르(2D 도트 SRPG)와 방향에 맞으면 쓸 수 있다. 억지로 쓰지 않는다. 쓸 때는 라이선스가 상업 배포를 허락하는지 확인하고 [외부 자산 기록](../../THIRD_PARTY_NOTICES.md)에 출처와 조건을 남긴다. 이 결정은 외부 무료 에셋을 들이지 않던 [#193](https://github.com/minjunkim-labs/BGLike/issues/193)의 출처 규칙을 대체한다. 2~4순위 이펙트는 이 규칙으로 외부 에셋과 직접 제작을 비교해 고른다(2순위 결론은 [스킬 효과](#스킬-효과-634)).

[#559](https://github.com/minjunkim-labs/BGLike/issues/559): 구현 세부는 아래와 같다.

| 항목 | 값 |
|---|---|
| 타격 섬광 | 48×48 RGBA 3프레임을 0.5배(24 논리px)로 기본 12fps(전체 속도 0.7 기준 8.4fps, 약 0.357초)에 한 번 재생한다. `pixel_art.tres`(#264)로 그린다. 위치는 화살이 닿는 점과 같은 대상 몸통, 나무 상자는 상자 칸 표면 −8 |
| 히트스톱 | 명중 순간 대상 그림 애니메이션을 기본 0.05초(0.7 기준 약 0.071초) 멈춘다. 그 뒤 공격자 반대쪽으로 2 논리px 밀렸다가 돌아온다(각 기본 0.04초, 0.7 기준 약 0.057초). 그림만 옮기고 `position`·칸은 바꾸지 않는다. 전투 진행은 기다리지 않는다 |
| 빗나감 잔상 | 새 그림 없이 대상의 현재 프레임을 복제해 알파 0.55 푸른 기로, 공격자 반대쪽 3 논리px에 놓고 기본 0.25초(0.7 기준 약 0.357초)에 걸쳐 사라지게 한다. 대상은 움직이지 않는다 |
| 대상 | 피해를 주는 모든 공격: 기본·스킬·반응·내성굴림형·장난스러운 화살·폭죽 화살·나무 상자. 화상 틱·낙하·밀치기·반사신경 회피는 공격이 아니라 섬광으로 보이지 않는다(화상·독 틱은 [상태 이상 효과](#상태-이상-효과-635)로 보인다) |
| 빠르게 보기 | 모든 시간이 `CombatPresentation.PRESENTATION_SPEED`([#811](https://github.com/minjunkim-labs/BGLike/issues/811), 플레이 확정 전 시작값 0.7)와 게임 시간(`Engine.time_scale`)을 따른다. 4배속에서 1/4로 줄어 히트스톱은 사실상 사라진다 |
| 화면 흔들림 | [#982](https://github.com/minjunkim-labs/BGLike/issues/982)에서 더했다(#306·#559의 "흔들림 없음" 결정을 바꾼다). 대상과 세기: 치명타 2 논리px, 전투 불능 2 논리px, 휩쓸기 시전 1 논리px. 카메라(`CombatCamera.shake`)가 화면을 정수 논리px로 `(1,0)→(-1,1)→(1,-1)→(-1,0)→(0,0)`에 세기를 곱한 자리로 옮긴다. 한 칸은 기본 0.03초(0.7 기준 약 0.043초), 다섯 칸 합계 약 0.214초이고 게임 시간을 따른다. 흔드는 중에 다시 오면 세기만 큰 쪽으로 두고 시간은 늘리지 않아, 적 턴 4배속에서 겹쳐도 계속 흔들리지 않는다. 끝나면 원래 자리로 돌아온다. 표시만 하고 전투 진행은 기다리지 않는다. 설정 화면의 「화면 흔들림」으로 끌 수 있다(처음은 켬, 설정 파일 `screen_shake`) |
| 건너뛰기 | 건너뛰기 기능은 아직 없다. 이어하기 재실행(`_replaying()`)에서는 피해 팝업·피격음과 같이 이펙트를 만들지 않는다. 건너뛰기를 만들면 `battle.gd`의 같은 조건에 더한다 |

섬광은 `scenes/combat/art/sources/effects/draw_hit_effects.py`가 코드로 픽셀을 찍는다. 표준 라이브러리만 써서 Pillow 없이 같은 명령이 같은 파일을 만든다(`hit_effect_generation.json`에 규격 기록). 팔레트는 #1010 전 `draw_item_icons.py`의 값을 옮겨 적은 것이다. 안티앨리어싱이 없고 알파는 0 또는 255다.

```sh
python3 scenes/combat/art/sources/effects/draw_hit_effects.py scenes/combat/art/effects
```

2026-11-16 실제 3-3 전투에서 명중 섬광(고철로봇 3000)과 빗나감 잔상(궁수)이 겹친 순간을 Linux Godot 4.7.2 Forward+(llvmpipe) 화면 밖 실행으로 저장했다. 화면 일부가 아니라 원본 Viewport다. [1280×720](images/hit_effects_1280x720.png), [1920×1080](images/hit_effects_1920x1080.png). 섬광 모양과 시간이 보기 좋은지는 사람이 판단한다.

## 스킬 효과 (#634)

2026-11-18, [#634](https://github.com/minjunkim-labs/BGLike/issues/634): 스킬 효과는 pixelfx(MIT)와 직접 찍기를 비교해 **직접 찍기**로 만들었다. pixelfx는 30fps·88×84 같은 큰 캔버스에 반투명과 별도 빛 층을 쓰고 Node로 시트를 뽑는다. 이 게임의 12fps·유닛과 같은 64px 캔버스·알파 0/255·게임 팔레트로 줄이면 원래 장점이 대부분 사라지고, Node 의존과 출처 화면 수정이 따라온다. 직접 찍으면 표준 라이브러리 Python 하나로 같은 바이트를 다시 만들 수 있고 외부 권리 조건이 없다. 외부 자산을 쓰지 않으므로 Credits와 번역 파일은 바꾸지 않았다. 대안인 pixelfx 효과 가공은 택하지 않았다. 나중에 다시 비교할 수 있다.

모든 효과는 `pixel_art.tres`로 0.5배, `CombatPresentation.fps(12.0)`(기본 12fps, 0.7 기준 8.4fps, [#811](https://github.com/minjunkim-labs/BGLike/issues/811))로 한 번 재생한다. 시간이 `PRESENTATION_SPEED`와 게임 시간을 따라 4배속에서 1/4로 줄고, 이어하기 재실행(`_replaying()`)에서는 만들지 않는다. 전투 진행은 기다리지 않는다.

| 효과 | 언제 | 캔버스·프레임 | 놓는 곳 |
|---|---|---|---|
| 방어막 `shield` | 성스러운 장막 | 64×64, 4 | 시전자. 유닛 프레임과 같은 기준(발 기준점 (32, 56)) |
| 회복 `heal` | 숨 고르기·물약(`healed`) | 64×64, 4 | 회복한 유닛, 위와 같음 |
| 버프 `buff` | 전투의 함성 | 64×64, 4 | `battle_cry_source`가 시전자인 살아 있는 유닛마다 |
| 궤적 `sweep_front`·`sweep_back` | 휩쓸기 시작(`CombatActions.swept`) | 128×64, 3 | 시전자 발 기준. 정면 칸이 화면 아래면 앞, 위면 뒤 그림이고 왼쪽이면 좌우를 뒤집는다. 회전하지 않는다(최근접 샘플링에서 깨진다) |

팔레트는 타격 섬광(윤곽·흰색·놋)과 `draw_item_icons.py`(RED·STEEL), `CombatUnit.HEAL_COLOR`(초록)에서 가져왔다. 규격은 `skill_effect_generation.json`에 기록한다.

```sh
python3 scenes/combat/art/sources/effects/draw_skill_effects.py scenes/combat/art/effects
```

모양·길이·색이 보기 좋은지, 실제 플레이에서 겹침이 거슬리지 않는지는 사람이 판단한다. 이 작업에서는 원본 화면 캡처를 만들지 못했다.

## 상태 이상 효과 (#635)

[#635](https://github.com/minjunkim-labs/BGLike/issues/635), 2026-11-18: 상태 이상 효과(불꽃·거품·별)는 [스킬 효과](#스킬-효과-634)와 같이 직접 찍어 만든다. 12fps·64px 캔버스·알파 0/255·게임 팔레트를 쓰고, 표준 라이브러리 Python 하나로 같은 바이트를 다시 만든다. 외부 자산을 쓰지 않으므로 `THIRD_PARTY_NOTICES.md`, Credits, 번역 파일은 바꾸지 않았다.

모든 효과는 `pixel_art.tres`로 0.5배, `CombatPresentation.fps(12.0)`(기본 12fps, 0.7 기준 8.4fps, [#811](https://github.com/minjunkim-labs/BGLike/issues/811))로 한 번 재생한다. 시간이 `PRESENTATION_SPEED`와 게임 시간을 따라 4배속에서 1/4로 줄고, 이어하기 재실행(`_replaying()`)에서는 만들지 않는다. 전투 진행은 기다리지 않는다. 표시용 신호 셋을 `CombatActions`에 더했다. 판정은 바꾸지 않는다.

| 효과 | 언제(신호) | 캔버스·프레임 | 놓는 곳 |
|---|---|---|---|
| 기절 `stun` | 기절이 걸릴 때(`status_applied`) | 64×64, 4 | 대상 유닛, 머리 위에서 도는 별 세 개. 스킬 효과와 같은 기준(발 기준점 (32, 56)) |
| 화상 `burn` | 화상이 걸릴 때(`status_applied`)와 화상 틱(`status_ticked`) | 64×64, 4 | 대상 유닛, 몸에서 오르는 불꽃 |
| 독 `poison` | 독이 걸릴 때(독안개 내성 실패 포함)와 독 틱 | 64×64, 4 | 대상 유닛, 발치 웅덩이와 오르는 거품 |
| 넘어짐 `fallen` | 기름 미끌거림에 실패해 넘어질 때(`status_applied`) | 64×64, 3 | 대상 유닛, 발치에서 퍼지는 먼지 |
| 점화 `ignite` | 기름이 점화될 때(`oil_ignited`) | 64×64, 4 | 탄 기름 칸마다 칸 표면에 불기둥 |

- `status_applied(target, kind)`: kind는 `stun`·`burn`·`poison`·`fallen`. 거부된 부여(보스 기절, 물 칸 화상, 3중첩 초과)에서는 나오지 않는다.
- `status_ticked(unit, kind, amount)`: 턴 시작 화상·독 틱마다 한 번. 대상과 굴린 피해량이 있다. 독 내성에 성공해 지워진 독에는 나오지 않는다. 기존 `hit_landed`·`damaged`·`feedback`은 그대로다.
- `oil_ignited(cells)`: 이어진 기름 칸 목록으로 한 번.
- 점화는 유닛마다 화상을 두 번 부여하므로 `burn` 효과가 같은 자리에 두 개 겹쳐 하나처럼 보인다. 판정을 건드리지 않으려고 그대로 둔다.
- 상태가 풀릴 때, 기름 장판이 깔릴 때의 효과는 만들지 않았다.

팔레트는 `draw_skill_effects.py`의 값이다. 규격은 `status_effect_generation.json`에 기록한다.

```sh
python3 scenes/combat/art/sources/effects/draw_status_effects.py scenes/combat/art/effects
```

모양·길이·색이 보기 좋은지, 실제 플레이에서 겹침이 거슬리지 않는지는 사람이 판단한다. 이 작업에서는 원본 화면 캡처를 만들지 못했다.

## 전투 불능 효과 (#636)

[#636](https://github.com/minjunkim-labs/BGLike/issues/636), 2026-11-20: 전투 불능 효과는 pixelfx(MIT)와 직접 찍기를 비교해 **직접 찍기**로 만들었다. 이유는 [스킬 효과](#스킬-효과-634)와 같다(pixelfx는 30fps·큰 캔버스·반투명 층이라 12fps·64px·알파 0/255로 줄이면 장점이 사라지고 Node 의존과 출처 수정이 따른다). 게다가 이번 효과의 중심은 유닛 그림 복제라 외부 그림이 맞지 않는다. 외부 자산을 쓰지 않으므로 `THIRD_PARTY_NOTICES.md`에 자체 제작물 한 줄만 더했고 Credits와 번역 파일은 바꾸지 않았다.

`CombatActions.downed`(`incapacitate`가 유닛을 숨기기 전에 낸다)에 `battle.gd`가 `CombatHitEffects.play_down`을 잇는다. 피해로 쓰러질 때와 전투 포기가 모두 이 신호를 지난다. 판정과 신호 순서는 바꾸지 않는다. 밀림·낙하·낙사는 `_land`가 칸만 바꾸고 이 신호를 내서 그 순간 유닛의 표시 좌표가 아직 떠난 칸에 있다. 그래서 `play_down`은 유닛 좌표 대신 `battle.gd`가 넘기는 유닛이 선 칸의 표면(`map_to_surface(unit.cell)`)을 기준으로 삼아 효과가 착지 칸에 뜬다([#717](https://github.com/minjunkim-labs/BGLike/issues/717)).

| 효과 | 내용 | 놓는 곳 |
|---|---|---|
| 쓰러짐 잔상 | 유닛의 현재 프레임을 복제한 `Sprite2D`. 0.06초 흰빛으로 번쩍인 뒤 4 논리px 가라앉으며 알파 0으로 사라진다(`DOWN_FADE_TIME` 0.35초) | 유닛이 선 칸의 표면(밀림·낙하·낙사 뒤에는 착지 칸) 발 기준. 유닛과 따로 서므로 유닛이 숨거나 해제돼도 혼자 끝난다 |
| 폭발 `down` | 64×64, 4프레임. 발치에서 퍼지는 먼지 고리와 위로 흩어지는 조각 | 스킬·상태 효과와 같은 발 기준점 (32, 56). 잔상과 같은 칸 표면 |

- 시간: 쓰러짐은 유닛 자신의 연출이라 유닛 공격 fps와 같이 [전체 속도 계수](combat/combat-ui.md#5-전체-속도)(`CombatPresentation.PRESENTATION_SPEED`)를 곱한다. 폭발은 `CombatPresentation.fps(12.0)`(0.7에서 8.4fps, 4프레임 약 0.48초), 잔상 사라짐은 `CombatPresentation.duration(DOWN_FADE_TIME)`(0.5초)이다. 플레이로 고칠 곳은 계수와 `DOWN_FADE_TIME`이다. 타격 섬광·히트스톱·피격 밀림·빗나감 잔상·스킬·상태 효과도 같은 계수를 따른다([#811](https://github.com/minjunkim-labs/BGLike/issues/811), 흰빛 번쩍임 `DOWN_FLASH_TIME` 0.06초만 고정).
- 게임 시간이라 4배속에서는 그 위에 1/4로 준다. 이어하기 재실행(`_replaying()`)에서는 만들지 않는다. 일반 적 처치 때는 전투 진행을 기다리지 않으며, 마지막 적을 처치해 승리할 때만 사라짐 연출(`CombatHitEffects.down_duration()`)이 끝나고 추가 여운(`VICTORY_DELAY = 0.4`초)이 지난 뒤에 승리 결과 창과 승리곡을 연다([#728](https://github.com/minjunkim-labs/BGLike/issues/728)).
- 같은 순간 틱으로 쓰러진 유닛에 화상·독 효과가 겹칠 수 있다([상태 이상 효과](#상태-이상-효과-635)의 남은 지적). 정리하지 않았다.

규격은 `down_effect_generation.json`에 기록한다.

```sh
python3 scenes/combat/art/sources/effects/draw_down_effect.py scenes/combat/art/effects
```

모양·길이·색이 보기 좋은지, 0.7 계수에서 답답하지 않은지는 사람이 판단한다. 이 작업에서는 원본 화면 캡처를 만들지 못했다.

## 마법사 연출 (#705)

[#705](https://github.com/minjunkim-labs/BGLike/issues/705), 2026-12-08([도트 작업 지시서](../planning/dev-request-mage-sprite.md) 3-5절): 마법사 기본 공격 투사체(쐐기돌)와 갈라진 대지 열림·닫힘 연출은 [스킬 효과](#스킬-효과-634)와 같이 표준 라이브러리 Python(`draw_mage_effects.py`)으로 직접 찍어 만든다. 알파 0/255·2px 여백·`encode_png` 재사용으로 같은 명령이 같은 바이트를 만든다.

| 효과 | 용도 | 캔버스·프레임 | 놓는 곳 |
|---|---|---|---|
| 쐐기돌 `keystone` | 기본 공격 곡사 투사체 | 32×32, 4 | 시전자에서 목표 칸으로 곡사 비행 |
| 갈라진 대지 열림 `fissure_open` | 낭떠러지 생성 순간 | 64×64, 4 | 바뀌는 칸 표면 중앙 |
| 갈라진 대지 닫힘 `fissure_close` | 집중 종료 복구 순간 | 64×64, 4 | 복구되는 칸 표면 중앙 |

규격은 `mage_effect_generation.json`에 기록한다.

```sh
python3 scenes/combat/art/sources/effects/draw_mage_effects.py scenes/combat/art/effects
```

같은 [#705](https://github.com/minjunkim-labs/BGLike/issues/705)에서 마법사 스킬용 지형·소품 자산 두 종을 `world_generation.json`과 `normalize_terrain.py` 파이프라인에 추가했다([도트 작업 지시서](../planning/dev-request-mage-sprite.md) 3-3·3-4절).

- `scenes/combat/art/props/rock_wall.png`: 바위벽 소품(64×64 RGBA, 논리 32×32, 발밑 여백 8px). 기존 `rock.png`와 구분되는 각진 세운 돌벽으로, `props` 어두운 톤을 적용한다.
- `scenes/combat/art/terrain/antlion.png`: 개미지옥 바닥 덮개(64×32 RGBA 아이소메트릭 마름모, 바깥 투명). `floor_tiles.png`와 같은 마름모 투영과 `terrain` 어두운 톤(평균 명도 `< 0.35`)을 적용해 임의의 바닥 칸 위에 바로 겹쳐 그릴 수 있다.

## 주사위

[#519](https://github.com/minjunkim-labs/BGLike/issues/519): 판정 주사위 그림은 48×48 RGBA 원본을 0.5배로 쓴다(24 논리px). 2px 어두운 윤곽과 왼쪽 위 광원을 쓰고 그림 안에는 숫자를 넣지 않는다. 면 수(d4~d20)×다섯 상태 그림과 액체 마스크를 `scenes/combat/art/dice/`에 둔다. `python3 scenes/combat/art/sources/dice/draw_dice.py scenes/combat/art/dice`가 같은 파일을 만들고, 규격은 `sources/dice/dice_generation.json`에 있다. 상태·게이지·숫자 배치의 결정은 [주사위 굴림 연출](combat/dice-presentation.md#도트-디자인-519)에 있다.

## 표시 크기 (#362)

[#362](https://github.com/minjunkim-labs/BGLike/issues/362), 2026-10-27 사용자 위임: 스킬·아이템 그림은48×48 원본을 0.5배로 써서24 논리px로 표시한다. 전투 HUD 스킬 버튼, 정비의 장비·보상·가방 칸, 선택 상세, 드래그 미리보기가 `CombatActionRules.ICON_SIZE` 하나를 쓴다. 입력 영역은 줄이지 않는다. 스킬 버튼은52×34, 정비 칸은36×36이다. 턴 순서 초상(32)과 정비 카드 초상(64)은 이 범위 밖이다. 전투 HUD 패시브 칸(22×34)도 같은 16 논리px·32px 원본이다([패시브 아이콘](#패시브-아이콘)). 정비 카드의 작은 물약 칸(그림 16)은 크기를 그대로 두고, 같은 0.5배 규칙으로 물약류마다 32px 원본 `<icon>_pip.png`(`potion_pip.png`, `oil_bottle_pip.png`)를 함께 찍는다. 칸의 입력 영역은 20×20이다([#577](https://github.com/minjunkim-labs/BGLike/issues/577)).

원본을 48로 줄여 기존 0.5배 규칙과 [해상도 ADR](../adr/0002-resolution.md#결정) 결정3을 지킨다. 두 생성기는 64px 설계 격자의 도형을 48px 캔버스에서 다시 찍는다. 64px 그림을 줄이지 않는다.

후보는 Issue에 적힌32·24·16이다. 실제1-1 전투 HUD와 정비 화면을 Linux Godot 4.7.2 Forward+(llvmpipe) 원본 Viewport로 1280×720, 1366×768, 1440×900, 1920×1080, 2560×1440, 2560×1600에서 저장했다. 64px 원본일 때 1텍셀이 차지하는 화면 px는 다음과 같았다.

| 표시 | 배율2 (1280×720·1366×768·1440×900) | 배율3 (1920×1080) | 배율4 (2560×1440·2560×1600) |
|---|---|---|---|
| 32 | 1 (Nearest와 같음) | 1.5 (#264 셰이더) | 2 (Nearest와 같음) |
| 24 | 0.75 (Nearest 축소) | 1.125 (#264 셰이더) | 1.5 (#264 셰이더) |
| 16 | 0.5 (Nearest 축소) | 0.75 (Nearest 축소) | 1 (Nearest와 같음) |

#264 셰이더는 1텍셀이 화면 1px보다 클 때만 섞는다. 1px 이하로 줄어들면 Nearest로 텍셀 일부를 건너뛴다.

- 32: 정비 칸36에서 그림과 칸 테두리 사이가 논리1px(1280×720의 화면2px)이다. 스킬 버튼에서도 그림이 비용 마크에 붙는다.
- 24(64 원본): 배율2에서 텍셀4줄 중1줄을 건너뛴다. 2텍셀 윤곽은 남지만 검날 가장자리 계단이 고르지 않고 방어구 줄무늬 일부가 빠진다. 그래서 원본을48로 바꿨다. 48 원본은 32 원본과 같이 배율2·4에서 정수(1px·2px), 배율3에서 1.5px다.
- 16: 배율2에서 위 [아이템 아이콘](#아이템-아이콘)의640×360 캡처처럼 활시위, 방어구 무늬, 숨 고르기의 바람 선, 밀치기 손가락이 뭉개진다.

![32·24·16 논리px 비교: 1280×720 전투 HUD와 정비 화면(64 원본)](images/icon_size_1280x720.png)

![32·24·16 정비 보상 칸 확대: 1280×720, 1920×1080, 2560×1440(64 원본)](images/icon_size_scales.png)

채택 후 같은 화면을48 원본으로 다시 저장했다. 배율2·4에서 도트 크기가 고르고, 배율3은 유닛·지형과 같이 셰이더가 처리한다.

![24 논리px·48 원본: 1280×720, 1920×1080, 2560×1440의 HUD와 정비 칸](images/icon_size_48_source.png)

## UI

화면 UI도 도트 기준을 따른다. 테마 값의 원본은 `scenes/ui_theme.tres`다.

- 글꼴: Galmuri11 하나(`scenes/ui/fonts/Galmuri11.ttf`, OFL-1.1). 테마 기본 크기 11. 11px 격자라 창 배율 2·3에서 정수 배율이 된다. 코드가 실제로 쓰는 크기는 6·8·10·11·13·14·16·20이다. 6은 패시브 칸 점과 유닛 위 상태 아이콘의 중첩 수, 8은 스킬 칸 단축키·비용 기호·횟수 배지와 적 `◆` 배지, 유닛 위 상태 아이콘의 `+n`, 10은 메인 화면 안내·버전 글자, 캐릭터 선택 화면의 보조 글자, 피해 팝업, 11은 기본과 패시브 칸 첫 글자, 13·16은 주사위 판정 요약(능력치 판정·절대 판정), 14는 창 제목(`Window/font_sizes/title_font_size`), 출처·도움말 소제목, 전투 시작 버튼, 16은 메인·도움말·설정·일시정지·캐릭터 선택·정비 제목, 20은 전투 결과 글자다. 라이선스 고지는 [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md#현재-추적된-글꼴)에 있다.
- UI 색: 아이템 팔레트(`draw_item_icons.py`)에서 고른다. 패널 면 `#21223D`, 강조 외곽선 `#CC8E4D`, 버튼 기본 `#223940`·호버 `#365D61`·눌림 `#18292D`·비활성 `#464254`, 본문 글자 `#F5EBDB`, 보조 글자 `#C5B29F`, 강조 글자 `#EBBA84`, 비활성 글자 `#85736C`, 포커스 테두리 `#EBBA84`(#910 개편 뒤 지금은 `#E5A952`, 아래 [UI·아트 개편 기준](#ui아트-개편-기준-907909-910911912-지형-반영)). 본문 글자와 패널 면은 약 13:1이다.
- 9-slice 프레임: 16×16 RGBA 3종(`scenes/ui/art/frames/panel.png`, `accent_panel.png`, `button.png`). 바깥 1px 외곽선, 안쪽 1px 면, 왼쪽 위 1px 밝은 모서리, 모서리 2×2 깎기, 여백 4px. #911부터 색을 PNG에 직접 찍는다(`draw_ui_frames.py`). 지금 `modulate_color`는 강조 버튼의 호버(1.1)·눌림(0.85) 밝기와 슬라이더 막대(`slider_track.png`)에만 쓴다. 같은 명령은 같은 파일을 만든다(`scenes/ui/art/sources/draw_ui_frames.py`, 설명은 `ui_frame_generation.json`).
- 1배 예외: `StyleBoxTexture`에는 0.5배 축척이 없어 프레임은 텍셀과 논리 px가 1:1이다. 배율 2·3에서 정수로 찍혀 셰이더가 필요 없다. 유닛·지형의 0.5배 규칙(#264)과 다른 예외다.
- HUD 패널 변형: 공용 테마에 `HudPanel`(`panel.png`, 면 #21223D, 여백 4/3)과 `HudAccentFrame`(`accent_panel.png`, #CC8E4D, 면을 칠하지 않는 선택 표시)이 있다. 전투 HUD(로그·스킬 묶음·순서 묶음·유닛 정보·결과)·호버 설명·정비 패널이 쓴다. 체크박스는 UI 팔레트 색이다. 전투 HUD는 `scenes/ui_theme.tres`를 직접 지정하고, `CanvasLayer` 아래의 정비 화면도 `theme`을 직접 준다.
- `StyleBoxFlat`로 남긴 것: 초상·스킬·패시브 칸·횟수 배지(테두리 색이 차례·선택·켜짐을 뜻한다), 정비 아이템 칸·빈 가방 칸·드래그 강조(보상·선택·놓을 수 있음), 5px 높이의 HP 바, 포커스 테두리. 9-slice 한 장은 면과 테두리를 따로 칠하지 못한다. 스킬 칸의 모양은 #517이 정했다. 칸 안 비용 기호와 횟수 배지의 글자 크기는 #517이 정했고 지금 코드는 둘 다 8이다. 패시브 칸의 6(점)은 그대로 둔다([스킬 바](combat/combat.md)). 패시브 칸은 그림이 있으면 글자 대신 [아이콘](#패시브-아이콘)을 쓰고, 그림이 없을 때의 첫 글자는 11이다. 정비 제목 16과 결과 글자 20도 14 예외와 같이 남긴다.
- 메뉴 화면(#557): 설정은 `MenuPanel`(`PanelContainer` 변형, `panel.png`, 면 #21223D, 여백 좌우 12·위아래 10)이 내용 전체를 감싼다. 볼륨 슬라이더(`HSlider`)는 막대(`slider_track.png`, 8×8 회색조 9-slice 여백 2, 안쪽 윗줄 밝은 가장자리)와 손잡이(`slider_grabber.png`·`slider_grabber_highlight.png`, 8×12 색 포함)를 쓴다. 막대 면 #18292D, 채운 부분 #365D61, 포커스·호버로 강조한 채운 부분 #CC8E4D이고 색은 `StyleBoxTexture.modulate_color`다. 손잡이는 아이콘이라 modulate가 없어 색을 원본에 넣는다(외곽선 #18292D, 면 #C5B29F, 밝은 가장자리 #F5EBDB, 강조 손잡이 면 #EBBA84). 도움말 탭(`TabBar`)은 버튼 규칙을 따른다. 고르지 않은 탭은 버튼 기본색, 호버와 고른 탭은 버튼 호버색이고 고른 탭 글자만 강조 글자색 #EBBA84다. 모두 텍셀이 논리 px와 1:1이다.
- 타이틀(#557): 로고는 `scenes/ui/art/title/logo.png`(108×24)다. 5×7 칸 글자 `BGLike`를 칸당 3×3 px로 찍고 1px 외곽선과 오른쪽 아래 1px 그림자를 둔다. 면 #EBBA84, 윗변 #F5EBDB, 외곽선 #18292D, 그림자 #0B1215다. 임시 이름이라 정식 이름이 정해지면 바꾼다. 배경은 새 그림 없이 `scenes/title_backdrop.gd`가 1막 1스테이지의 실제 맵(`CombatMap`)과 전사·궁수 오른쪽 대기 그림 한 장씩을 2배로 키워 어둡게(`modulate` `Color(0.38, 0.38, 0.48)`) 깐 정지 그림이다. 지형·유닛 원본이 0.5배라 2배면 텍셀이 논리 px와 1:1이다. 맵 칸 표면의 가운데를 논리 화면 가운데에 두고 정수 논리 px로 반올림한다.
- 생성: `python3 scenes/ui/art/sources/draw_menu_art.py scenes/ui/art`가 슬라이더 그림 셋과 로고를 만든다(표준 라이브러리만, 같은 명령은 같은 파일). 규격은 `scenes/ui/art/sources/menu_art_generation.json`에 있다.
- 버튼 상태: 기본·호버·눌림·비활성은 같은 `button.png`를 쓰고 색만 바꾼다. 눌림은 면만 어둡게 하고 내용물을 밀지 않는다. 선택은 강조 프레임으로 나타내고 버튼 테두리에 색을 더하지 않는다. 포커스는 빈 중앙의 테두리(`StyleBoxFlat`)다.

## UI·아트 개편 기준 (#907·#909, #910·#911·#912 지형 반영)

[#907](https://github.com/minjunkim-labs/BGLike/issues/907)과 [#909](https://github.com/minjunkim-labs/BGLike/issues/909)에서 확정한 어두운 톤·도트 물성 개편 기준이다. 실제 코드·자산 반영은 [#910](https://github.com/minjunkim-labs/BGLike/issues/910)(전투 HUD), [#911](https://github.com/minjunkim-labs/BGLike/issues/911)(UI 테마·정비·타이틀·공용 메뉴), [#912](https://github.com/minjunkim-labs/BGLike/issues/912)(지형·소품·유닛)에서 화면 단위로 완결된 PR로 단계 적용한다. 끝나지 않은 기능은 꺼진 진입점 뒤에 둔다.

- **기준 우선순위**: `문서·코드 > 640×360 픽셀 예산 > Stitch 시각 시안`. 외부 목업(Stitch)은 배치·질감·톤만 참고하며, 마름모 격자·수치·문구는 항상 이 문서와 실제 코드를 따른다.
- **어두운 석재 팔레트 토큰과 대비 (`#911`에서 위 `## UI` 절의 아이템 팔레트 색 `#21223D` 등과 회색조 `modulate_color` 방식을 대체한다)**:
  - 배경·면: 외곽·배경 `#0D0F14`, 패널 면 `#161A22`, 슬롯 기본 `#1F2530`, 호버 `#2B3444`, 눌림 `#12161D`, 비활성 `#1B1E26`.
  - 경계: 바깥 1px 외곽선 `#090B0E`, 석재 테두리 `#3A4354`, 왼쪽 위 1px 베벨 `#525E75`, 오른쪽 아래 1px 그림자 `#10131A`. 외곽선·베벨·그림자가 서로 다른 색이므로 회색조 한 장에 단일 `modulate_color`를 곱하지 않고 `draw_ui_frames.py`가 색을 원본 PNG에 직접 찍는다.
  - 강조·글자: 강조·포커스 단일 색 `#E5A952`(포커스에 아군 팀색 파랑을 혼용하지 않는다), 주 글자 `#F2E9D8`(패널 대비비 12:1 이상), 보조 글자 `#9AA3B2`(패널 대비비 4.5:1 이상).
  - 전술 의미: 아군 `#3B82F6`, 적·위험 `#EF4444`, 행동 `#4ADE80`, 보조 행동 `#F59E0B`, 반응 `#A78BFA`, 이동 격자 `#38BDF8`, 공격 사거리 `#F59E0B`(보조 행동과 같은 호박색을 쓰되 화면 위치와 모양으로 구분한다). 모든 의미 색은 모양 또는 부호(`+`/`-`)와 함께 쓴다.
- **글꼴 토큰**: 본문은 `Galmuri11` `11px`을 유지한다(제목은 `11px` 또는 그 2배인 `22px`, 또는 기존 예외를 실창 캡처로 확인한다). 스킬 칸 안 단축키 숫자(`1~9`)는 위 `## UI` 절의 횟수 배지(`8px`, `#517`)와 같은 예외 근거로 `8px`을 쓰되 `1px` `#090B0E` 외곽선을 필수로 둘러 아이콘과 섞이지 않게 한다.
- **도트 9-slice 물성 (`draw_ui_frames.py`, `1텍셀 = 1 논리 px`)**:
  - 패널·버튼: 네 모서리 `2×2px` 깎기, 바깥 1px `#090B0E` 외곽선, 왼쪽·위 1px 밝은 베벨(`#525E75`)과 오른쪽·아래 1px 어두운 그림자(`#10131A`).
  - 오목한 슬롯 홈(Inset Well): 스킬·장비·가방·초상 칸은 왼쪽·위에 어두운 그림자, 오른쪽·아래에 밝은 테두리를 두어 안으로 파인 홈으로 표현한다.
  - 강조 코너: 활성 유닛 카드, 선택된 카드, 보상·유니크 칸, `턴 종료`·`다음 스테이지`·`시작` 버튼에는 네 모서리 `3×3px` 금색(`#E5A952`) 코너 리벳을 찍는다. 구현 시 4배 확대 모서리 크롭으로 물성을 확인한다.
- **초상·주사위 도트 밀도 규칙**:
  - `scenes/combat/art/dice/`의 `48×48` 원본은 `0.5배(24 논리 px)` 그대로 쓴다. `16 논리 px` 자리가 필요하면 `draw_dice.py`에 `32×32`(0.5배 = `16 논리 px`) 전용 미니 주사위 세트를 추가한다(`48×48`을 `0.33배`로 임의 축소하지 않는다).
  - 초상은 턴 순서 `32 논리 px`(0.5배), 정비·캐릭터 선택 `64 논리 px`(1텍셀 = 1 논리 px)로 고정한다.
  - 현재 예외: 능력치·판정 아이콘은 48px 원본을 12 논리 px로 써서 1 논리 px에 4텍셀이다. 바닥 전리품 표시 아이콘은 배율 0.22(`scenes/combat/map.gd`)다. 전투 HUD 초상은 64px 프레임을 24 논리 px로 줄여 쓴다(`scenes/combat/turn_hud.gd`). 정비·캐릭터 선택 초상은 64 논리 px 1:1이다. 이 항목은 [도트 규칙](#도트-규칙)([#959](https://github.com/minjunkim-labs/BGLike/issues/959))의 밀도 예외로 남긴다.
- **맵 바깥 어둠과 비네트 (#961)**:
  - 맵 바깥은 외곽·배경 토큰 `#0D0F14`다(`project.godot` `default_clear_color`, 부트 화면 배경, 앱 아이콘 배경, 턴 순서 스크롤 끝 그라데이션).
  - 전투 화면 가장자리를 `#0D0F14`로 살짝 어둡게 한다(`scenes/combat/art/vignette.gdshader`). 화면 가운데에서 모서리까지를 `1.414`로 본 거리 `0.6`부터 어두워져 모서리 불투명도 `0.55`에 이른다. 층은 맵·유닛 위, HUD 아래(`UI` CanvasLayer의 첫 자식)라 HUD 글자 대비는 바뀌지 않는다. 맵 위에 뜨는 피해 숫자·체력 막대는 화면 가장자리에서 함께 어두워진다.
  - 맵 아래 기초면(높이 0 이상 칸의 아래 8 논리 px)은 아래로 갈수록 `#0D0F14`로 섞여 마지막 줄이 바깥 색과 같다(`map.gd` `_height_art_for`). 안쪽 칸의 기초면은 앞 칸이 덮으므로 맵 가장자리와 구덩이 둘레에서만 보인다. 높이 차 벽면은 그대로다.
- **흑백 명도 게이트와 어두운 적 보강**:
  - 9개 스테이지 실창 캡처를 흑백으로 바꿨을 때 `바닥 명도 < 35%`, 모든 아군·적 유닛과 격자·텍스트가 구분돼야 한다.
  - 거미류처럼 어두운 적 유닛에는 `1px` 밝은 림 또는 바닥 링 보강 규칙을 적용해 어두운 바닥에 묻히지 않게 한다.
- **지형 팔레트 치환과 CC0 선별 편입 기준**:
  - 1차는 기존 `64×32` 파이프라인(`floor_tiles.png`, `wall.png`, `normalize_terrain.py`)과 소품에 어두운 팔레트를 적용해 텍셀 밀도를 지킨다.
  - 경사·변주 타일이 필요할 때만 `Tiny Tactics - Battle Kit I`(CC0 1.0 Universal, No AI)을 `64×32` 정수 밀도로 정규화해 선별 편입하고 [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md)와 게임 안 `출처` 화면에 기록한다.
- **코드 생성 이펙트·아이콘 팔레트 (#912)**: `draw_*_effects.py`·`draw_*_icons.py`·`draw_dice.py`의 윤곽색은 `#090B0E`, 이펙트 흰색은 `#F2E9D8`, 황동 중간색은 강조 `#E5A952`로 맞췄다. #1010 뒤로 스킬·아이템·패시브·능력치·전투 수치 아이콘은 이 절이 아니라 [아이콘 공통 규칙](#아이콘-공통-규칙-1010)(유닛 팔레트, HP·AC·이동 수치 아이콘만 UI 색)을 따른다. 공격 능력치 `#F59E0B`는 이미 토큰 값이다. 갈라진 대지의 심연은 `#0D0F14`다. 토큰에 없는 색은 색상을 두고, 어두운 바닥(바닥 평균 상대 휘도 약 5~10%)에서 묻히는 가장 어두운 몸체 톤만 올렸다: 흙 어두운 톤 `#8A5C38`, 돌 어두운 톤 `#685E62`, 청록 `#2C545C`·`#488084`, 아이템 남색은 석재 `#3A4354`·`#525E75`로 바꿨다(#1010 전 아이콘). 체력·치유 초록, 방어 하늘색, 불·독 계열은 토큰이 없고 이미 밝아 그대로 둔다. 능력치 6색은 유닛 팔레트 안의 색이다([능력치 아이콘](#능력치-아이콘-795)). 주사위 몸체색 중 성공 `#70C76D`·실패 `#DF6256`·절대성공 `#F4CF69`는 `unit.gd`·`dice_roll_view.gd` 상수와 값을 맞춰 두므로 그 코드가 토큰으로 바뀔 때 함께 바꾼다. 절대실패 보라 `#4A2A5C`는 `draw_dice.py`에만 있는 색이고 그대로 둔다.
- **유닛 외형 기준 충돌**: 전사·궁수 도트의 외형 정리(`pixel-art.md` 9행과 `warrior.md`·`archer.md`의 어긋남)는 [#913](https://github.com/minjunkim-labs/BGLike/issues/913) 기획자 확인 뒤에 반영한다.

## 검증과 현재 상태

#194의 유닛10종과120개 프레임(`scenes/combat/art/units/`의 10종 × 12프레임. 독안개 거미는 [#462](https://github.com/minjunkim-labs/BGLike/issues/462)에서 더한 열 번째다. 지금은 마법사·돌멩이 요정을 더해 12종 × 12프레임, 144장이다)·애니메이션·초상 연결을 포함한다. #195의 [실제 도트 지형과9개 맵](stages/terrain-maps.md)을 함께 통합한다. 각 티켓의 최종 Evidence가 직접 확인·독립 리뷰·CI·병합의 근거다. 파일 존재만으로 그 절차를 완료했다고 판단하지 않는다.

자동 검사는 실제 로드한 프레임 크기·투명 여백·서로 다른 애니메이션 프레임과 실제 전투 동작을 확인한다. 직접 검수는 [해상도 ADR](../adr/0002-resolution.md#결정)의 검증 해상도에서 수행한다. #194·#195의640×360 캡처는 당시 기록이다. 비활성 Godot 창에 연결한 입력만 보낸다. 원본 Viewport를 `RenderingServer.frame_post_draw` 뒤에 저장한다. 움직임·발밑·선택·HP·가림 윤곽·화살을 확인한다. 9개 맵의 표시와 이동·점프·환경 상호작용도 확인한다. 자동 검사 성공을 시각 검수로 대신하지 않는다.

최종 head·직접 확인 기록·대표 캡처는 [#194 최종 검증 근거](https://github.com/minjunkim-labs/BGLike/issues/194#issuecomment-6315983770)에 있다. 9개 맵의 근거는 [#195 최종 검증 근거](https://github.com/minjunkim-labs/BGLike/issues/195#issuecomment-6315984269)에 있다. 찾지 못한 근거는 각 코멘트에 "근거 없음"으로 적었다.
