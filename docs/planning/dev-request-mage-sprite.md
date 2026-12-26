# 마법사 도트 이미지 작업 지시서

> 마법사에게 필요한 그림을 생성 모델로 만드는 세션(사람 또는 에이전트)에 넘기는 문서입니다. **무엇을, 어떤 모습으로, 어떤 규격과 기록으로** 만들지 적었습니다. 이 프로젝트에는 사람 도트 제작자가 없고, 기존 유닛·지형·소품은 생성 모델로, 이펙트·아이콘은 코드로 직접 찍어 만들었습니다([제작 기준](../design/pixel-art.md)).
>
> - 작성일: 2026-12-07, 개정: 2026-12-08(작업 지시서로 바꿈, 범위 확대)
> - 규칙 기준: [유닛 이미지 납품 규격](../design/pixel-art.md#유닛-이미지-납품-규격)과 [제작과 납품](../design/pixel-art.md#제작과-납품). 이 문서와 충돌하면 그 문서가 우선합니다.
> - 캐릭터 기준: [마법사](../design/characters/mage.md)의 캐릭터 시트(외형 메모)와 스킬
> - 개발 Issue: [#705](https://github.com/minjunkim-labs/BGLike/issues/705)
> - 상태: **구현 완료·검수 대기.** 마법사·돌멩이 요정·바위벽·개미지옥 도트와 스킬 연출·아이콘을 `main`에 반영했고, 7장 기획 검수가 남아 있습니다. 이름과 외형은 세계관(M7) 전의 가칭입니다.

---

## 1. 목표

**마법사와 마법사 스킬이 만드는 것을 전용 그림으로 화면에 띄웁니다.** 기존 그림을 대신 쓰지 않습니다(2026-12-08 결정). 화풍은 지금 [제작 기준](../design/pixel-art.md#방향)에 맞춰서 12/22~12/23 플레이에서 마법사만 따로 놀지 않게 합니다.

| 확인하려는 것 | 확인하지 않는 것 |
|---|---|
| 전사·궁수와 한눈에 구분되는 실루엣과 색 | 전체 아트·UI/UX 개편(별도 Issue, 12/24 이후) |
| 64×64 캔버스와 발밑 피벗 (32,56)에서 전투 타일 위에 어색하지 않게 서는지 | 프레임 수와 재생 속도의 최종값(기존 기본값을 씀) |
| 바위벽이 기존 바위와, 개미지옥이 기존 장판과 구분되는지 | 세계관 확정 뒤의 외형 개편 |

---

## 2. 생성 도구와 기록

특정 도구에 묶지 않습니다. 이번 생성은 **Antigravity + Nano Banana Pro**로 합니다(2026-12-08 결정). 기존 9종은 내장 `image_gen`으로 만들었습니다.

| 항목 | 내용 |
|---|---|
| 참고 이미지 | 전사·궁수의 시트(`scenes/combat/art/sources/units/`)를 화풍 참고로 함께 넣음. 기존 그림을 복제하지 않음 |
| 유닛 가공 | 4열×3행 시트를 `normalize_units.py`로 잘라 64×64로 줄임. 유닛별 16색 이하·1텍셀 외곽선으로 정리함([도트 규칙](../design/pixel-art.md#도트-규칙)) |
| 생성 기록 | 유닛은 `unit_generation.json`, 소품·재질은 `world_generation.json`에 항목을 더함. `generator`에 실제 도구와 모델 이름, 날짜를 적음. 프롬프트·원본 파일 경로도 기존 항목과 같은 형식으로 남김 |
| 권리 기록 | [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md)에 생성 도구, 날짜, 레퍼런스 게임 이미지를 넣지 않았다는 사실, 결과물에 보이지 않는 SynthID 워터마크가 들어 있다는 사실을 적음 |

---

## 3. 만들 것

### 3-1. 마법사 유닛 (1순위)

컨셉은 **지하 굴착 도시 출신의 두더지 인간 측량사**입니다.

| 항목 | 내용 |
|---|---|
| 체구 | 전사·궁수보다 작은 체구. 세 직업 중 가장 작게 보이도록 |
| 핵심 요소 | 굴착 고글, 두꺼운 장갑 |
| 색 | 흙색 바탕에 포인트 한 색. 전사(인디고)·궁수(청록)와 겹치지 않는 색 |
| 분위기 | 지하 도시의 측량·굴착 장비를 쓰는 SF 기술자. 마법은 지반 공명 같은 기술로 보이는 쪽 |
| 쓰지 않는 것 | 시각 장애 표현, 맨발. 특정 작품의 인물·고유 설정을 닮게 하는 것 |

| 상태 | 읽혀야 할 것 |
|---|---|
| `idle` | 땅을 딛고 선 자세. 고글과 장갑이 보임 |
| `move` | 작은 보폭. 피벗이 흔들리지 않음 |
| `attack` | **땅에서 돌을 뽑아 위로 던지는 동작**(결정, 2026-12-08). 기본 공격 쐐기돌이 곡사라 던지는 방향이 위로 읽혀야 함. 날아가는 돌은 그리지 않음(3-5) |

시안 프롬프트 초안입니다. 기존 `seed_prompt`의 규격 문장(투명 배경, 3/4 시점, 안티앨리어싱 없음, 한 캐릭터만)을 그대로 이어 붙입니다.

```text
Create ONE original production pixel-art RPG sprite seed, on a fully transparent background.
Subject: a small, compact mole-folk surveyor-engineer from an underground mining city,
earth-brown work coat and hood, large digging goggles pushed up on the head, thick oversized
work gloves, a short surveying rod with a brass ground-resonance head held in the RIGHT-facing hand,
one accent color (not indigo, not teal). Clearly shorter than a human swordsman.
Original design, no existing game character. Match the provided reference sprites only for
palette restraint, pixel density and proportions, no character copying.
```

### 3-2. 돌멩이 요정 유닛 (2순위)

마법사가 부르는 소환수입니다([돌멩이 요정](../design/characters/mage.md#돌멩이-요정-소환)). 이름은 가칭입니다.

| 항목 | 내용 |
|---|---|
| 모습 | 돌과 흙으로 된 작은 생물. 마법사보다 작게(최대 48×42. 처음엔 새끼 거미와 같은 48×30이었으나 #1014 새 그림에 맞춰 높였다) |
| 색 | 바위벽과 같은 돌색에 마법사의 포인트 색을 한 점 |
| 상태 | `idle`, `move`, `attack`(약한 근접 박치기·주먹). 좌우 각각(`left`는 반전, 3-6) |

### 3-3. 바위벽 소품 (1순위)

[바위벽](../design/characters/mage.md#바위벽)은 높이 2의 환경 오브젝트입니다. 기존 소품(`rock`)과 같은 규격으로 만들되, **세운 벽**으로 읽혀야 합니다.

| 항목 | 내용 |
|---|---|
| 모습 | 땅에서 솟아오른 정사각 돌기둥(2026-12-22 결정, 전에는 판 모양). 칸을 꽉 채움. 아래쪽에 갈라진 흙. 자연 바위(`rock`)보다 각지고 곧음 |
| 규격 | 기존 소품 프롬프트처럼 32×16 아이소 칸 하나, 투명 배경, 왼쪽 면 밝음·오른쪽 면 어두움 |
| 경로 | 기존 소품과 같은 폴더(`scenes/combat/art/props/`). 파일 이름은 구현 담당이 정함 |

### 3-4. 개미지옥 바닥 (1순위)

[개미지옥](../design/characters/mage.md#개미지옥) 장판 칸입니다. 지금 장판(불·기름·독안개)은 색 덮개로 그리지만, 개미지옥은 기존 지형 재질처럼 전용 그림을 씁니다.

| 항목 | 내용 |
|---|---|
| 모습 | 안쪽으로 빨려 드는 고운 모래 소용돌이. 황토 길(`path`)과 구분되는 밝은 모래색 |
| 규격 | 기존 지형 재질 프롬프트처럼 이음매 없는 정사각 재질 견본, 논리 32×32 |
| 그리는 방식 | 장판으로 칸 위에 겹쳐 그림. 겹치는 방식은 구현 담당이 정함 |

### 3-5. 코드로 찍는 연출

기존 이펙트처럼 표준 라이브러리 Python으로 직접 찍습니다([스킬 효과](../design/pixel-art.md#스킬-효과-634)).

- 쐐기돌 투사체(곡사로 날아가는 작은 돌)
- 갈라진 대지가 열리고 닫히는 순간(2026-12-26에 스킬과 함께 없앰)

### 3-6. 유닛 납품 규격 요약

규격은 [유닛 이미지 납품 규격](../design/pixel-art.md#유닛-이미지-납품-규격)을 그대로 따릅니다.

| 항목 | 값 |
|---|---|
| unit_id | `mage`. 돌멩이 요정은 구현 담당이 정함(가칭) |
| 캔버스 | 64×64px, RGBA8, 투명 배경, 모든 프레임 같은 크기 |
| 발밑 피벗 | (32,56). 모든 프레임에서 고정 |
| 상태·방향 | `idle`·`move`·`attack` × `left`·`right`. `right`만 그리고 `left`는 `right`를 캔버스째 좌우 반전한 원본 PNG로 납품함([#1015](https://github.com/minjunkim-labs/BGLike/issues/1015) 결정, [PR #1017](https://github.com/minjunkim-labs/BGLike/pull/1017) 뒤 기본, [좌우 반전](../design/pixel-art.md#좌우-반전)). 엔진의 `flip_h`는 쓰지 않음 |
| 시트 | 4열×3행. 열은 right000/right001/left000/left001 |
| 경로 | `scenes/combat/art/units/<unit_id>/<state>/<direction>/000.png` |

---

## 4. 만들지 않을 것

- 스킬·패시브 아이콘: [#1022](https://github.com/minjunkim-labs/BGLike/issues/1022)에서 코드로 찍어 만들었다([도트 제작 기준](../design/pixel-art.md#스킬-아이콘)). 돌멩이 요정 아이콘은 [#955](https://github.com/minjunkim-labs/BGLike/issues/955)에서 만든다
- 피격·쓰러짐·상태 이상 전용 프레임(기존 효과 표시를 그대로 씀)
- 초상화·일러스트
- 최종 이름과 세계관 반영(M7 뒤 필요하면 새 요청)
- 기존 유닛·지형·UI 다시 그리기(아트·UI/UX 개편 Issue)

---

## 5. 위험

| 위험 | 대응 |
|---|---|
| 다른 모델로 그려 기존 9종과 화풍이 다름 | 전사·궁수 시트를 참고 이미지로 넣고, 시안을 전투 화면에서 나란히 놓고 고름 |
| 작은 체구가 64×64 안에서 다른 직업과 크기 차이가 안 보임 | 전사·궁수의 기존 이미지와 나란히 놓고 시안을 확인 |
| 흙색 바탕이 지형·상자·바위와 섞여 안 보임 | 유닛 외곽선 처리([#349](https://github.com/minjunkim-labs/BGLike/issues/349))가 있으나 시안을 전투 지형 위에서 확인 |
| 바위벽이 기존 바위와 헷갈림 | 각진 사각 기둥과 바닥의 갈라진 흙으로 구분하고, 두 그림을 나란히 놓고 확인 |
| 생성 도구의 조건 | 생성 도구의 이용 조건을 확인하고 [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md)에 적음. 규칙은 [COPYRIGHT](../../COPYRIGHT.md)의 외부 기여와 자산 |
| 아트 개편 때 화풍이 바뀜 | 같은 파이프라인으로 다시 뽑음. 생성 기록을 남기는 이유 |

---

## 6. 일정 메모

전달은 2026-12-08입니다(일정표의 12/14를 앞당김). 수령 확인은 12/21입니다. 12/21까지 못 받으면 임시 그림으로 조합 선택과 전투를 먼저 확인합니다(임시 그림은 이 지시서의 납품물이 아닙니다).

---

## 7. 기획 검수 기준

받은 그림을 기획 담당이 직접 확인합니다. 체크박스는 사람의 직접 검수용입니다.

- [ ] 마법사 여섯 조합(idle·move·attack × left·right)이 모두 있고 경로와 파일명이 규격과 같다.
- [ ] 모든 유닛 PNG가 64×64 RGBA8 투명 배경이고 피벗 (32,56)이 프레임마다 흔들리지 않는다.
- [ ] 전투 화면에서 전사·궁수와 실루엣·색으로 구분된다. 체구가 가장 작게 읽힌다.
- [ ] 굴착 고글과 두꺼운 장갑, 흙색 바탕과 포인트 한 색이 보인다. attack이 돌을 위로 던지는 동작으로 읽힌다.
- [ ] 바위벽이 기존 바위와, 개미지옥이 황토 길·기존 장판과 구분된다.
- [ ] (2순위) 돌멩이 요정 여섯 조합이 있고 마법사보다 작게 읽힌다.
- [ ] 특정 작품의 인물·설정을 닮지 않았다.
- [ ] 생성 기록(`unit_generation.json`, `world_generation.json`)과 [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md)에 도구·날짜·워터마크 사실이 있다.

---

## 8. 영향받는 Issue와 문서

| 대상 | 영향 |
|---|---|
| [#705](https://github.com/minjunkim-labs/BGLike/issues/705) | 마법사 컨셉과 도트의 상위 Issue |
| [마법사](../design/characters/mage.md) | 외형 메모의 근거. 외형이 정해지면 시트를 고침 |
| [#705](https://github.com/minjunkim-labs/BGLike/issues/705), [#955](https://github.com/minjunkim-labs/BGLike/issues/955) | 바위벽·개미지옥·돌멩이 요정을 이 그림으로 연결 |
| [유닛 이미지 납품 규격](../design/pixel-art.md#유닛-이미지-납품-규격) | `unit_id` 표에 `mage`와 돌멩이 요정 행 추가(수령 시) |
| [THIRD_PARTY_NOTICES](../../THIRD_PARTY_NOTICES.md) | 생성 도구와 기록 |
