# 코드·테스트 지도

`scenes/`의 주요 스크립트와 `tests/`의 회귀·QA 스크립트를 기능별로 묶은 빠른 길잡이입니다. 전체 문서 색인은 [docs/README.md](../README.md)에 있습니다.

## `scenes/` 모듈 구조

| 경로 | 클래스 | 맡은 일 |
| --- | --- | --- |
| `scenes/title.gd` | `TitleScreen` | 타이틀 화면, 새 게임·이어하기·테스트 진입 |
| `scenes/title_backdrop.gd` | `TitleBackdrop` | 타이틀 모닥불 장면 조합과 움직임 |
| `scenes/party_select.gd` | `PartySelect` | 새 게임·테스트 진입의 캐릭터 2명 선택 화면(새 게임은 직업 3명 이상일 때만, #704) |
| `scenes/pause_menu.gd` | `PauseMenu` | 전투·거점·정비 중 Esc·Start 일시정지 메뉴 |
| `scenes/settings.gd` | `SettingsScreen` | 음량·창 모드·화면 맞춤 설정 UI |
| `scenes/help.gd` | `HelpScreen` | 주제별 6탭 도움말 화면의 틀과 입력 |
| `scenes/help_pages.gd`, `help_picture.gd`, `help_skills.gd` | `HelpPages`, `HelpPicture`, `HelpSkills` | 도움말의 규칙 탭, 작은 전투 장면 그림, 스킬 탭 |
| `scenes/hub/shell_club_rules.gd` | `ShellClubRules` | 조개 수집 동아리의 규칙과 방문 저장 |
| `scenes/hub/shell_club_screen.gd` | `ShellClubScreen` | 조개 수집 동아리 화면 |
| `scenes/hub/shell_board.gd` | `ShellBoard` | 조개를 올리는 판(자리 고르기, 올린 조개와 결과 표시) |
| `scenes/ui/gold_amount.gd` | `GoldAmount` | 골드 아이콘과 수. 전투·거점·정비가 함께 씀 |
| `scenes/ui/dice_art.gd`, `die_face.gd` | `DiceArt`, `DieFace` | 면 수마다의 주사위 그림과 앞면의 눈, 화면에 놓는 주사위 하나 |
| `scenes/ui/screen_guide.gd` | `ScreenGuide` | 정비와 거점 화면을 처음 열 때 누를 곳을 하나씩 짚는 안내 |
| `scenes/ui/ui_type.gd` | `UiType` | 글의 종류마다 정한 라벨과 키·마우스 그림. 글자 모양은 공용 테마에 있다 |
| `scenes/audio/game_music.gd` | `GameMusic` | 화면별 배경음 재생·전환 유지 |
| `scenes/audio/sound_variants.gd` | `SoundVariants` | 효과음 갈래 묶음·피치 흔들기 |
| `scenes/ui/ui_sounds.gd` | (Autoload `UiSounds`) | 버튼 클릭·취소·사용 불가·골드 UI 소리 |
| `scenes/ui/pointer_input.gd` | (Autoload `PointerInput`) | 트랙패드 제스처·휠 값을 창 입력에서 한 번 고침 |
| `scenes/save/game_save.gd` | `GameSave` | 단일 슬롯 자동 저장(`BGLS`, `FORMAT_VERSION`) |
| `scenes/save/game_settings.gd` | `GameSettings` | `user://settings.cfg` 설정 저장·복원 |
| `scenes/combat/battle.gd` | (장면 루트) | 전투 화면·3막 루프·연출/입력 연결 |
| `scenes/combat/actions.gd` | `CombatActions` | 동작 실행·자원 소비·반응 대기 |
| `scenes/combat/action_rules.gd` | `CombatActionRules` | 스킬·공용 동작 비용·제한·설명 정의 |
| `scenes/combat/turns.gd` | `CombatTurns` | 라운드 이니셔티브·턴 묶음 |
| `scenes/combat/grid.gd` | `CombatGrid` | 사각 높이 격자·경로 탐색·사거리·이동 비용 |
| `scenes/combat/map.gd` | `CombatMap` | 바닥 높이 타일·마름모 좌표 변환 |
| `scenes/combat/backdrop.gd` | `CombatBackdrop` | 맵 바깥 풍경 그림(판정 없음) |
| `scenes/combat/cover.gd` | `CombatCover` | 3차원 중심 선분 전엄폐 판정 |
| `scenes/combat/checks.gd` | `CombatChecks` | 명중·내성·유리/불리·절대면 판정 |
| `scenes/combat/dice.gd` | `CombatDice` | 주사위 RNG seam |
| `scenes/combat/move_undo.gd` | `CombatMoveUndo` | 주사위를 굴리기 전의 이동 취소. 이동 앞뒤 상태를 견주어 되돌린다 |
| `scenes/combat/dice_roll.gd` | `CombatDiceRoll` | 머리 위 굴림 연출 데이터 |
| `scenes/combat/dice_roll_view.gd` | `CombatDiceRollView` | 머리 위 주사위 굴림 UI·연출 |
| `scenes/combat/dice_group_tray.gd` | `CombatDiceGroupTray` | 여러 명이 함께 하는 내성굴림을 한 창에 그림 |
| `scenes/combat/grounds.gd` | `CombatGrounds` | 불·독안개·기름·개미지옥·모래폭풍 장판과 물병의 물 칸, 점화·나무 불탐·저장 검증 |
| `scenes/combat/ground_art.gd` | `CombatGroundArt` | 불·독안개·기름 장판, 개미지옥 구덩이와 모래폭풍의 바닥 그림. 규칙은 다루지 않음 |
| `scenes/combat/props.gd` | `CombatProps` | 나무 상자·바위·바위벽 생성·공격·바위 굴리기·바위벽 개수 제한 |
| `scenes/combat/resolution.gd` | `CombatResolution` | 피해·회복·착지·전투 불능·내성굴림 해결 커널 |
| `scenes/combat/status_clock.gd` | `CombatStatusClock` | 상태 이상·잔류 효과·시계 슬롯 생명주기·상태 투영 |
| `scenes/combat/floor_loot.gd` | `CombatFloorLoot` | 상자 드랍 바닥 아이템·줍기 |
| `scenes/combat/loot.gd` | `CombatLoot` | `item_data.json` 드랍·장착·물약·공용 12칸 가방, 골드·재련석, 장비의 강화 수치 |
| `scenes/combat/enhance_badge.gd` | `CombatEnhanceBadge` | 재련한 장비의 칸 오른쪽 아래에 붙는 금색 반짝임 |
| `scenes/combat/preparation.gd` | `CombatPreparation` | 승리 뒤 보상·정비 화면 UI. 테스트 진입은 첫 전투 전에도 엶 |
| `scenes/combat/preparation_detail.gd` | `CombatPreparationDetail` | 정비의 아래 칸. 고른 아이템, 능력치, 스킬의 설명과 버튼 |
| `scenes/combat/growth.gd` | `CombatGrowth` | 캐릭터의 성장: 주사위 강화, 배운 스킬, 남은 포인트와 그 저장 |
| `scenes/combat/skill_trees/*.gd` | `CombatSkillTree`와 직업별 트리 | 스킬의 순서, 강화 효과의 글, 준비 중인 스킬. 직업마다 파일 하나 |
| `scenes/combat/skill_tree_view.gd` | `CombatSkillTreeView` | 정비의 스킬 트리 그림과 칸 |
| `scenes/combat/preparation_state.gd` | `CombatPreparationState` | 보상·정비 도메인 상태·아이템 이동/폐기 |
| `scenes/combat/item_cell.gd`, `item_comparison.gd` | `ItemCell`, `ItemComparison` | 아이템 칸과 그 설명 글, 수치표와 지금 장비의 비교(▲▼). 정비와 거점이 함께 씀 |
| `scenes/combat/selection.gd` | `CombatSelection` | 2클릭 선택·취소·확정·미리보기 스냅샷 |
| `scenes/combat/presentation.gd` | `CombatPresentation` | `PRESENTATION_SPEED`·SFX/VFX 라우팅·팝업 배치 |
| `scenes/combat/popup.gd` | `CombatPopup` | 결과 팝업의 도트 숫자·글자와 움직임 |
| `scenes/combat/hit_effects.gd` | `CombatHitEffects` | 타격 섬광·히트스톱·빗나감 잔상·상태 효과 |
| `scenes/combat/combat_sounds.gd` | `CombatSounds` | 전투 사건별 SFX 재생·4배속 간격 억제 |
| `scenes/combat/turn_hud.gd` | `CombatTurnHud` | 전투 HUD·스킬 바·초상·상태 호버 |
| `scenes/combat/concentration_panel.gd` | `CombatConcentrationPanel` | 마법사 턴에 유닛 카드 아래에 뜨는 집중 칸. 남은 턴, 끝내기, 개미지옥 늘리기. 집중이 끝나는 행동을 묻는 창은 `turn_hud.gd` |
| `scenes/combat/aim_view.gd` | `CombatAimView` | 겨눈 유닛 머리 위의 겹화살표와, 막힐 때의 점줄과 ×. 아군과 적이 함께 씀 |
| `scenes/combat/aim_tag.gd` | `CombatAimTag` | 겨눈 적 옆의 명중률과 유리·불리의 까닭(F로 계산), 쉰 유닛 위의 까닭 |
| `scenes/combat/threat_counts.gd` | `CombatThreatCounts` | T를 켜거나 적에 머물 때 갈 수 있는 칸 가운데 맞을 수 있는 칸 |
| `scenes/combat/run_track.gd` | `CombatRunTrack` | 막 이름과 스테이지 칸(깬 곳·지금·보스). 전투 HUD와 정비, 막 시작 카드가 함께 씀 |
| `scenes/combat/act_card.gd` | `CombatActCard` | 막이 시작될 때 잠깐 뜨는 막 이름과 스테이지 칸 |
| `scenes/combat/tutorial.gd` | `CombatTutorial` | 첫 전투 다섯 단계 안내와 한 줄 안내의 진행·대상 찾기 |
| `scenes/combat/tutorial_content.gd` | `TutorialContent` | 튜토리얼과 화면 안내의 문구·순서·조건 값(기획이 고치는 곳) |
| `scenes/combat/tutorial_overlay.gd` | `TutorialOverlay` | 튜토리얼 막·밝은 구멍·안내 창·남은 행동 칸·`건너뛰기` |
| `scenes/combat/turn_order_scroll.gd` | (컨테이너) | 턴 순서 스크롤 영역 입력 필터 |
| `scenes/combat/hover_tooltip.gd` | `HoverTooltip` | 0.5초 지연 마우스·포커스 호버 설명. 스킬이면 짧은 설명을 띄우고 `F`로 고정한다 |
| `scenes/combat/pinned_card.gd` | `CombatPinnedCard` | 고정한 스킬 설명과 그 옆에 뜨는 용어 뜻 |
| `scenes/combat/action_note.gd`, `action_note_view.gd` | `CombatActionNote`, `CombatActionNoteView` | 동작을 고른 동안의 안내(이름·수치·경고·누를 것)와 그 칸 |
| `scenes/combat/log_style.gd` | `CombatLogStyle` | 전투 기록 한 줄의 색과 굵기, 굴림식 접기 |
| `scenes/combat/skill_card.gd` | `CombatSkillCard` | 스킬 설명 창(짧은 설명·자세한 설명) |
| `scenes/combat/skill_guide.gd` | `CombatSkillGuide` | 스킬 설명 창의 핵심 효과·수치·효과 모양·용어 풀이 |
| `scenes/combat/skill_motion.gd` | `CombatSkillMotion` | 스킬 설명 창의 움직이는 그림(밀기·끌기·소환·휩쓸기) |
| `scenes/combat/camera.gd` | `CombatCamera` | 확대/축소·이동·C 복귀·행동 유닛과 상대편 담기 카메라 |
| `scenes/combat/edge_marks.gd` | `CombatEdgeMarks` | 화면 밖·HUD 뒤의 적을 가장자리에 알리는 표시 |
| `scenes/combat/unit.gd` | `CombatUnit` | 유닛 종류·능력치·자원·상태·도트 애니메이션 |
| `scenes/combat/unit_definitions.gd` | `CombatUnitDefinitions` | 아군 직업·몬스터 고정 수치·동작 |
| `scenes/combat/enemy_ai.gd` | `CombatEnemyAi` | 적 행동 우선순위·전술 선택 |
| `scenes/combat/act_progress.gd` | `CombatActProgress` | 3막 스테이지 진행·회복·졸업, 스테이지 골드, 나온 거점 시설 |
| `scenes/combat/stage.gd` | `CombatStage` | 스테이지 지형·장식·시작 배치 리소스 |
| `scenes/combat/snapshot.gd` | `CombatSnapshot` | 전투·정비·거점 자동 저장 직렬화·복원 검증 |
| `scenes/hub/hub_facilities.gd` | `HubFacilities` | 거점 시설 목록과 뽑기. 만드는 중인 시설은 `open`이 거짓 |
| `scenes/hub/hub_rules.gd`, `hub_screen.gd` | `HubRules`, `HubScreen` | 시설 한 곳의 방문 규칙·저장과 공용 화면 틀. 시설마다 이어받음 |
| `scenes/hub/hub_die.gd` | `HubDie` | 거점에서 굴리는 주사위 하나 |
| `scenes/hub/shop_rules.gd`, `shop_screen.gd` | `ShopRules`, `ShopScreen` | 상점의 진열·가격·흥정·판매와 그 화면 |
| `scenes/hub/forge_rules.gd` | `ForgeRules` | 재련소의 비용·굴림·고르기·분해 규칙과 저장 |
| `scenes/hub/forge_screen.gd`, `forge_marks.gd` | `ForgeScreen`, `ForgeMarks` | 재련소 화면과 결과 확률 띠·강화 칸 그림 |

## `tests/` 검사 스크립트

`*_test.gd` 50개는 [scripts/check_godot.sh](../../scripts/check_godot.sh)에 등록되어 `make godot-check`와 CI `smoke`에서 실행됩니다. 단일 실행은 `bash scripts/check_godot.sh tests/<파일>.gd`를 씁니다.

| 영역 | 스크립트 |
| --- | --- |
| 전투 동작·스킬·장판 | `combat_actions_test.gd`, `combat_checks_test.gd`, `combat_undo_test.gd`(이동 취소), `combat_warrior_test.gd`, `combat_warrior_upgrades_test.gd`(강화와 절대성공 보너스), `combat_unique_warrior_test.gd`, `combat_unique_mage_test.gd`, `combat_archer_test.gd`, `combat_mage_test.gd`, `combat_oil_test.gd`, `combat_group_rolls_test.gd`(기본 공격의 절대성공, 함께 하는 내성굴림) |
| AI·몬스터·엄폐·턴 | `combat_ai_test.gd`, `combat_monster_stats_test.gd`, `combat_cover_test.gd`, `combat_turns_test.gd`, `combat_selection_test.gd` |
| 연출·HUD·사운드·캡처 | `combat_feedback_test.gd`, `combat_hud_test.gd`(유닛 정보·스킬 칸·기록·배치·결과)와 `combat_hud_guidance_test.gd`(설명 창·안내 문구)·`combat_hud_input_test.gd`(마우스·키보드 입력)·`combat_hud_portrait_test.gd`(턴 순서 초상)·`combat_hud_camera_test.gd`(카메라)·`combat_hud_map_test.gd`(지형·칸 표시)·`combat_hud_presentation_test.gd`(이동·공격·반응 연출), `combat_tutorial_test.gd`, `combat_dice_roll_test.gd`, `combat_sound_test.gd`, `combat_capture_test.gd` |
| 진행·정비·저장·타이틀 | `combat_progression_test.gd`, `combat_loot_test.gd`, `combat_unique_shared_test.gd`, `combat_staging_test.gd`, `combat_save_test.gd`, `combat_preparation_save_test.gd`, `combat_growth_test.gd`(주사위 강화와 스킬 포인트), `combat_growth_screen_test.gd`(정비 화면의 성장), `combat_snapshot_test.gd`, `hub_test.gd`(거점과 상점), `screen_guide_test.gd`(정비와 거점을 처음 열 때의 안내), `shell_club_test.gd`·`shell_club_screen_test.gd`·`shell_club_battle_test.gd`(조개 수집 동아리), `forge_test.gd`(재련소), `save_test.gd`, `continue_test.gd` |
| 화면·메뉴·테마·배경음 | `title_test.gd`, `help_test.gd`(도움말의 글과 숫자를 실제 규칙과 대조), `pause_test.gd`, `ui_theme_test.gd`, `readability_test.gd`, `skill_card_test.gd`, `music_test.gd` |

## `tests/` 수동 QA·보조 스크립트

`*_qa.gd` 10개는 [manual_qa.py](../../scripts/manual_qa.py)(또는 `qa_movement.py`)로 실행하는 Compatibility 렌더러 확인 사례이며, `make godot-check` 전체 실행에서는 `--check-only` 문법 검사 대상에 포함됩니다. `frame_time_qa.gd`만은 사례가 아니라 헤드리스로 직접 실행하는 측정 명령입니다.

| 파일 | 역할 |
| --- | --- |
| `layout_qa.gd` | 14×14 1-1 초기·호버 배치 픽셀 측정 |
| `terrain_qa.gd` | 9개 스테이지 지형·상자·바위 캡처 |
| `preparation_qa.gd` | 보상·정비·가방 부족·버리기 캡처 |
| `presentation_qa.gd`, `soak_qa.gd` | macOS 입력 전환·장기 AI 관찰 |
| `combat_ui_qa.gd`, `fog_spider_qa.gd`, `overload_burn_qa.gd` | UI·독안개 거미·과부하 화상 수동 사례 |
| `movement_qa.gd` | PCK 이동 후조건 검증(`qa_movement.py`) |
| `frame_time_qa.gd` | 전투 프레임 시간 측정(#836·#840). `godot --headless --language ko --path . --script res://tests/frame_time_qa.gd -- --stage=0 [--scenario=move\|enemy\|fast\|hover\|effects] [--large] [--threat] [--actor=<n>]` |
| `scripted_dice.gd`, `monster_baseline.gd`, `capture_observer.gd`, `large_map_battle.gd` | 테스트용 주사위·튜닝 전 기준 수치·뷰포트 캡처·28×20 큰 맵 진입점 |
| `combat_hud_base.gd` | `combat_hud_test.gd`와 `combat_hud_*_test.gd`가 이어받는 바탕. 전투 장면 열기·닫기와 입력 도우미. 새 HUD 검사는 주제가 맞는 파일의 `_run_tests()`에 더한다 |
| `hub_items.gd` | 거점 화면의 넘침 검사가 함께 쓰는 수치가 가장 긴 아이템. 새 거점 화면의 검사도 이것을 쓴다 |
