# ASSET_MAP: 게임 상황별 pixelfx 에셋

기준 커밋: pixelfx `a841596` (2026-10-31). `tools/pixelfx`는 gitignore 대상이므로 이 커밋에 고정해서 재현한다.

확인 표시: ✅ contact sheet 또는 act strip을 직접 확인함 / ⬜ 메타데이터만 확인함, 사용하는 Phase에서 렌더링을 보고 확정.

## 먼저 알아야 할 사실 (실제 렌더링으로 확인)

1. **주인공은 회색 마네킹이다.** 24x38 캐릭터는 `DUMMY_PAL`을 쓴다. `HERO_PAL`은 12x19 소형 캐릭터 전용이라 이번 앱에 쓸 수 없다.
2. **색 변경은 저장소 수정 없이 가능하다.** `node --import`로 `DUMMY_PAL`을 렌더 전에 덮어쓰는 방식을 시험했고 동작한다. 아래 "주인공 외형" 참고. 잔상(`ghost`)은 회색으로 남는데, 이번 시험에서 거슬릴 정도는 아니었다.
3. **act 시트에는 hit-stop이 프레임으로 구워져 있다.** 주인공 시트를 앱에서 또 멈추면 정지가 2배가 된다. 앱에서 멈출 대상은 몬스터뿐이다.
4. **act 시트 JSON의 `meta.image`는 실제 파일명과 다르다.** (`sword-slash.png` vs `melee-sword-slash.sheet.png`) 앱은 이 값을 믿지 말고 내보낼 때 이름을 통일한다.
5. **동적 숫자는 시트로 만들 수 없다.** `ui/damage-number`의 숫자는 구워져 있다. 데미지 숫자는 명세대로 Flutter 텍스트로 그리고, 타격 불꽃만 시트를 쓴다.
6. **시트 안 글자는 ASCII 영어다.** "LEVEL UP!" 등 연출 문구는 영어로 유지한다. 한글 UI는 앱 폰트로 표시한다.
7. **몬스터에는 공격 동작이 없다.** `critters`는 대기 루프뿐이다. 몬스터 공격은 Flutter의 돌진(`AnimatedSlide`) + 주인공 쪽 타격 이펙트로 만든다.
8. **`act`의 표적은 짚 인형이다.** 반드시 `--no-target`으로 내보낸다. 표적 거리는 `sword-slash` 58px, `heavy-cleave` 66px이다.
9. **`gallery/fonts`의 Patch Pixel 폰트는 MIT가 아니다.** 앱에 포함하지 않는다.

## 전투 무대 규격

- 가상 무대: 폭 180px, 높이 150px, 바닥선 y=124.
- 주인공 발 x=46, 몬스터 기준 x=108 (주인공 + 62px, 두 공격의 표적 거리 사이). 검을 뒤로 뺄 때 왼쪽이 잘리지 않도록 46으로 조정함.
- 확대: `floor(화면 물리 픽셀 폭 / 180)` 정수배, `FilterQuality.none`.
- 무대는 항상 어두운 배경. 시트의 글로우는 어두운 바탕에서만 제대로 보인다.
- 큰 이펙트(`heavy-cleave` 220x128)는 무대 밖으로 나가는 먼지를 잘라낸다.

## 주인공 (act 시트)

> 2026-11-07부터 주인공 몸은 `assets/heroes` 스프라이트를 쓴다. 아래 표의 효과만 몸 없이 `fx_*`로 내보낸다. 스프라이트 원본은 `fx_src/heroes_source.webp`, 추출은 `scripts/extract_heroes.cjs`, 프레임 생성은 `scripts/animate_heroes.cjs`다.

| 상황 | 소스 | 프레임 | 크기 | 비고 | 확인 |
|---|---|---|---|---|---|
| 대기 | **신규** `hero/idle` | 루프 | 미정 | 검을 든 호흡 루프. 공격 첫 포즈와 맞춤 | - |
| 공격 | `melee/sword-slash` | 49 | 150x116 | 약 1.6초 | ✅ |
| 강타 (v4 전 강공격) | `melee/heavy-cleave` | 78 | 220x128 | 약 2.6초. 대검으로 바뀌는 점은 감수 | ✅ |
| 방어 | `impacts/shield-block` | 34 | 148x104 | 몬스터 타격 시 재생 | ✅ |
| 포션 | `holy/heal` | 58 | 80x104 | | ✅ |
| 레벨업 | `ui/level-up` | 109 | 188x150 | 결과 화면에서 재생. 외형별 act 시트 | ✅ |
| 패배 | `spawn/shatter-death` | 100 | 172x96 | 얼음 연출 | ✅ |

### v4 기술과 영웅 동작 (2026-11-24)

영웅 동작은 `scripts/animate_heroes.cjs`가 스프라이트를 망토·두 다리·몸·무기 팔·무기로 잘라 그린다. 몸은 엉덩이, 팔은 어깨, 무기는 손을 축으로 돌고, 돌린 부위는 8배 Scale2x 사본에서 읽는다(RotSprite). 시트는 `hero_<외형>_<동작>`이고 동작은 `idle attack guard hurt heal death`와 기술 id 6개다. 공격·기술 시트의 JSON `act.hits[0].t`가 타격(원거리는 발사) 시각이고, 전투는 효과의 타격이 이 시각에 오도록 효과를 늦게 시작한다. 효과는 `scripts/export_fx.sh`의 `skill` 줄로 몸 없이 내보낸다.

| 기술 | 효과 시트 | 소스 | 비고 |
|---|---|---|---|
| 기사 기본 공격 | `fx_sword-slash` | `melee/sword-slash` | 기존 |
| 강타 | `fx_heavy-cleave` | `melee/heavy-cleave` | 기존 |
| 방패 올리기 | `fx_shield-block` | `impacts/shield-block` | 기존 |
| 회전 베기 | `fx_spin-slash` | `melee/spin-slash` | 20fps |
| 출혈 베기 | `fx_blood-slash` | `melee/sword-slash` | `PAL.blood` |
| 대지 가르기 | `fx_quake` | `hero/quake-short` → `nature/quake` | 1초에서 사라짐, 12fps, 몬스터 쪽으로 31px, 타격 0.45초 |
| 수호의 일격 | `fx_thrust` | `melee/thrust` | |
| 마법사 기본 공격 | `fx_fire-bolt` | `hero/fire-bolt` | 기존 |
| 화염구 | `fx_fire-blast` | `hero/fire-blast` | 신규. 충전이 길고 불덩이 2배, 20fps |
| 마나 방벽 | `fx_mana-shield` | `impacts/shield-block` | `PAL.arcane`, 20fps |
| 번개 | `fx_thunder-bolt` | `hero/thunder-bolt` | 기존 |
| 화상 | `fx_fire-ring` | `hero/fire-ring-short` → `fire/fire-ring` | 1초에서 사라짐, 12fps, 타격 0.6초 |
| 치유의 빛 | `fx_smite` | `hero/smite-short` → `holy/smite` | 1초에서 사라짐, 12fps, 몬스터 위(62px), 타격 0.7초 |
| 유성 | `fx_meteor` | `hero/meteor-short` → `fire/meteor` | 1.15초에서 사라짐, 12fps, 몬스터 위(62px), 타격 0.8초 |
| 궁수 기본 공격 | `fx_bow-shot` | `hero/bow-shot` | 기존 |
| 조준 사격 | `fx_aimed-shot` | `hero/aimed-shot` | 신규. 화살 끝 냉광, 흰 궤적, 20fps |
| 회피 자세 | `fx_heavy-landing` | `impacts/heavy-landing` | 착지 먼지, 20fps |
| 관통 화살 | `fx_bow-power` | `hero/bow-power` | 기존 |
| 독화살 | `fx_poison-arrow` | `hero/poison-arrow` | 신규. 초록 화살 |
| 연사 | `fx_arrow-volley` | `hero/arrow-volley` | 신규. 화살 3발, 마지막이 타격 |
| 바람의 화살 | `fx_wind-arrow` | `hero/wind-arrow` | 신규. 초록빛 충전과 궤적, 20fps |

- 새 효과 시트 14개는 합쳐 1.43MB다. 연기 꼬리가 긴 효과 4개는 `fx_src/hero/_trim.js`로 앞부분만 쓰고 0.3초 동안 사라지게 했다.
- `-short` 효과와 신규 효과는 `node tools/check.mjs` 통과. 남은 경고는 `wind-arrow`의 "손이 4px 모자람"(기존 `bow-power`와 같은 기본 캐릭터 자세, 게임에서는 그리지 않음)과 `smite-short`의 빛 번짐이다.

### 주인공 외형

```js
// scripts/hero_pal.mjs : node --import 로 렌더 전에 적재
import { pathToFileURL } from "node:url";
const { DUMMY_PAL } = await import(pathToFileURL(process.cwd() + "/src/core/actor.js").href);
Object.assign(DUMMY_PAL, JSON.parse(process.env.HERO_PAL));
```

- 키: `A B C D E F G J`(밝음에서 어두움), `k`(외곽선), `m`(표식).
- 직업 3종 × 주인공 시트 7종 = 시트 21장. 마법사와 궁수의 대기·공격·강공격은 `fx_src/hero`에 신규 제작했고, 방어·포션·패배·레벨업은 무기가 없어 색만 바꾼다. 시험한 청록색은 `A #7fd8e8 B #3fa7c9 C #2a7aa3 D #1f5580 E #2a6a90 F #1b4468 G #16304d J #10233a m #ffd25a`.
- 장비는 스프라이트에 반영하지 않고 스탯만 반영한다.

## 몬스터 (루프 시트, 왼쪽을 보도록 `flip`)

| 월드 | 몬스터 | 소스 | 크기 | 메모 | 확인 |
|---|---|---|---|---|---|
| 1 초원 | 슬라임 | `critters/slime` | 112x88 | 가장 읽기 좋음 | ✅ |
| 1 초원 | 개구리 | `critters/frog` | 112x88 | | ✅ |
| 1 초원 | 뱀 | `critters/snake` | 136x56 | 얇아서 존재감이 약함 | ✅ |
| 2 동굴 | 박쥐 | `critters/bat` | 112x80 | 프레임 안에서 움직임 | ✅ |
| 2 동굴 | 눈알 | `critters/eyeball` | 96x108 | | ✅ |
| 2 동굴 | 도깨비불 | `critters/wisp` | 128x104 | | ✅ |
| 3 폐허 | 유령 | `critters/ghost` | 96x100 | | ✅ |
| 3 폐허 | 불타는 해골 | `critters/flying-skull` | 96x132 | 존재감이 가장 강함 | ✅ |
| 3 폐허 | 해파리 | `critters/jellyfish` | 96x120 | 수중 느낌이라 교체 가능 | ✅ |

월드 2·3의 이름은 기획서에 없어서 "동굴", "폐허"는 제안값이다. 필요하면 팔레트 변형을 추가한다.

**월드 보스 3종은 `fx_src/critters/boss-slime`, `boss-golem`, `boss-wraith`로 제작했다.** 보스는 뒤집지 않고 그대로 그린다. D-day 보스는 `fx_src/critters/boss-dday`로 제작했다.

## 전투 이펙트 (주인공/몬스터 위에 겹침)

| 상황 | 소스 | 비고 | 확인 |
|---|---|---|---|
| 일반 공격 피격 | `impacts/hit-spark` | | ✅ |
| 강공격 피격 | `impacts/crit-hit` | 216x136 | ✅ |
| 몬스터 등장 | `spawn/poof` | | ⬜ |
| 몬스터 처치 | `spawn/poof` | | ✅ |
| 데미지 숫자 | Flutter 텍스트 | 명세의 `Stack` + `AnimatedOpacity` | ✅ |

## 결과·보상 연출

| 상황 | 소스 | 옵션 | 확인 |
|---|---|---|---|
| 퀘스트 클리어 | `ui/quest-complete` | 기본 | ✅ |
| 전투 승리 | `ui/quest-complete` | `{"text":"VICTORY!"}` | ✅ |
| 전투 패배 | `ui/quest-complete` | `{"text":"DEFEAT"}` + 회색 `palette`, `ribbon` | ✅ |
| 축하 | `ui/confetti` | | ⬜ |
| 골드 획득 | `ui/coin-collect` | | ⬜ |
| 보물상자 | `pickups/chest-open` | 139프레임으로 시트가 큼 | ⬜ |
| 칭호 획득 | `ui/achievement` | `{"title":"TITLE","text":"UNLOCKED"}` | ⬜ |
| 골드/포션 아이콘 | `pickups/coin-spin`, `pickups/potion` | 루프 | ⬜ |

기획 초안의 "신규 `ui/victory`"는 `text` 옵션으로 해결되므로 만들지 않는다.

## 신규 제작 목록

| 항목 | 이유 | Phase |
|---|---|---|
| `hero/idle` | 대기 루프 없음 | 1 |
| 월드 배경 3종 (`scenes/meadow`, `cave`, `ruins`) | 타일셋 없음. 180x150 어두운 루프 | 5 |
| 월드 보스 3종 | 보스 체급 없음 | 5 |
| D-day 보스 (`critters/boss-dday`) | 특별 보스 필요 | 6 ✅ |

모두 `pixelfx:pixelfx` 절차를 따른다: 드래프트, contact sheet 확인, 최소 3회 수정, `node tools/check.mjs <id>` 통과.

## 앱 코드로 만드는 것

- 버튼, 패널, 탭, 아이콘, HP바, 월드맵 UI: Flutter 위젯으로 픽셀풍 구현. pixelfx에 없음.
- 한글: OFL 라이선스 픽셀 폰트(Galmuri 계열).
- 라이선스 표시: pixelfx `LICENSE`, `NOTICE.md`, 폰트 라이선스를 `LicenseRegistry`에 등록.

## 내보내기 규칙

```bash
node tools/render.mjs <id> --sheet                     # records/<id>/<name>.png, .json
node tools/act.mjs <id> --sheet --no-target            # records/act/<cat>-<name>.sheet.png, .json
HERO_PAL='{"A":"#7fd8e8",...}' node --import file:///<절대경로>/scripts/hero_pal.mjs tools/act.mjs <id> --sheet --no-target
```

- 결과는 `assets/fx/<이름>.png`, `.json`으로 복사한다. 쓰는 것만 포함한다.
- 전 과정을 `scripts/export_fx.sh`에 남긴다.
- 표본 시트는 60KB~390KB였다. 약 45장 기준 15MB 이내를 목표로 했고, Phase 6 끝 실측은 시트 43장에 12MB다.
- 프레임이 많은 시트는 화면 진입 시 불러오고 나갈 때 해제한다.
