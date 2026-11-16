# BUILD_PLAN: 스터디 퀘스트

참조 문서 우선순위: 이 계획의 결정 사항 > `docs/FEATURE_SPEC.md` > `docs/PRD.md`. 에셋은 `docs/ASSET_MAP.md`를 따른다.

## 현재 상태 (2026-11-16)

- Phase 0~6 완료 (v1). 2026-11-09 기획 변경으로 v2 전환을 시작했다. 차이표는 `docs/CHANGE_v2.md`, 단계는 아래 "v2" 절이다. `ACCEPTANCE.md`는 v1 기준이며 v2 5단계에서 갱신한다.
- v2 1~4단계 완료. 4단계는 아직 커밋 전이다. 남은 것은 5단계(정리)다.
- 패키지명은 `com.studyquest.app`.
- 원격은 `bagjunseo1011-arch/demogame`이고 `main`에는 Phase 1까지 올라가 있다. Phase 2, 3과 Firebase 연결은 로컬 커밋만 있다.
- `seed/questions.json`의 100문제는 초안이다. 정답과 해설은 사용자 검수 전이다.
- Firebase 프로젝트 `rpgstudy-e7b50`에 Android, iOS, Web 앱을 등록했다. 일반 빌드는 이 프로젝트로, `USE_EMULATOR=true` 빌드는 로컬 에뮬레이터(`demo-studyquest`)로 연결된다. Firestore(서울), 이메일 로그인, 보안 규칙, 초안 문제 100개가 실제 프로젝트에 적용되어 있다.
- 설치됨: Flutter, Dart, Node, git, Java, Android SDK. 없음: 전역 Firebase CLI, FlutterFire CLI. Firebase CLI는 `npx`로 실행한다(PowerShell에서는 `npx.cmd`).
- Android 에뮬레이터 이름은 `Medium_Phone_API_37.0`이다.
- 큐넷 키는 gitignore된 `dart_defines.json`에 있다.

## 로컬 실행

```bash
npx -y firebase-tools@latest emulators:start --project demo-studyquest
```

에뮬레이터를 켤 때마다 문제를 다시 적재한다. 처음 한 번은 `tools/seed`에서 `npm install`을 실행한다.

```bash
node tools/seed/seed.mjs
```

```bash
flutter build web --dart-define=USE_EMULATOR=true
```

```bash
npx -y http-server build/web -p 5173 -s -c-1
```

- 웹 디버그 서버(`flutter run -d web-server`)는 재접속 시 멈추는 일이 있어 릴리스 빌드로 확인한다.
- `USE_EMULATOR`로 빌드하면 웹에서 세션이 저장되지 않아 새로고침 시 로그아웃된다. 저장된 세션이 실제 Auth 서버를 호출하는 문제를 막기 위한 것이다.
- 에뮬레이터 데이터는 재시작하면 사라진다.
- 실제 프로젝트 실행: `flutter run --dart-define-from-file=dart_defines.json`. 규칙을 바꾸면 `npx -y firebase-tools@latest deploy --only firestore:rules`로 따로 배포한다.
- Android 확인: `flutter build apk --debug --dart-define=USE_EMULATOR=true --dart-define-from-file=dart_defines.json` 후 설치한다. 큐넷은 CORS 때문에 웹에서는 항상 실패 화면이 나온다.
- 에셋 재생성: `bash scripts/export_fx.sh`. 신규 이펙트 원본은 `fx_src/`에 둔다.
- 시드는 기본적으로 로컬 에뮬레이터로 간다. 실제 프로젝트에 넣을 때만 `GOOGLE_APPLICATION_CREDENTIALS`에 서비스 계정 키 경로를 지정한다. 시드는 문서를 덮어쓰기만 하고 지우지 않는다.

## 시작 전 사용자 준비물

| 항목 | 필요한 시점 |
|---|---|
| Android 에뮬레이터 또는 실기기 | Phase 2 이전, 권장 Phase 1 |
| 큐넷 API 키 (공공데이터포털) | Phase 2 |
| 시드용 서비스 계정 키 (커밋 금지) | Phase 3 |
| 문제 100개 초안 검수 | Phase 3 |
| Firebase AI Logic 활성화 | Phase 6 |

iOS 빌드는 Windows에서 검증할 수 없다. iOS는 코드만 호환되게 유지하고, 동작 확인은 범위에서 제외한다.

## 전 Phase 공통 규칙

- 수치는 `lib/core/game_rules.dart`에만 둔다. 값을 바꾸면 보고에 남긴다.
- 전투·보상 계산은 Flutter와 Firebase를 import하지 않는 순수 Dart로 작성하고 `Random`을 주입한다.
- API 키, 서비스 계정 키는 커밋하지 않는다. 키 파일은 gitignore한다.
- 사용자 승인 없이 Firebase 프로젝트 생성, 배포, push를 하지 않는다.
- 쓰이지 않는 추상화를 만들지 않는다. 새 패키지는 이유를 보고한다.

## 게임 규칙 기본값

| 항목 | 값 |
|---|---|
| 초기값 | level 1, exp 0, gold 0, energy 0, hp 100, atk 10, def 5, spd 5, statPoints 0 |
| 퀴즈 | 공격 시 난이도 1~2, 강공격 시 난이도 3 출제. 정답 10 EXP, 강공격 정답 20 EXP. 오답은 피해 0, 해설 2초 이상 |
| 날짜 | `DateTime.now().toUtc() + 9시간`, 문서 키 `yyyy-MM-dd` |
| 레벨업 | 필요 EXP = 레벨 × 100, 레벨당 statPoints 3. 포인트 1 = 체력 +10 / 공격 +2 / 방어 +2 / 민첩 +1 |
| 에너지 | 없음 (v2에서 제거) |
| 전투 | 공격 1.0배, 강공격 2.0배(쿨타임 3턴, 오답이어도 시작), 포션 전투당 1회·최대 HP 30% |
| 공식 | 데미지 `max(1, ATK×배율 − DEF×0.5) × 0.9~1.1` 반올림 |
| 회피 | `clamp((내 SPD − 적 SPD) × 2%, 0, 30%)` |
| 턴 | 속도 동률이면 플레이어 선공, 방어 시 받는 피해 50% |
| 몬스터 | 3턴마다 강공격 1.5배 |
| 보너스 | 과목 누적 정답 20개당 해당 스탯 +1(상한 +10), 출석(하루 첫 승리) 7일마다 SPD +1 |
| 복습 | 전투 출제에서 미해결 오답(resolved=false)을 먼저, 맞히면 resolved=true |
| 시험 | 여러 개면 가장 임박한 시험 기준, 토익 일정은 직접 입력 |
| 스테이지 | 이전 스테이지 클리어 시 해금, 월드 보스는 6번째 |
| 로그인 | 이메일/비밀번호 |
| 구독 | 결제 없음, `isPremium` 플래그와 안내 화면 |

## 애니메이션 재생 결정 (Phase 0에서 변경됨)

- 주인공 act 시트에는 freeze가 포함되어 있다. 재생기에서 시트를 멈추지 않는다.
- 타격 프레임 = `round((act.windup + hits[0].t) × fps)`.
- 그 프레임에 몬스터를 `hits[0].freeze`초 멈추고, 끝나면 `push` 값만큼 밀어낸 뒤 복귀시킨다. 데미지 숫자와 HP 감소도 이 시점에 시작한다.
- 화면 흔들림은 `hits[0].shake`, `amp`를 사용한다.
- 시트 재생 속도는 상수 하나로 둔다. 강공격이 2.6초라 체감이 길면 여기서 조정한다.
- lottie는 사용하지 않는다.

---

## Phase 1: 기반과 수직 슬라이스

**의존:** 없음. **모델:** 재생기 설계 Opus, 나머지 Sonnet. **롤백:** 프로젝트 폴더 재생성.

**맥락:** 빈 폴더에서 시작한다. 기술적으로 가장 위험한 부분은 시트 재생과 타격 동기화이므로 가장 먼저 검증한다.

**할 일**
1. `flutter create`로 프로젝트 생성. 패키지명은 사용자에게 확인한다.
2. Riverpod, go_router, 한글 픽셀 폰트, 다크 픽셀 테마, 하단 탭 3개.
3. `scripts/export_fx.sh`, `scripts/hero_pal.mjs`. pixelfx를 커밋 `a841596`에 고정.
4. `hero/idle` 제작. 주인공 시트와 `critters/slime` 내보내기.
5. `PixelFx` 위젯: `CustomPainter` + `drawImageRect`, JSON 파싱, pivot, 정수배 확대, 루프/1회 재생, 프레임 콜백.
6. 디버그 화면: 무대에서 슬라임을 대상으로 공격 재생, 타격 프레임 동기화 확인.
7. Firebase Auth 로그인, 캐릭터 생성(외형 3종), `users/{uid}` 생성, 재로그인 복원.
8. 인증 없이 탭 접근 차단.

**검증:** `flutter analyze`, `flutter test`, Chrome에서 로그인과 디버그 전투 화면 실행.

**완료 조건:** FEATURE_SPEC 1.1, 1.2, 10.1 수용 기준 충족. 픽셀이 흐려지지 않고 슬래시가 슬라임에 정확히 닿는다.

## Phase 2: 시험 등록

**의존:** Phase 1. **모델:** Sonnet. **롤백:** `features/exam` 제거.

**맥락:** 시험은 출제 과목과 D-day 보스의 기준이다. 큐넷은 브라우저 CORS에 막힐 수 있으므로 Android에서 확인한다.

**할 일**
1. 시험 등록(종류, 시험일, 목표 레벨), `users/{uid}/exams/{examId}`.
2. 큐넷 API 명세를 먼저 확인하고 일정 불러오기 구현. 키는 `--dart-define-from-file`.
3. 실패 시 직접 입력, 로딩·빈 상태.
4. 퀘스트 탭 상단 D-day 카드.

**검증:** D-day 계산 단위 테스트, Android에서 실제 API 호출 확인.

**완료 조건:** FEATURE_SPEC 2.1~2.3 수용 기준 충족. Android 확인이 불가하면 미검증으로 보고한다.

## Phase 3: 퀘스트와 오답 노트

**의존:** Phase 2. **모델:** Sonnet. **롤백:** `features/quest` 제거, 시드 재적재.

**맥락:** 핵심 학습 루프다. 문제은행은 앱에서 쓰기 금지이므로 관리자 스크립트로 적재한다.

**할 일**
1. 문제 스키마 확정. 과목 필드(토익 문법/어휘, 정보처리기사)를 포함한다.
2. 자작 문제 100개 초안 `seed/questions.json`. 기출 복제 금지, 사용자 검수 필수.
3. `tools/seed`: firebase-admin 시드 스크립트.
4. 세트 구성: 시험별 10문제, 복습 최대 3문제, 부족 시 재출제, `quests/{date}.questionIds` 저장.
5. 풀이, 채점, 결과·해설 화면.
6. 오답 노트 저장, 목록, 복습에서 맞히면 삭제.
7. Firestore Rules 초안.

**검증:** 세트 구성·채점·복습 선택 테스트 먼저 작성(`ecc:tdd-workflow`). Chrome에서 전체 흐름 실행.

**완료 조건:** FEATURE_SPEC 3.x, 4.1, 4.2 수용 기준 충족. 재접속해도 오늘의 세트가 유지된다.

## Phase 4: 성장과 보상

**의존:** Phase 3. **모델:** Sonnet. **롤백:** 보상 호출부 제거.

**맥락:** 공부와 전투를 잇는 단계다. 보상은 중복 지급되면 안 된다.

**할 일**
1. 보상 계산 순수 함수: EXP, 에너지(상한 적용), 과목 보너스, 다중 레벨업.
2. 제출 transaction 안에서 지급하고 `quests/{date}.reward`에 내역을 남긴다.
3. 레벨업 처리와 `ui/level-up` 재생, `ui/quest-complete`.
4. 연속 출석 계산(퀘스트 클리어일 기준).
5. 스탯 분배 화면, 캐릭터 탭(`fl_chart` 레이더, 골드).

**검증:** 보상·레벨업·스트릭 경계 테스트(자정, 1일 공백, 한 번에 2레벨). 같은 날 재제출로 중복 지급 시험.

**완료 조건:** FEATURE_SPEC 5.x, 9.1 수용 기준 충족.

## Phase 5: 전투와 월드

**의존:** Phase 1, 4. **모델:** 전투 엔진 Opus, 나머지 Sonnet. **롤백:** `features/battle` 제거.

**맥락:** 전투 로직과 연출을 분리한다. 엔진은 이벤트 목록을 내고 화면은 그것을 재생한다.

**할 일**
1. 순수 Dart `BattleEngine`: 상태 머신, 공식, 쿨타임, 방어, 포션, 몬스터 패턴.
2. Riverpod Notifier `BattleState`(내 HP, 적 HP, 턴, 로그).
3. 무대 화면: HP바, 행동 버튼 2×2, 전투 로그, 데미지 숫자.
4. 몬스터 돌진과 피격 이펙트, 방어·포션 연출.
5. 몬스터 9종·배경 3종·월드 보스 3종 제작 및 내보내기. ASSET_MAP의 ⬜ 항목 확정.
6. 몬스터 스탯표, `seed/monsters.json`, `seed/stages.json`(월드 3 × 스테이지 5 + 보스).
7. 월드맵, 해금, 입장 에너지 차감(transaction), 부족 안내.
8. 승패 결과, 골드·장비 지급, `stageProgress`(cleared, bestTurns) 갱신.

**검증:** 엔진 테스트(시드 고정 전체 전투, 회피 0 하한, 쿨타임, 동시 사망 없음). 시뮬레이션으로 스테이지별 승률 확인. Android에서 프레임 끊김 확인. 전체 에셋 용량 측정.

**완료 조건:** FEATURE_SPEC 6.x, 7.x 수용 기준 충족. 공부 → 에너지 → 전투 → 보상 루프가 한 번에 이어진다.

## Phase 6: 마무리

**의존:** Phase 5. **모델:** Sonnet, 보안 점검 Opus. **롤백:** 기능별 제거.

**할 일**
1. D-day 보스 제작, 시험 전날 등장, 레벨 조건, 칭호와 특별 장비.
2. 장비 착용, 전투 스탯 합산.
3. AI 맞춤 해설(`firebase_ai`), 실패 시 기본 해설 유지. 모델명은 구현 시점에 확인.
4. 로컬 알림, 권한 처리. 알림 시점 기본값: 매일 20시 퀘스트, 시험 전날.
5. 구독 플래그와 안내 화면.
6. 라이선스 화면. 앱 아이콘은 사용자에게 확인.
7. Firestore Rules 확정, `ecc:security-reviewer` 점검.

**검증:** 수용 기준 전수 대조표 작성. `/ecc:flutter-review`. Android에서 신규 가입부터 D-day 보스까지 통과.

**완료 조건:** FEATURE_SPEC 전 항목이 충족 또는 사유 있는 미구현으로 정리된다.

---

## v2: 공격 = 문제 풀이 전환 (2026-11-11)

**근거:** 2026-11-09 기획안과 제안서. 차이표와 결정은 `docs/CHANGE_v2.md`.
**원칙:** 단계마다 보고하고 멈춘다. 커밋·푸시·실제 시드는 사용자 요청 시에만. 각 단계는 `flutter analyze` 0, 전체 테스트 통과, 에뮬레이터 확인으로 끝난다.

### v2-1 계획 ✅
`CHANGE_v2.md`와 이 절. 코드 변경 없음.

### v2-2 데이터와 성장 (순수 Dart, 테스트 먼저) ✅
**결과:** `lib/core/quiz_result.dart`(`QuizCategory`, `QuizResult`), `lib/features/quiz/question.dart`(`Question`, `WrongAnswer.resolved`, `pickQuestion`), `lib/features/growth/growth.dart`(`grantBattleReward`, `BattleReward`, 가중 `allocateStats`, `statGain`). 시드 난이도: 토익 1/2/3 = 18/15/17, 정보처리기사 15/18/17. 스테이지 `rewards.exp` 추가. 테스트 127개 통과.
**계획과 다른 점:** 출제 함수는 별도 `pick.dart` 대신 `question.dart`에 두었다. 에너지·퀘스트 상수, `energyCost`, `UserProfile.energy`·`isPremium`은 아직 그 화면이 살아 있어 v2-3·v2-4에서 화면과 함께 지운다. `world_test`의 승률 테스트는 v1 성장 상수를 테스트 안에 고정해 두었고 v2-3에서 퀴즈 정답률 시뮬레이션으로 바꾼다.
**의존:** 없음. **롤백:** 새 파일 삭제, 시드 되돌리기.
1. `lib/core/quiz_result.dart`: `QuizResult(qid, correct, category, difficulty)`, 전투 기록용 `heavy` 포함 레코드.
2. `lib/features/quiz/question.dart`: `Question`을 `examType`, `category`, `difficulty`, `source`로. 실제 프로젝트의 v1 문서를 위해 `exam`/`subject` 키와 `difficulty` 기본값 2를 한 줄씩 허용.
3. `seed/questions.json`: 100문제에 `difficulty`, `source` 배정(기준은 CHANGE_v2 4절). 시험별 난이도 3 ≥ 15 테스트.
4. `lib/features/quiz/pick.dart`: `pickQuestion({pool, wrong, used, difficulties, random})` 미해결 오답 우선 → 미사용 섞기 → 난이도 소진 시 전체.
5. `lib/core/game_rules.dart`: 에너지·퀘스트 상수 삭제. `heavyMultiplier 2.0`, `expPerHeavy 20`, `potionsPerBattle 1`, `correctPerBonus 20`, `bonusCap 10`, `streakPerSpd 7`, `statPointWeights`.
6. `lib/features/growth/growth.dart`: `grantBattleReward(profile, {answers, won, stageExp, stageGold, date})` → EXP(정답 10/강공격 20, 승리 시 스테이지 EXP), 골드(승리), 과목 보너스(20개당, 상한 10), 출석(하루 첫 승리, 7일마다 SPD). `allocateStats`에 가중치.
7. `UserProfile`: `name`, `onboarded` 추가, `energy`·`isPremium` 제거. 기존 문서 기본값.
8. `seed/stages.json`: `energyCost` 삭제, `rewards.exp` 추가(일반 20+5i, 보스 2배).
**테스트:** growth_test 재작성, quiz 출제 테스트, 시드 유효성. 기존 quest_test는 삭제.

### v2-3 전투 엔진과 밸런스 ✅
**의존:** v2-2. **롤백:** 엔진 되돌리기.
1. `BattleEngine.act(action, {QuizResult? quiz})`: 공격·강공격은 `quiz` 필수. 오답 → `MissEvent(heavy)` 피해 0, 강공격 쿨타임 시작, 몬스터 턴. 포션 1회.
2. 기록: 엔진이 `answers` 목록(qid, correct, heavy, category, difficulty)을 쌓는다.
3. `lib/features/stage/world.dart`: `enterStage`·`NotEnoughEnergy` 삭제. `settleBattle(battleId, stage, engine결과)` 트랜잭션: `battles/{battleId}` 있으면 종료, 없으면 battle 문서 + `grantBattleReward` + `stageProgress`(승리 시) + `wrongAnswers` 갱신(오답 increment·lastPicked, 정답은 resolved=true)을 한 번에.
4. 밸런스: 정답률 60·70·80%에서 꾸준한 플레이어 기준 승률 시뮬레이션, 몬스터 수치 재조정. 초반 몬스터는 더 약하게. 표를 이 절 아래에 기록.
**테스트:** 엔진(오답 0피해·쿨타임·포션 1회·답안 기록), 정산 순수 부분(같은 id 두 번 → 한 번), 승률 구간.

**결과:** `BattleEngine.act(action, {quiz})`, `MissEvent`, `answers`·`asked`. 강공격 2.0배, 포션 1회. `enterStage`·`NotEnoughEnergy`·`entryEnergy`·`energyCost` 삭제, `Stage.exp` 추가. `settleBattle`은 순수 함수 `planSettlement`로 쓸 내용을 만든 뒤 트랜잭션에서 `battles/{battleId}`가 있으면 저장된 보상만 돌려준다. 패배해도 정산해 정답 EXP와 오답 노트를 남기고, 도중 포기는 정산하지 않는다. 몬스터 HP·공격력 재조정, D-day 보스 공식 재작성. 테스트 142개.

**계획과 다른 점:**
- 전투 화면이 엔진에 퀴즈 결과를 넘겨야 동작하므로 4단계 일부를 당겨 왔다. `lib/features/quiz/quiz_panel.dart`가 무대 아래에 문제를 내고 `QuizResult`만 돌려준다. 정답은 0.7초 뒤 바로, 오답은 해설과 함께 2초 뒤 `다음` 버튼이 켜진다. 출제는 등록 시험만, 미해결 오답 먼저, 강공격은 난이도 3. 문제를 연 뒤에는 취소할 수 없다(다시 뽑기 방지).
- `world.dart`는 아직 `battle/`에 있다. 폴더 이동은 4단계.
- 레벨업 연출(pixelfx)은 전투 결과 화면에 아직 없다. 퀘스트 결과 화면을 지우는 4단계에서 옮긴다.
- Riverpod 3은 아무도 보지 않는 provider의 스트림을 멈춘다. 그래서 월드맵을 거쳐 다음 전투에 들어가면 방금 생긴 오답이 출제에서 빠졌다. 앱 루트에서 `wrongAnswersProvider`를 계속 듣게 했다.

**밸런스 기준 플레이어 (`test/balance.dart`):** 정답률 p(강공격 문제는 p − 0.1), HP 35% 아래면 포션, 강공격이 되면 강공격. 스테이지를 이길 때까지 재도전하고 하루 2전투, 레벨 포인트는 공격·체력·방어 순서로, 새 장비는 바로 착용. 보상은 실제 `planSettlement`로 받는다. 각 직업·정답률마다 플레이어 5명 × 400전투의 평균이다.

| 정답률 | 직업 | 1-1 ~ 1-보스 | 2-1 ~ 2-보스 | 3-1 ~ 3-보스 |
|---|---|---|---|---|
| 60% | 기사 | 99 93 77 56 72 47 | 67 66 90 58 64 52 | 67 68 75 68 72 65 |
| 60% | 마법사 | 100 94 85 65 70 61 | 73 77 84 62 61 39 | 71 65 65 68 61 58 |
| 60% | 궁수 | 98 87 82 75 54 46 | 69 67 79 46 59 47 | 66 55 63 59 55 51 |
| 70% | 기사 | 100 99 96 82 89 70 | 84 83 92 80 76 61 | 87 83 84 84 83 73 |
| 70% | 마법사 | 100 99 95 81 87 74 | 89 86 86 81 81 56 | 88 82 77 85 79 71 |
| 70% | 궁수 | 100 97 96 81 80 66 | 89 82 86 69 70 58 | 85 70 75 79 78 74 |
| 80% | 기사 | 100 100 99 94 97 85 | 95 93 98 92 90 79 | 96 93 88 94 94 85 |
| 80% | 마법사 | 100 100 100 93 96 88 | 97 96 95 90 90 71 | 98 95 85 94 90 87 |
| 80% | 궁수 | 100 100 99 98 92 87 | 97 95 92 87 84 59 | 94 88 77 91 89 84 |

테스트 기준: 첫 스테이지 90% 이상. 70%면 일반 65% 이상·보스 40~90%, 60%면 모든 스테이지 35% 이상, 80%면 일반 75%·보스 50% 이상, 정답률이 높을수록 평균 승률이 높다. 80%에서 월드 2 보스가 70%보다 조금 낮은 것은 재도전이 적어 레벨이 낮은 채 도착하기 때문이다.

D-day 보스: 목표 레벨 L에 도달한 70% 플레이어(포인트를 고르게 분배) 기준으로 HP = 공격력 × 6, 공격력 = 체력 × 0.11 + 방어력 / 2, 방어력 = 공격력 × 0.25, 민첩은 주인공과 같다. 승률 Lv.2 66%, Lv.5 65%, Lv.10 64%, Lv.20 51%, Lv.40 51%.

**확인:** `flutter analyze` 0건, 전체 테스트 142개 통과. 웹 빌드 + Firebase 에뮬레이터(모바일 크기 화면)에서 1-1·1-2 승리, 오답 시 피해 0과 2초 해설, 강공격 난이도 3·피해 약 2배·쿨타임 3턴, 정산 문서(battles·wrongAnswers·stageProgress·사용자 EXP/골드/레벨업/출석), 오답 재출제와 정답 시 resolved=true, 포기 확인창을 확인했다.

**미확인:** 같은 battleId로 두 번 정산하는 경우는 순수 함수와 코드로만 확인했다(앱에서 재시도를 일부러 일으키지 못함). 실제 전투 패배, Android 기기 실행, 실제 Firebase 프로젝트 반영(시드 재적재 필요)은 하지 않았다.

### v2-4 화면 ✅
**의존:** v2-2, v2-3. **롤백:** 라우터 되돌리기.
1. 폴더 이동: `quest/` → `quiz/`(문제·출제·퀴즈 위젯·해설·AI 해설), `wrong_note/`(오답 노트); `battle/world*.dart` → `stage/`; `character/growth.dart`, `stats_screen.dart` → `growth/`. `subscribe/`, 퀘스트·결과 화면 삭제.
2. 하단 탭 학습/전투/캐릭터. 학습 탭: D-day 카드, 시험 등록, 오답 노트.
3. 온보딩: 캐릭터 생성에 이름 입력. 생성 후 `onboarded=false`면 시험 등록(첫 등록 시 `onboarded=true`, "나중에" 가능).
4. 전투: 공격·강공격 → 무대 아래 퀴즈 패널(문제, 4지선다) → 결과를 엔진에 전달. 오답은 해설 패널 2초 이상 + 다음 버튼 후 몬스터 턴. 에너지 표시·문구 삭제, 패배 문구는 "다시 도전".
5. 알림 문구: 매일 20시 "오늘의 전투".
6. AI 해설: 구독 확인 삭제.
**확인:** 에뮬레이터에서 신규 가입 → 이름·외형 → 시험 등록 → 전투 퀴즈 정답·오답 → 승리 → 레벨업 → 스탯 분배 → 오답 노트 → 재전투에서 복습 출제.

**결과:**
- 폴더: `quiz/`(문제, 문제은행, 퀴즈 패널, 해설, AI 해설), `wrong_note/`(오답 노트 화면과 provider), `stage/`(월드, 월드맵), `growth/`(성장, 스탯 분배), `exam/study_screen.dart`(학습 탭). `quest/`, `subscribe/`, `character/growth.dart`(v1 퀘스트 보상), `quest_test`는 삭제.
- `UserProfile`에서 `energy`·`isPremium` 삭제. v1 문서에 남은 값은 읽을 때 무시한다. `GameRules`의 에너지·퀘스트 상수 삭제.
- 탭은 학습/전투/캐릭터, 로그인 후 첫 화면은 전투 탭. 학습 탭에 D-day 카드, 오답 노트 카드(복습 대기 수), 시험 등록.
- 온보딩: 캐릭터 생성에 이름(최대 10자, 빈 이름 불가). `onboarded=false`면 어디로 가든 `/welcome`(시험 등록)으로 보내고, 등록하거나 "나중에 등록하기"를 누르면 `onboarded=true`.
- 전투 결과: 레벨업하면 `fx_level-up` 연출과 "스탯 분배하기" 버튼, 승리 시 과목 보너스와 연속 출석 표시.
- 오답 노트: 복습 대기가 위, 해결됨이 아래. AI 해설은 구독 확인 없이 열린다. 알림 문구는 "오늘의 전투".

**계획과 다른 점:** 퀴즈 패널과 오답 2초 해설은 3단계에서 이미 구현했다. 문제은행 provider와 오답 provider는 지운 `quest.dart`에서 `quiz/question_bank.dart`, `wrong_note/wrong_notes.dart`로 옮겼다.

**확인:** `flutter analyze` 0건, 전체 테스트 129개 통과(퀘스트 테스트 삭제로 142 → 129). 웹 빌드 + Firebase 에뮬레이터(390×844)에서:
- 신규 가입 → 빈 이름 차단 → 이름·마법사 여 선택 → 시험 등록 화면, 사용자 문서가 마법사 스탯으로 저장.
- 온보딩 전 계정 로그인 → `/welcome` → 날짜 선택·등록 → 전투 탭. "나중에 등록하기"도 전투 탭으로 이동.
- 1-1: 오답(피해 0, 정답·해설 표시, `다음` 2초 잠금, 몬스터 턴) → 정답 5개로 6턴 승리. 강공격 19~21 대 공격 8~9, 쿨타임 표시 3턴.
- 결과 카드 "정답 5/6 · EXP +90 · 레벨 업 Lv.2 · 스탯 포인트 +3 · 골드 +10 · 연속 출석 1일"과 레벨업 연출 → 스탯 분배하기 → 공격력 +3 적용.
- 학습 탭 "복습 대기 1문제" → 오답 노트에 틀린 문제. 1-2 첫 문제로 그 문제가 나왔고, 맞히고 승리하자 `resolved=true`, 노트에 "해결됨".
- 저장 기록: `battles` 2건(답안·보상), `stageProgress` 2건, 사용자 레벨 2·골드 25·출석 1.

**미확인:** 신규 가입부터 전투까지를 한 계정으로 이어서 하지는 못했다(확인 도중 에뮬레이터가 재시작되어 가입~시험 등록 화면은 새 계정, 그 뒤는 온보딩 전 상태로 만든 계정으로 확인). 전투 패배, AI 해설 실제 호출, 알림 표시, Android 기기 실행, 실제 Firebase 프로젝트 반영은 하지 않았다. 제안서의 앱 화면 캡처는 v1 탭 이름("퀘스트") 그대로다.

### v2-5 정리
1. 시드 재생성과 로컬 적재, `ACCEPTANCE.md`를 v2 기준(기획안 기능 목록 P0·P1·P2)으로 재작성, `ASSET_MAP` 영향 없음 확인.
2. `/ecc:flutter-review`, 보안 규칙에 `battles` 포함 확인(기존 `users/{uid}/**` 규칙으로 충족).
3. 전체 흐름 재확인. 실제 프로젝트 시드와 커밋은 사용자 요청 시.

## Phase 완료 절차

1. `/ecc:flutter-test`, `flutter analyze` 경고 0.
2. `/ecc:flutter-review` 지적 사항 수정.
3. FEATURE_SPEC 수용 기준을 하나씩 대조해 보고.
4. 앱을 실행해 해당 화면 확인. 못 했으면 그렇게 보고.
5. 신규 이펙트는 `node tools/check.mjs` 통과.
6. `/ecc:save-session` 후 멈춤.

## 알려진 한계

- 서버 없이 앱에서 보상을 처리하므로 사용자가 자기 문서를 조작하는 것은 막지 못한다. `questions`의 정답도 앱에서 읽힌다. 과제 범위에서는 허용하고, 출시 시 Cloud Functions로 옮긴다.
- 날짜는 기기 시계에 의존한다.
- 큐넷 키는 앱 안에 포함되므로 추출될 수 있다. 무료 개발계정 키라 과제 범위에서는 허용하고, 출시 시 서버로 옮긴다.
- 전투 중 앱을 종료하거나 포기하면 그 전투는 정산되지 않는다(EXP와 오답 기록 없음).
- 스탯 포인트 1개는 어떤 스탯이든 +1이라 체력(시작 100)의 효과가 상대적으로 작다. Phase 5 밸런스는 포인트를 공격력에 절반, 체력·방어력에 나머지를 쓰는 플레이어 기준이다.
- 승률 표는 앞 스테이지에서 얻은 최고 장비를 착용한 플레이어 기준이다. 장비를 쓰지 않으면 월드 보스가 더 어렵다.
- 출시 전에 Firebase App Check를 켜야 한다. 없으면 앱에서 추출한 설정으로 Gemini 호출량을 소모할 수 있다.
- Phase 4 이전에 제출한 퀘스트에는 보상이 지급되지 않는다.
- 토익 세트는 문법과 어휘를 무작위로 뽑으므로 과목 비율이 매일 달라진다. 과목 보너스에 쏠림이 보이면 Phase 4에서 비율을 고정한다.

## 계획 변경

Phase를 나누거나 바꾸면 이 파일을 먼저 수정하고 사유를 아래에 남긴다.

| 날짜 | 변경 | 사유 |
|---|---|---|
| 2026-11-06 | 초안 작성 | Phase 0 |
| 2026-11-06 | `ui/victory` 신규 제작 취소 | `ui/quest-complete`의 `text` 옵션으로 해결 |
| 2026-11-06 | hit-stop을 몬스터에만 적용 | act 시트에 freeze가 포함됨 |
| 2026-11-06 | 외형을 `HERO_PAL` 대신 `DUMMY_PAL` 덮어쓰기로 변경 | 24x38 캐릭터가 `DUMMY_PAL`을 사용 |
| 2026-11-06 | Phase 1을 Firebase 에뮬레이터로 진행 | 실제 프로젝트가 아직 없음 |
| 2026-11-06 | 주인공 x=46, 몬스터 x=108로 조정 | 공격 준비 자세에서 검이 무대 밖으로 잘림 |
| 2026-11-06 | 프로필 읽기 실패 시 재시도 화면, 캐릭터 생성은 transaction으로 처리 | 일시적 오류로 기존 프로필을 덮어쓸 수 있음 |
| 2026-11-06 | 큐넷 일정은 회차별로 병합하고 시작일을 시험일로 사용 | API가 접수기간별로 중복 응답하고, 시험일이 기간으로 제공됨 |
| 2026-11-06 | 진행 중인 회차를 고르면 오늘 날짜로 등록 | 지난 날짜는 시험일로 등록할 수 없음 |
| 2026-11-06 | 시험 삭제 기능 추가 | 잘못 등록하면 수정할 방법이 없음 |
| 2026-11-06 | `quests/{date}`에 `exam`, `reviewIds`, `answers` 추가 | 시험을 바꿔도 세트 유지, 복습 표시, 결과 다시 보기, 풀이 이어 하기에 필요 |
| 2026-11-06 | 고른 답을 즉시 저장하고 `score` 유무로 제출을 판별 | 뒤로 가기나 앱 종료로 풀던 답이 사라지지 않게 함 |
| 2026-11-06 | 복습 대상이 아니어도 오답 노트에 있는 문제를 맞히면 삭제 | 문제가 부족해 재출제될 때도 같은 규칙 적용 |
| 2026-11-06 | 복습 동점은 오래된 오답부터 | wrongCount만으로는 순서가 정해지지 않음 |
| 2026-11-06 | 문제은행 전체를 세션당 한 번 읽음 | 100문제 규모라 세트 구성, 풀이, 오답 노트가 같은 데이터를 쓰는 편이 단순함 |
| 2026-11-06 | `ui/quest-complete` 연출은 Phase 4로 유지 | 보상 화면과 함께 들어감 |
| 2026-11-06 | `firebase_options.dart`를 FlutterFire 없이 CLI 설정값으로 작성, `google-services.json` 미사용 | 이메일 로그인과 Firestore는 Dart 초기화로 충분하고, 전역 CLI와 Gradle 플러그인이 필요 없음 |
| 2026-11-06 | `rewarded` 대신 `reward` 맵 저장, 제출 transaction에서 지급 | 결과를 다시 열어도 지급 내역을 보여 주고, `score` 확인 하나로 채점과 보상의 중복을 함께 막음 |
| 2026-11-06 | EXP와 과목 정답 누적은 미클리어에도 지급, 에너지와 연속 출석은 클리어 시에만 | 명세는 EXP를 완료 시, 에너지를 클리어 시 지급으로 구분함 |
| 2026-11-06 | `ui/level-up`을 외형 3종 act 시트로 내보냄 | 연출 안에 주인공이 나오므로 선택한 외형과 맞아야 함 |
| 2026-11-06 | 라우터는 프로필의 로딩·오류·유무가 바뀔 때만 갱신 | 스탯이 바뀔 때마다 갱신하면 방금 한 `pop`이 취소됨 |
| 2026-11-07 | 스테이지당 몬스터 1마리, `monsterIds`는 길이 1 목록으로 유지 | 연속 전투 없이도 명세 범위를 충족하고 데이터 형식은 유지됨 |
| 2026-11-07 | 몬스터 18종: 일반 9종 + 강화 6종 + 보스 3종. 강화 몬스터는 같은 그림을 쓴다 | 스테이지 15개에 일반 시트 9장뿐이라 재사용 |
| 2026-11-07 | `pattern`은 `{heavyEvery}` 형식, 월드 3 보스만 2턴마다 강공격 | 명세의 "몬스터별 패턴"을 가장 단순하게 표현 |
| 2026-11-07 | 골드는 승리할 때마다, 장비는 첫 클리어 때만 지급. 보유 장비는 `equipment.owned`에 저장 | 재도전 보상은 필요하지만 같은 장비 중복은 의미 없음 |
| 2026-11-07 | 강공격 쿨타임은 사용 후 3턴 동안 사용 불가 | "쿨타임 3턴"의 일반적 해석 |
| 2026-11-07 | 포션은 HP가 가득하면 사용 불가 | 실수로 2회 제한을 낭비하지 않도록 |
| 2026-11-07 | 월드 보스 3종과 배경 3종을 `fx_src`에 신규 제작 | ASSET_MAP 계획대로 |
| 2026-11-07 | Phase 1의 전투 미리보기 화면 제거 | 실제 전투 화면으로 대체 |
| 2026-11-07 | D-day 보스 수치는 시험 목표 레벨로 계산 | 고정 수치로는 목표 레벨마다 난이도가 크게 달라짐 |
| 2026-11-07 | D-day 진행 기록은 `stageProgress/dday-{examId}`, 칭호는 `{시험} 정복자`로 `titles`에 저장 | 시험마다 한 번씩 도전하기 위해 |
| 2026-11-07 | 장비 착용은 `equipment.weapon`, `equipment.armor`에 id 저장, 스탯은 `battleStats`로 합산 | 기본 스탯을 그대로 두어 해제가 단순함 |
| 2026-11-07 | 몬스터 수치를 장비 착용 기준으로 재조정 | 장비가 적용되며 전투가 쉬워짐 |
| 2026-11-07 | AI 맞춤 해설은 구독 전용, 모델은 `gemini-3.8-flash`, 오답에 `lastPicked` 저장 | 명세의 구독 혜택, 구현 시점 공식 문서의 권장 모델, 오답 노트에서도 학습자 답을 전달하기 위해 |
| 2026-11-07 | 알림은 매일 20시 퀘스트, 시험 전날 9시 D-day 보스. 예약 방식은 정확한 시각 권한이 필요 없는 inexact | 전날 저녁보다 아침이 보스에 도전할 시간이 있음 |
| 2026-11-07 | Android `compileSdk` 37, core library desugaring 추가 | `flutter_local_notifications` 23 요구 사항 |
| 2026-11-07 | 색상 3종을 기사(`azure`), 마법사(`mage`), 궁수(`archer`) 3직업으로 교체. 기존 `ember`, `verdant`는 기사로 읽음 | 사용자 요청. 시트 수가 유지됨 |
| 2026-11-07 | 시작 스탯: 기사 100/10/5/5, 마법사 98/12/4/5, 궁수 95/10/4/6 (HP/공/방/민). 기사는 기존 그대로 | 세 직업 모두 시뮬레이션 승률 구간 안에 들도록 조정 |
| 2026-11-07 | 효과음 13종, 전투 배경음 3곡을 `scripts/gen_sfx.mjs`로 합성, 재생은 `audioplayers`, 설정은 `users.soundOn` | 사용자 요청. 합성음이라 라이선스 부담이 없음 |
| 2026-11-07 | 주인공을 사용자가 제공한 그림의 남녀 6종 스프라이트로 교체(`assets/heroes`). `look`은 `knight_m` 형식 | 사용자 요청 디자인 |
| 2026-11-07 | 주인공 동작 7종을 `scripts/animate_heroes.cjs`로 스프라이트에서 프레임별 생성, 효과는 `fx_*` 시트로 겹침 | 사용자 요청. 그림이 포즈 1장이라 몸, 무기, 망토를 나눠 움직임 |
| 2026-11-11 | 기획 변경(v2): 일일 퀘스트·에너지 제거, 공격 시 퀴즈 출제, 구독 제거, A/B 폴더 구조 | 2026-11-09 기획안. 상세는 `CHANGE_v2.md` |
| 2026-11-11 | v2-3: 공격·강공격에 퀴즈 필수, 오답은 피해 0, 강공격 2.0배, 포션 1회, 에너지 입장 삭제 | v2 기획 |
| 2026-11-11 | 전투 정산은 `battles/{battleId}`로 한 번만, 패배도 정산하고 포기는 정산하지 않음 | 재시도 중복 지급 방지, 패배해도 정답 EXP 지급 |
| 2026-11-11 | 퀴즈 패널을 3단계에서 먼저 구현 | 엔진이 퀴즈 결과 없이는 공격을 받지 않음 |
| 2026-11-11 | 몬스터 HP·공격력을 정답률 시뮬레이션으로 재조정, 슬라임·개구리는 v1 수치 유지 | 초반은 약하게 |
| 2026-11-11 | D-day 보스 공식을 v2 성장 기준으로 재작성, 보스 민첩을 주인공과 같게 | 레벨이 오를수록 회피·선공 차이로 승률이 떨어짐 |
| 2026-11-16 | v2-4: 퀘스트·구독 화면과 에너지·구독 필드 삭제, 탭 학습/전투/캐릭터, 온보딩에 이름과 시험 등록 | v2 기획 |
| 2026-11-16 | 온보딩 전에는 라우터가 `/welcome`으로 보내고, 등록 또는 "나중에"에서 `onboarded=true` | 시험 없이도 시작할 수 있어야 함 |
| 2026-11-16 | 레벨업 연출을 전투 결과 화면으로 옮김 | 퀘스트 결과 화면 삭제 |
