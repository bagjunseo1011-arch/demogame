// Builds the proposal deck: study_quest_proposal.pptx (editable) and preview/NN.html (for PNG previews)
// from one layout description, in the B (purple) style.
// Units are px on a 960x540 slide (= 10 x 5.625 in). Run: node build.cjs
const fs = require('fs');
const path = require('path');
const sharp = require('sharp');
const PptxGenJS = require('pptxgenjs');

const ROOT = __dirname;
const ASSETS = path.join(ROOT, 'assets');
const PREVIEW = path.join(ROOT, 'preview');
const SHOTS = path.join(ROOT, 'shots');
const FX = path.join(ROOT, '..', 'assets', 'fx');
const GALMURI = path.join(ROOT, '..', 'assets', 'fonts', 'Galmuri11.ttf');
for (const d of [ASSETS, PREVIEW]) fs.mkdirSync(d, { recursive: true });

// ---------- palettes (sampled from the reference images) ----------
const B = {
  bg: '#FFFFFF', surface: '#F4F4FC', main: '#7174FD', light: '#848BFD', deep: '#5B5FEF',
  pink: '#EA7C9B', teal: '#67DCB9', sky: '#71A3EA', gray: '#C9CBD6',
  text: '#1E1E2F', sub: '#6B7080', line: '#E4E5F2',
};

// ---------- assets: phone mockups and sprites ----------
const PHONE = { w: 600, bezel: 22, outer: 92, inner: 70, pad: 60 };

async function phoneMock(name, bezel) {
  const shot = sharp(path.join(SHOTS, `${name}.png`)).resize(PHONE.w);
  const { height: sh } = await shot.clone().toBuffer({ resolveWithObject: true }).then((r) => r.info);
  const fw = PHONE.w + PHONE.bezel * 2, fh = sh + PHONE.bezel * 2;
  const W = fw + PHONE.pad * 2, H = fh + PHONE.pad * 2;
  const mask = Buffer.from(`<svg width="${PHONE.w}" height="${sh}"><rect width="${PHONE.w}" height="${sh}" rx="${PHONE.inner}" fill="#fff"/></svg>`);
  const screen = await shot.clone().composite([{ input: mask, blend: 'dest-in' }]).png().toBuffer();
  const frame = Buffer.from(`<svg width="${W}" height="${H}">
    <defs><filter id="s" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="22"/></filter></defs>
    <rect x="${PHONE.pad + 10}" y="${PHONE.pad + 34}" width="${fw - 20}" height="${fh - 20}" rx="${PHONE.outer}" fill="#000" opacity="0.28" filter="url(#s)"/>
    <rect x="${PHONE.pad}" y="${PHONE.pad}" width="${fw}" height="${fh}" rx="${PHONE.outer}" fill="${bezel}"/>
    <rect x="${PHONE.pad + 3}" y="${PHONE.pad + 3}" width="${fw - 6}" height="${fh - 6}" rx="${PHONE.outer - 3}" fill="none" stroke="#5a5d55" stroke-width="3" opacity="0.6"/>
  </svg>`);
  const out = path.join(ASSETS, `phone_${name}_${bezel.slice(1)}.png`);
  await sharp(frame).composite([{ input: screen, left: PHONE.pad + PHONE.bezel, top: PHONE.pad + PHONE.bezel }]).png().toFile(out);
  return { file: out, W, H, fw, fh };
}

async function sprite(sheet, frameW, frameH, scale, out) {
  const { data, info } = await sharp(path.join(FX, `${sheet}.png`)).extract({ left: 0, top: 0, width: frameW, height: frameH }).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  // Drop the soft glow and floating sparks so only the solid body is left.
  for (let i = 3; i < data.length; i += 4) if (data[i] < 200) data[i] = 0;
  const W = info.width, H = info.height, seen = new Int32Array(W * H).fill(-1);
  let best = -1, bestSize = 0;
  for (let s = 0, id = 0; s < W * H; s++) {
    if (seen[s] !== -1 || !data[s * 4 + 3]) continue;
    let size = 0;
    const stack = [s];
    seen[s] = id;
    while (stack.length) {
      const p = stack.pop(); size++;
      const x = p % W, y = (p / W) | 0;
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const nx = x + dx, ny = y + dy, q = ny * W + nx;
        if (nx < 0 || ny < 0 || nx >= W || ny >= H || seen[q] !== -1 || !data[q * 4 + 3]) continue;
        seen[q] = id; stack.push(q);
      }
    }
    if (size > bestSize) { bestSize = size; best = id; }
    id++;
  }
  for (let p = 0; p < W * H; p++) if (seen[p] !== best) data[p * 4 + 3] = 0;
  const solid = await sharp(data, { raw: info }).png().toBuffer();
  const trimmed = await sharp(solid).trim({ threshold: 0 }).png().toBuffer({ resolveWithObject: true });
  const file = path.join(ASSETS, out);
  await sharp(trimmed.data).resize(trimmed.info.width * scale, trimmed.info.height * scale, { kernel: 'nearest' }).png().toFile(file);
  return { file, w: trimmed.info.width, h: trimmed.info.height };
}

// Places a phone so its frame is h tall at (x, y); returns the image element and frame width.
function phone(mock, x, y, h) {
  const k = h / mock.fh;
  return {
    el: { type: 'img', src: mock.file, x: x - PHONE.pad * k, y: y - PHONE.pad * k, w: mock.W * k, h: mock.H * k },
    w: mock.fw * k,
  };
}

// ---------- element helpers ----------
const rect = (x, y, w, h, fill, o = {}) => ({ type: 'rect', x, y, w, h, fill, ...o });
const oval = (x, y, w, h, fill, o = {}) => ({ type: 'oval', x, y, w, h, fill, ...o });
const text = (x, y, w, h, runs, o = {}) => ({ type: 'text', x, y, w, h, runs: typeof runs === 'string' ? [{ t: runs }] : runs, ...o });
const img = (src, x, y, w, h, o = {}) => ({ type: 'img', src, x, y, w, h, ...o });
const line = (x1, y1, x2, y2, color, wpx = 1) => ({ type: 'line', x1, y1, x2, y2, color, wpx });
const tri = (x, y, w, h, fill) => ({ type: 'tri', x, y, w, h, fill });
const SHADOW = { shadow: true };

// ---------- slides 01 and 08 (approved drafts) ----------
function slidesB(m) {
  const back = phone(m.map, 600, 132, 350);
  const front = phone(m.quiz, 726, 70, 410);
  const cover = {
    bg: B.bg,
    els: [
      back.el, front.el,
      rect(560, 396, 176, 70, B.bg, { r: 16, ...SHADOW }),
      rect(574, 410, 42, 42, B.pink, { r: 12 }),
      img(m.slime.file, 579, 418, 32, 32 * m.slime.h / m.slime.w, { pixel: true }),
      rect(626, 418, 92, 8, B.line, { r: 4 }),
      rect(626, 434, 64, 8, B.main, { r: 4 }),
      rect(860, 392, 92, 86, B.bg, { r: 16, ...SHADOW }),
      rect(884, 404, 44, 44, B.teal, { r: 12 }),
      img(m.knight.file, 888, 410, 36, 36 * m.knight.h / m.knight.w, { pixel: true }),
      rect(878, 458, 56, 6, B.line, { r: 3 }),
      text(64, 126, 400, 22, [{ t: 'APP PROGRAMMING FINAL PROJECT', font: 'Poppins', weight: 600, size: 12, color: B.deep }], { ls: 1.6 }),
      text(58, 152, 540, 92, [{ t: '스터디 퀘스트', weight: 800, size: 68, color: B.text }], { ls: -1.5 }),
      text(62, 252, 480, 36, [{ t: '문제를 맞혀야 공격하는 ', weight: 600, size: 22, color: B.text }, { t: '공부 RPG', weight: 800, size: 22, color: B.deep }]),
      text(64, 296, 460, 24, [{ t: '기획 제안서 · 박준서, [팀원 이름]', weight: 400, size: 14, color: B.sub }]),
      rect(64, 352, 186, 50, B.deep, { r: 25, ...SHADOW }),
      text(64, 352, 186, 50, [{ t: 'PRESS START', font: 'Galmuri', size: 15, color: '#FFFFFF' }], { align: 'center' }),
      oval(266, 352, 50, 50, B.bg, { line: B.main, lineW: 2 }),
      tri(286, 367, 15, 20, B.deep),
      line(64, 478, 380, 478, B.line, 1.5),
    ],
  };

  const p8 = phone(m.battle, 64, 64, 400);
  const rows = [
    ['공격', [['쉬운 문제 정답 → ', 500], ['피해 ×1', 700]], B.main],
    ['강공격', [['어려운 문제 정답 → ', 500], ['피해 ×2', 700]], B.pink],
    ['방어', [['받는 피해 절반', 500]], B.teal],
    ['포션', [['HP 30% 회복, 1회', 500]], B.sky],
    ['오답', [['공격 실패, 몬스터 턴', 500]], B.sub],
  ];
  const ruleEls = [
    text(560, 132, 80, 18, [{ t: '행동', weight: 600, size: 12, color: B.sub }]),
    text(640, 132, 200, 18, [{ t: '규칙', weight: 600, size: 12, color: B.sub }]),
  ];
  rows.forEach(([name, rule, color], i) => {
    const y = 156 + i * 62;
    ruleEls.push(
      rect(556, y, 352, 52, B.bg, { r: 14, ...SHADOW }),
      rect(566, y + 8, 60, 36, color, { r: 10 }),
      text(566, y + 8, 60, 36, [{ t: name, weight: 700, size: 13, color: '#FFFFFF' }], { align: 'center' }),
      text(640, y, 260, 52, rule.map(([t, w]) => ({ t, weight: w, size: 15, color: B.text }))),
    );
  });
  const choices = ['review', 'had reviewed', 'reviewing', 'reviews'];
  const battle = {
    bg: B.bg,
    els: [
      rect(-40, -40, 400, 640, B.main, { r: 44 }),
      p8.el,
      rect(222, 92, 152, 60, B.bg, { r: 14, ...SHADOW }),
      text(236, 98, 132, 24, [{ t: '나 HP ', weight: 600, size: 12, color: B.sub }, { t: '80 / 100', font: 'Poppins', weight: 700, size: 13, color: B.text }]),
      rect(236, 128, 124, 8, B.surface, { r: 4 }),
      rect(236, 128, 99, 8, B.teal, { r: 4 }),
      rect(26, 218, 112, 36, B.bg, { r: 18, ...SHADOW }),
      img(m.slime.file, 36, 226, 26, 26 * m.slime.h / m.slime.w, { pixel: true }),
      text(68, 218, 66, 36, [{ t: '슬라임 Lv.3', weight: 700, size: 12, color: B.text }]),
      rect(222, 270, 292, 226, B.bg, { r: 18, ...SHADOW }),
      text(240, 284, 258, 44, [{ t: 'The manager ___ the report before the meeting.', font: 'Poppins', weight: 600, size: 13, color: B.text }], { valign: 'top', lineH: 1.35 }),
      ...choices.flatMap((c, i) => {
        const y = 340 + i * 36;
        const on = c === 'had reviewed';
        return [
          rect(240, y + 6, 20, 20, on ? B.deep : B.surface, { r: 6, line: on ? null : B.line }),
          ...(on ? [text(240, y + 6, 20, 20, [{ t: '✓', font: 'Poppins', weight: 700, size: 12, color: '#FFFFFF' }], { align: 'center' })] : []),
          text(270, y, 220, 32, [{ t: c, font: 'Poppins', weight: on ? 600 : 500, size: 13, color: on ? B.deep : B.text }]),
        ];
      }),
      text(560, 46, 300, 20, [{ t: 'STAGE 07 · BATTLE', font: 'Galmuri', size: 12, color: B.deep }], { ls: 0.5 }),
      text(556, 70, 360, 46, [{ t: '전투 화면과 전투 규칙', weight: 800, size: 32, color: B.text }], { ls: -0.5 }),
      ...ruleEls,
      line(560, 486, 908, 486, B.line, 1.5),
      text(560, 496, 200, 18, [{ t: 'STUDY QUEST', font: 'Poppins', weight: 600, size: 10, color: B.sub }], { ls: 2 }),
      text(804, 496, 104, 18, [{ t: '08 / 13', font: 'Poppins', weight: 500, size: 10, color: B.sub }], { align: 'right' }),
    ],
  };
  return [cover, battle];
}

// ---------- shared pieces for the B style ----------
const W = (t, size, weight, color, o = {}) => ({ t, size, weight, color, ...o });
const P = (t, size, weight, color) => ({ t, size, weight, color, font: 'Poppins' });
const header = (label, title, x = 64, w = 600) => [
  text(x, 44, w, 20, [{ t: label, font: 'Galmuri', size: 12, color: B.deep }], { ls: 0.5 }),
  text(x - 4, 66, w + 40, 46, [W(title, 32, 800, B.text)], { ls: -0.5 }),
];
const footer = (n, x1 = 64, x2 = 896) => [
  line(x1, 486, x2, 486, B.line, 1.5),
  text(x1, 496, 200, 18, [P('STUDY QUEST', 10, 600, B.sub)], { ls: 2 }),
  text(x2 - 104, 496, 104, 18, [P(`${String(n).padStart(2, '0')} / 13`, 10, 500, B.sub)], { align: 'right' }),
];
const card = (x, y, w, h, o = {}) => rect(x, y, w, h, o.fill ?? B.bg, { r: o.r ?? 16, shadow: o.shadow ?? true, line: o.line });
const chip = (x, y, w, h, fill, runs, o = {}) => [
  rect(x, y, w, h, fill, { r: o.r ?? h / 2, line: o.line }),
  text(x, y, w, h, runs, { align: 'center' }),
];
const tile = (x, y, s, fill, r = 12) => rect(x, y, s, s, fill, { r });
const spriteIn = (sp, x, y, s) => {
  const k = Math.min(s / sp.w, s / sp.h);
  return img(sp.file, x + (s - sp.w * k) / 2, y + (s - sp.h * k) / 2, sp.w * k, sp.h * k, { pixel: true });
};

// 02 PROBLEM
function s02(m) {
  const steps = [
    ['19:00', '책상에 앉는다', '문제집을 편다', B.main],
    ['19:10', '딱 한 판만', '지루해서 게임을 켠다', B.sky],
    ['21:30', '아직 게임 중', '문제집은 그대로다', B.pink],
    ['23:00', '내일부터 하자', '다음 날도 반복된다', B.sub],
  ];
  const els = [...header('STAGE 01 · PROBLEM', '시험 2주 전, 어느 대학생의 저녁'), line(162, 162, 798, 162, B.line, 2)];
  steps.forEach(([time, a, b, color], i) => {
    const x = 64 + i * 212;
    els.push(
      oval(x + 90, 154, 16, 16, color),
      card(x, 186, 196, 170),
      ...chip(x + 18, 204, 72, 30, color, [P(time, 14, 700, '#FFFFFF')]),
      text(x + 18, 252, 166, 28, [W(a, 18, 700, B.text)]),
      text(x + 18, 286, 166, 48, [W(b, 14, 400, B.sub)], { valign: 'top', lineH: 1.35 }),
    );
  });
  els.push(
    rect(64, 384, 832, 76, B.deep, { r: 18, shadow: true }),
    tile(88, 396, 52, B.light, 14),
    spriteIn(m.knight, 92, 400, 44),
    text(150, 384, 690, 76, [W('게임하는 시간을 공부 시간으로 바꾸자', 22, 800, '#FFFFFF')], { align: 'center' }),
    ...footer(2),
  );
  return { bg: B.bg, els };
}

// 03 PLAYER
function s03(m) {
  const facts = [['토익 · 정보처리기사 준비', B.teal], ['게임은 매일 한다', B.sky], ['문제집은 사흘을 못 간다', B.pink]];
  const rows = [
    ['문제집 · 기출 앱', '시험 범위 그대로', '보상이 없어 지루함'],
    ['타이머 앱', '공부 시간이 보임', '실력은 알 수 없음'],
    ['게임형 학습 앱', '매일 켜게 됨', '내 시험과 안 맞음'],
    ['스터디 퀘스트', '내 시험 문제로 전투', '재미 + 시험 범위'],
  ];
  const els = [
    rect(-40, -40, 400, 540, B.main, { r: 44 }),
    card(40, 120, 284, 290),
    text(64, 138, 200, 18, [P('PERSONA', 11, 600, B.deep)], { ls: 2 }),
    tile(64, 166, 72, B.pink, 18),
    spriteIn(m.archer, 68, 170, 64),
    text(152, 168, 168, 30, [W('2학년 김성결', 20, 800, B.text)]),
    ...chip(152, 204, 80, 24, B.surface, [W('가상 인물', 12, 600, B.sub)]),
    ...header('STAGE 02 · PLAYER', '누구를 위한 앱인가', 404, 480),
    text(424, 132, 150, 18, [W('기존 방식', 12, 600, B.sub)]),
    text(584, 132, 140, 18, [W('좋은 점', 12, 600, B.sub)]),
    text(736, 132, 150, 18, [W('아쉬운 점', 12, 600, B.sub)]),
  ];
  facts.forEach(([t, color], i) => {
    const y = 258 + i * 46;
    els.push(tile(64, y + 4, 28, color, 8), text(104, y, 210, 36, [W(t, 15, 500, B.text)]));
  });
  rows.forEach(([a, b, c], i) => {
    const y = 158 + i * 72, ours = i === 3;
    const fg = ours ? '#FFFFFF' : B.text;
    els.push(
      card(404, y, 492, 60, { fill: ours ? B.deep : B.bg }),
      text(424, y, 150, 60, [W(a, 15, 700, fg)]),
      text(584, y, 142, 60, [W(b, 14, 500, fg)], { lineH: 1.3 }),
      text(736, y, 152, 60, [W(c, 14, 500, ours ? '#FFFFFF' : B.sub)], { lineH: 1.3 }),
    );
  });
  els.push(...footer(3, 404));
  return { bg: B.bg, els };
}

// 04 IDEA
function s04(m) {
  const p = phone(m.quiz, 690, 64, 410);
  const steps = [['01', '공격 선택', B.main], ['02', '문제 출제', B.pink], ['03', '정답이면 피해', B.teal]];
  const points = [['어려운 문제일수록 강한 공격', B.pink], ['틀린 문제는 다시 출제', B.sky], ['시험 전날엔 D-day 보스', B.main]];
  const els = [rect(612, -40, 420, 620, B.main, { r: 44 }), p.el, ...header('STAGE 03 · IDEA', '공격 = 문제 풀이', 64, 500)];
  steps.forEach(([n, t, color], i) => {
    const x = 64 + i * 176;
    els.push(
      card(x, 140, 150, 118),
      ...chip(x + 16, 156, 44, 26, color, [P(n, 12, 700, '#FFFFFF')]),
      text(x + 16, 198, 124, 44, [W(t, 17, 700, B.text)], { lineH: 1.25 }),
    );
    if (i < 2) els.push(oval(x + 151, 187, 24, 24, B.surface), tri(x + 159, 193, 9, 12, B.deep));
  });
  points.forEach(([t, color], i) => {
    const y = 288 + i * 56;
    els.push(card(64, y, 502, 46), tile(76, y + 9, 28, color, 8), text(118, y, 440, 46, [W(t, 15, 600, B.text)]));
  });
  els.push(...footer(4, 64, 566));
  return { bg: B.bg, els };
}

// 05 FEATURES
function s05() {
  const cols = [
    ['P0', '필수', ['로그인 · 캐릭터 생성', '시험 등록 · D-day', '문제은행 100문제', '턴제 퀴즈 전투', '레벨업 · 스탯 분배', '스테이지 · 오답 노트'], true],
    ['P1', '중요', ['오답 복습 출제', 'AI 맞춤 해설', 'D-day 보스', '출석 보너스'], false],
    ['P2', '선택', ['장비', '월드 2', '알림', '시험 일정 연동'], false],
  ];
  const els = [...header('STAGE 04 · FEATURES', '주요 기능과 우선순위')];
  cols.forEach(([p, label, items, hot], i) => {
    const x = 64 + i * 284, fg = hot ? '#FFFFFF' : B.text;
    els.push(
      card(x, 136, 264, 330, { fill: hot ? B.deep : B.bg }),
      text(x + 24, 156, 60, 36, [P(p, 26, 800, hot ? '#FFFFFF' : [B.deep, B.pink, B.teal][i])]),
      text(x + 80, 160, 120, 30, [W(label, 16, 700, fg)]),
      line(x + 24, 200, x + 240, 200, hot ? '#7F83F5' : B.line, 1),
    );
    items.forEach((t, j) => {
      const y = 214 + j * 40;
      els.push(
        rect(x + 24, y + 8, 18, 18, hot ? '#FFFFFF' : B.surface, { r: 6, line: hot ? null : B.line }),
        text(x + 24, y + 8, 18, 18, [P('✓', 11, 700, hot ? B.deep : B.main)], { align: 'center' }),
        text(x + 54, y, 200, 34, [W(t, 15, 500, fg)]),
      );
    });
  });
  els.push(...footer(5));
  return { bg: B.bg, els };
}

// 06 SCENARIO: four screens drawn as simple phone cards
function s06(m) {
  const els = [...header('STAGE 05 · SCENARIO', '화면으로 보는 사용자 시나리오')];
  const Y = 124, H = 284, Wd = 196;
  const frame = (x) => [card(x, Y, Wd, H, { r: 22 }), rect(x + 78, Y + 8, 40, 5, B.line, { r: 3 })];
  const cap = [['1', '시작', '시험과 시험일을 등록한다'], ['2', '입장', '스테이지를 골라 전투를 시작한다'], ['3', '공격', '문제를 맞혀 피해를 준다'], ['4', '성장', '레벨업하고 스탯을 올린다']];
  // 1 exam registration
  let x = 64, cx = x + 16;
  els.push(
    ...frame(x),
    text(cx, Y + 20, 164, 22, [W('시험 등록', 15, 800, B.text)]),
    text(cx, Y + 50, 164, 16, [W('시험 종류', 11, 600, B.sub)]),
    ...chip(cx, Y + 68, 78, 28, B.deep, [W('토익', 12, 700, '#FFFFFF')], { r: 8 }),
    ...chip(cx + 86, Y + 68, 78, 28, B.surface, [W('정처기', 12, 600, B.text)], { r: 8 }),
    text(cx, Y + 106, 164, 16, [W('시험일', 11, 600, B.sub)]),
    rect(cx, Y + 124, 164, 32, B.surface, { r: 8 }),
    text(cx + 10, Y + 124, 150, 32, [W('12월 20일 · D-38', 13, 700, B.text)]),
    text(cx, Y + 164, 164, 16, [W('목표 레벨', 11, 600, B.sub)]),
    rect(cx, Y + 182, 164, 32, B.surface, { r: 8 }),
    text(cx + 10, Y + 182, 150, 32, [P('Lv.10', 13, 700, B.text)]),
    ...chip(cx, Y + 232, 164, 34, B.deep, [W('등록하기', 13, 700, '#FFFFFF')], { r: 10 }),
  );
  // 2 world map
  x = 276; cx = x + 16;
  els.push(...frame(x), text(cx, Y + 20, 164, 22, [W('월드 1 · 초원', 15, 800, B.text)]));
  [['STAGE 1 · 클리어', 'done'], ['STAGE 2 · 클리어', 'done'], ['STAGE 3 · 도전하기', 'now'], ['STAGE 4 · 잠김', 'lock'], ['STAGE 5 · 잠김', 'lock'], ['BOSS · 잠김', 'lock']].forEach(([t, s], i) => {
    const y = Y + 52 + i * 36;
    const fill = s === 'now' ? B.deep : s === 'done' ? '#E5F8F1' : B.surface;
    const color = s === 'now' ? '#FFFFFF' : s === 'done' ? '#1F6B53' : B.sub;
    els.push(rect(cx, y, 164, 30, fill, { r: 8 }), text(cx + 12, y, 150, 30, [W(t, 12, s === 'lock' ? 500 : 700, color)]));
  });
  // 3 battle quiz
  x = 488; cx = x + 16;
  els.push(
    ...frame(x),
    tile(cx, Y + 18, 30, B.surface, 8), spriteIn(m.slime, cx + 3, Y + 21, 24),
    text(cx + 38, Y + 18, 120, 30, [W('슬라임 Lv.3', 14, 800, B.text)]),
    rect(cx, Y + 58, 164, 40, B.surface, { r: 8 }),
    text(cx + 10, Y + 58, 150, 40, [P('She ___ here since 2020.', 12, 600, B.text)]),
  );
  ['works', 'has worked', 'worked', 'working'].forEach((c, i) => {
    const y = Y + 108 + i * 30, on = c === 'has worked';
    els.push(
      rect(cx, y, 164, 26, on ? '#E5F8F1' : B.bg, { r: 8, line: on ? B.teal : B.line }),
      text(cx + 12, y, 150, 26, [P(c, 12, on ? 700 : 500, on ? '#1F6B53' : B.text)]),
    );
  });
  els.push(...chip(cx + 14, Y + 238, 136, 30, B.teal, [W('정답! 피해 24', 13, 800, B.text)]));
  // 4 level up
  x = 700; cx = x + 16;
  els.push(
    ...frame(x),
    text(cx, Y + 20, 164, 22, [{ t: 'LEVEL UP', font: 'Galmuri', size: 16, color: B.deep }], { align: 'center' }),
    text(cx, Y + 46, 164, 28, [P('Lv.4 → Lv.5', 18, 800, B.text)], { align: 'center' }),
    ...chip(cx + 27, Y + 80, 110, 24, B.surface, [W('스탯 포인트 3', 12, 700, B.deep)]),
  );
  [['체력', '120'], ['공격력', '16'], ['방어력', '9'], ['민첩', '6']].forEach(([n, v], i) => {
    const y = Y + 116 + i * 38;
    els.push(
      text(cx, y, 70, 30, [W(n, 13, 600, B.text)]),
      text(cx + 70, y, 60, 30, [P(v, 14, 700, B.text)]),
      ...chip(cx + 136, y + 3, 26, 24, B.deep, [P('+', 14, 700, '#FFFFFF')], { r: 7 }),
    );
  });
  cap.forEach(([n, t, d], i) => {
    const x0 = 64 + i * 212;
    els.push(
      ...chip(x0, 420, 26, 26, B.deep, [P(n, 12, 700, '#FFFFFF')]),
      text(x0 + 34, 420, 160, 26, [W(t, 15, 800, B.text)]),
      text(x0, 450, 196, 22, [W(d, 13, 500, B.sub)]),
    );
  });
  els.push(...footer(6));
  return { bg: B.bg, els };
}

// 07 SCREEN FLOW
function s07() {
  const els = [...header('STAGE 06 · SCREEN FLOW', '화면 구성과 전환 흐름')];
  const flow = [['로그인', 110], ['캐릭터 생성', 130], ['시험 등록', 120], ['하단 탭 3개', 140]];
  let x = 64;
  flow.forEach(([t, w], i) => {
    const last = i === flow.length - 1;
    els.push(...chip(x, 136, w, 44, last ? B.deep : B.bg, [W(t, 15, 700, last ? '#FFFFFF' : B.text)], { r: 12, line: last ? null : B.line }));
    x += w;
    if (!last) { els.push(tri(x + 11, 151, 10, 14, B.main)); x += 34; }
  });
  const tabX = x - 70; // centre of the tab chip
  const cols = [
    ['학습 탭', B.pink, ['D-day 카드 · 시험 등록', '오답 노트', '문제 해설 · AI 해설']],
    ['전투 탭', B.main, ['스테이지 맵', '전투 = 퀴즈', '전투 결과 · 레벨업']],
    ['캐릭터 탭', B.teal, ['외형 · 레벨 · 골드', '스탯 레이더 차트', '스탯 포인트 분배']],
  ];
  els.push(line(tabX, 180, tabX, 202, B.line, 2), line(196, 202, 764, 202, B.line, 2));
  cols.forEach(([t, color, items], i) => {
    const cx = 64 + i * 284;
    els.push(
      line(cx + 132, 202, cx + 132, 222, B.line, 2),
      card(cx, 222, 264, 244),
      tile(cx + 20, 240, 40, color, 12),
      text(cx + 72, 240, 180, 40, [W(t, 18, 800, B.text)]),
    );
    items.forEach((it, j) => {
      const y = 296 + j * 52;
      els.push(rect(cx + 20, y, 224, 42, B.surface, { r: 10 }), text(cx + 36, y, 200, 42, [W(it, 14, 600, B.text)]));
    });
  });
  els.push(...footer(7));
  return { bg: B.bg, els };
}

// 09 LEVEL UP
function s09() {
  const nums = [['+10 EXP', '정답 1개당'], ['LV x 100', '다음 레벨까지 필요한 EXP'], ['+3 POINT', '레벨업마다 받는 스탯 포인트']];
  const stats = [['체력 +10', '최대 HP', B.pink], ['공격력 +2', '정답 시 주는 피해', B.main], ['방어력 +2', '받는 피해 감소', B.teal], ['민첩 +1', '선공 · 회피율', B.sky]];
  const els = [...header('STAGE 08 · LEVEL UP', '맞힌 만큼 강해지는 성장 규칙')];
  nums.forEach(([n, d], i) => {
    const x = 64 + i * 284, hot = i === 0;
    els.push(
      card(x, 134, 264, 112, { fill: hot ? B.deep : B.bg }),
      text(x + 24, 150, 230, 44, [P(n, 30, 800, hot ? '#FFFFFF' : B.deep)]),
      text(x + 24, 198, 230, 28, [W(d, 14, 500, hot ? '#FFFFFF' : B.sub)]),
    );
  });
  els.push(text(64, 272, 400, 28, [W('스탯 포인트 1개를 쓰면', 17, 800, B.text)]));
  stats.forEach(([n, d, color], i) => {
    const x = 64 + i * 212;
    els.push(
      card(x, 312, 196, 150),
      tile(x + 20, 330, 40, color, 12),
      text(x + 20, 384, 170, 32, [W(n, 20, 800, B.text)]),
      text(x + 20, 418, 170, 24, [W(d, 13, 500, B.sub)]),
    );
  });
  els.push(...footer(9));
  return { bg: B.bg, els };
}

// 10 TECH
function s10() {
  const stack = [['앱', 'Flutter · Dart', B.main], ['상태관리', 'Riverpod', B.pink], ['화면전환', 'go_router', B.teal], ['백엔드', 'Firebase', B.sky], ['AI 해설', 'Gemini', B.deep]];
  const store = [['questions', '문제은행'], ['monsters · stages', '전투 데이터'], ['users', '레벨 · 스탯 · 골드'], ['users 하위', '시험 · 오답 · 전투 기록']];
  const els = [
    rect(600, -40, 440, 620, B.main, { r: 44 }),
    ...header('STAGE 09 · TECH', '기술 스택과 데이터 구조', 64, 500),
    text(84, 132, 100, 18, [W('영역', 12, 600, B.sub)]),
    text(244, 132, 100, 18, [W('기술', 12, 600, B.sub)]),
    text(636, 64, 260, 40, [P('FIRESTORE', 26, 800, '#FFFFFF')], { ls: 1 }),
  ];
  stack.forEach(([a, b, color], i) => {
    const y = 158 + i * 60;
    els.push(card(64, y, 496, 50), tile(78, y + 11, 28, color, 8), text(120, y, 120, 50, [W(a, 15, 700, B.text)]), text(244, y, 300, 50, [P(b, 15, 600, B.deep)]));
  });
  store.forEach(([a, b], i) => {
    const y = 120 + i * 86;
    els.push(card(636, y, 268, 72, { shadow: false }), text(656, y + 10, 240, 26, [P(a, 15, 700, B.text)]), text(656, y + 38, 240, 24, [W(b, 13, 500, B.sub)]));
  });
  els.push(...footer(10, 64, 560));
  return { bg: B.bg, els };
}

// 11 PARTY
function s11(m) {
  const players = [
    ['PLAYER A', '학습 파트 · [이름]', ['로그인', '시험 등록 · D-day 카드', '문제은행 구축', '퀴즈 출제 · 채점 · 해설 위젯', '오답 노트 · 복습 출제', 'AI 맞춤 해설'], m.mage, false],
    ['PLAYER B', '게임 파트 · [이름]', ['앱 뼈대 · 화면 전환', '캐릭터 생성 · 화면', '레벨업 · 스탯 분배', '턴제 전투', '스테이지 맵 · 월드 보스', '시험 D-day 보스'], m.knight, true],
  ];
  const els = [...header('STAGE 10 · PARTY', '팀원별 역할 분담')];
  players.forEach(([tag, part, items, sp, hot], i) => {
    const x = i ? 536 : 64, fg = hot ? '#FFFFFF' : B.text;
    els.push(
      card(x, 132, 360, 334, { fill: hot ? B.deep : B.bg }),
      tile(x + 24, 152, 56, hot ? B.light : B.pink, 16),
      spriteIn(sp, x + 28, 156, 48),
      text(x + 96, 154, 240, 22, [{ t: tag, font: 'Galmuri', size: 14, color: hot ? '#FFFFFF' : B.deep }]),
      text(x + 96, 178, 250, 28, [W(part, 18, 800, fg)]),
    );
    items.forEach((t, j) => {
      const y = 228 + j * 38;
      els.push(rect(x + 26, y + 12, 8, 8, hot ? '#FFFFFF' : B.main, { r: 2 }), text(x + 46, y, 300, 32, [W(t, 14, 500, fg)]));
    });
  });
  els.push(
    card(430, 262, 100, 70, { fill: B.surface, shadow: false }),
    text(430, 268, 100, 40, [W('퀴즈 결과\n전달', 12, 700, B.deep)], { align: 'center', lineH: 1.3 }),
    tri(472, 310, 12, 14, B.deep),
    ...footer(11),
  );
  return { bg: B.bg, els };
}

// 12 QUEST LOG
function s12() {
  const cols = [[64, 120, '기간'], [184, 170, 'A 학습'], [354, 160, 'B 게임'], [514, 130, '공통']];
  const rows = [
    ['11/9~11/15', '기획 PPT · 영상', '기획 PPT · 영상', '기획안 제출'],
    ['11/16~11/22', '로그인 · 문제은행', '앱 뼈대 · 캐릭터', '연결 규칙 확정'],
    ['11/23~11/29', '시험 등록 · 퀴즈', '턴제 전투', '피드백 반영'],
    ['11/30~12/6', '오답 노트 · AI 해설', '성장 · 스테이지', '1차 통합'],
    ['12/7~12/12', '버그 수정 · 시연 영상', 'D-day 보스', '통합 테스트'],
    ['12/13', '최종 점검', '최종 점검', '최종 제출'],
  ];
  const els = [...header('STAGE 11 · QUEST LOG', '개발 일정과 테스트 계획'), rect(64, 128, 580, 32, B.surface, { r: 8 })];
  cols.forEach(([x, w, t]) => els.push(text(x + 14, 128, w - 14, 32, [W(t, 13, 700, B.text)])));
  rows.forEach((r, i) => {
    const y = 168 + i * 48, last = i === rows.length - 1;
    els.push(card(64, y, 580, 42, { fill: last ? B.deep : B.bg, r: 10 }));
    r.forEach((t, j) => {
      const [x, w] = cols[j];
      const fg = last ? '#FFFFFF' : j === 0 ? B.deep : B.text;
      els.push(text(x + 14, y, w - 18, 42, [j === 0 ? P(t, 13, 600, fg) : W(t, 13, j === 3 ? 700 : 500, fg)]));
    });
  });
  els.push(
    card(668, 128, 228, 330, { fill: B.deep }),
    text(692, 146, 180, 40, [P('TEST', 26, 800, '#FFFFFF')], { ls: 1 }),
  );
  ['전투 계산 단위 테스트', '전체 흐름 테스트', '문제은행 교차 검수'].forEach((t, i) => {
    const y = 202 + i * 82;
    els.push(card(684, y, 196, 68, { shadow: false }), ...chip(698, y + 21, 26, 26, [B.pink, B.teal, B.sky][i], [P(String(i + 1), 12, 700, B.text)]), text(734, y, 140, 68, [W(t, 14, 700, B.text)], { lineH: 1.3 }));
  });
  els.push(...footer(12));
  return { bg: B.bg, els };
}

// 13 GOAL
function s13() {
  const goods = [['시작이 쉬워진다', '게임을 켜면 공부 시작', B.main], ['약점이 반복된다', '틀린 문제가 다시 나옴', B.pink], ['목표가 보인다', 'D-day 보스가 목표', B.teal]];
  const risks = [['오답이 이어져 전투가 막힘', '방어 · 포션, 초반 몬스터는 약하게'], ['찍기만 하고 해설을 안 읽음', '해설 2초 표시, 복습 문제로 재확인'], ['기출 문제 저작권', '문제를 직접 제작']];
  const els = [...header('FINAL STAGE · GOAL', '기대 효과와 리스크 대응')];
  goods.forEach(([t, d, color], i) => {
    const x = 64 + i * 284;
    els.push(card(x, 128, 264, 96), tile(x + 20, 156, 40, color, 12), text(x + 74, 146, 180, 28, [W(t, 17, 800, B.text)]), text(x + 74, 176, 180, 26, [W(d, 14, 500, B.sub)]));
  });
  els.push(text(84, 244, 200, 18, [W('리스크', 12, 600, B.sub)]), text(484, 244, 200, 18, [W('대응', 12, 600, B.sub)]));
  risks.forEach(([r, a], i) => {
    const y = 268 + i * 52;
    els.push(card(64, y, 832, 44, { r: 12 }), text(84, y, 380, 44, [W(r, 14, 700, B.text)]), text(484, y, 400, 44, [W(a, 14, 600, B.deep)]));
  });
  els.push(text(62, 428, 400, 48, [P('THANK YOU', 32, 800, B.deep)], { ls: 1 }), ...footer(13));
  return { bg: B.bg, els };
}

// ---------- renderers ----------
const PX = 96; // px per inch
const inch = (v) => v / PX;
const hex = (c) => c.replace('#', '');

function pptFace(run) {
  const w = run.weight ?? 400;
  if (run.font === 'Galmuri') return { fontFace: 'Galmuri11 Regular', bold: false }; // the font's legacy family name (name ID 1)
  const fam = run.font === 'Poppins' ? 'Poppins' : 'Pretendard';
  if (w >= 800) return { fontFace: `${fam} ExtraBold`, bold: false };
  if (w >= 700) return { fontFace: fam, bold: true };
  if (w >= 600) return { fontFace: `${fam} SemiBold`, bold: false };
  if (w >= 500) return { fontFace: `${fam} Medium`, bold: false };
  return { fontFace: fam, bold: false };
}

function toPptx(slides, file) {
  const pptx = new PptxGenJS();
  pptx.layout = 'LAYOUT_16x9';
  for (const s of slides) {
    const slide = pptx.addSlide();
    slide.background = { color: hex(s.bg) };
    if (s.notes) slide.addNotes(s.notes);
    for (const e of s.els) {
      const box = { x: inch(e.x), y: inch(e.y), w: inch(e.w), h: inch(e.h) };
      if (e.type === 'rect' || e.type === 'oval') {
        slide.addShape(e.type === 'oval' ? pptx.ShapeType.ellipse : (e.r ? pptx.ShapeType.roundRect : pptx.ShapeType.rect), {
          ...box,
          fill: { color: hex(e.fill), transparency: e.alpha ? 100 - e.alpha : 0 },
          line: e.line ? { color: hex(e.line), width: (e.lineW ?? 1) * 0.75 } : { type: 'none' },
          rectRadius: e.r ? inch(e.r) : undefined,
          shadow: e.shadow ? { type: 'outer', blur: 12, offset: 4, angle: 90, color: '1E1E2F', opacity: 0.12 } : undefined,
        });
      } else if (e.type === 'tri') {
        slide.addShape(pptx.ShapeType.triangle, { x: inch(e.x + (e.w - e.h) / 2), y: inch(e.y + (e.h - e.w) / 2), w: inch(e.h), h: inch(e.w), rotate: 90, fill: { color: hex(e.fill) }, line: { type: 'none' } });
      } else if (e.type === 'line') {
        slide.addShape(pptx.ShapeType.line, { x: inch(e.x1), y: inch(e.y1), w: inch(e.x2 - e.x1), h: inch(e.y2 - e.y1), line: { color: hex(e.color), width: e.wpx * 0.75 } });
      } else if (e.type === 'img') {
        slide.addImage({ path: e.src, ...box });
      } else if (e.type === 'text') {
        slide.addText(
          e.runs.map((r) => ({ text: r.t, options: { ...pptFace(r), fontSize: r.size * 0.75, color: hex(r.color ?? '#000000') } })),
          { ...box, margin: 0, align: e.align ?? 'left', valign: e.valign ?? 'middle', charSpacing: e.ls ? e.ls * 0.75 : undefined, lineSpacingMultiple: e.lineH ?? 1.0, fit: 'none', wrap: true },
        );
      }
    }
  }
  return pptx.writeFile({ fileName: file });
}

function toHtml(s, file) {
  const fileUrl = (p) => 'file:///' + p.replace(/\\/g, '/');
  const els = s.els.map((e) => {
    if (e.type === 'line') {
      const len = Math.hypot(e.x2 - e.x1, e.y2 - e.y1), ang = Math.atan2(e.y2 - e.y1, e.x2 - e.x1);
      return `<div style="position:absolute;left:${e.x1}px;top:${e.y1}px;width:${len}px;height:${e.wpx}px;background:${e.color};transform-origin:0 0;transform:rotate(${ang}rad)"></div>`;
    }
    const pos = `position:absolute;left:${e.x}px;top:${e.y}px;width:${e.w}px;height:${e.h}px;`;
    if (e.type === 'rect' || e.type === 'oval') {
      return `<div style="${pos}background:${e.fill};opacity:${e.alpha ? e.alpha / 100 : 1};border-radius:${e.type === 'oval' ? '50%' : (e.r ?? 0) + 'px'};${e.line ? `box-shadow:inset 0 0 0 ${e.lineW ?? 1}px ${e.line};` : ''}${e.shadow ? 'box-shadow:0 4px 16px rgba(30,30,47,.12);' : ''}"></div>`;
    }
    if (e.type === 'tri') return `<div style="${pos}background:${e.fill};clip-path:polygon(0 0,100% 50%,0 100%)"></div>`;
    if (e.type === 'img') return `<img src="${fileUrl(e.src)}" style="${pos}${e.pixel ? 'image-rendering:pixelated;' : ''}">`;
    const runs = e.runs.map((r) => {
      const fam = r.font === 'Galmuri' ? "'Galmuri11'" : r.font === 'Poppins' ? "'Poppins'" : "'Pretendard'";
      return `<span style="font-family:${fam},'Pretendard',sans-serif;font-weight:${r.weight ?? 400};font-size:${r.size}px;color:${r.color}">${r.t.replace(/&/g, '&amp;').replace(/</g, '&lt;')}</span>`;
    }).join('');
    const jc = { left: 'flex-start', center: 'center', right: 'flex-end' }[e.align ?? 'left'];
    const ai = { top: 'flex-start', middle: 'center', bottom: 'flex-end' }[e.valign ?? 'middle'];
    return `<div style="${pos}display:flex;align-items:${ai};justify-content:${jc};text-align:${e.align ?? 'left'};white-space:pre-line;letter-spacing:${e.ls ?? 0}px;line-height:${e.lineH ?? 1.15}"><div>${runs}</div></div>`;
  }).join('\n');
  fs.writeFileSync(file, `<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/static/pretendard.min.css">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700;800&display=swap">
<style>@font-face{font-family:'Galmuri11';src:url('${fileUrl(GALMURI)}')}
html,body{margin:0;background:#888}#s{position:relative;width:960px;height:540px;overflow:hidden;background:${s.bg}}</style></head>
<body><div id="s">${els}</div></body></html>`);
}

(async () => {
  const hero = (id) => sprite(`hero_${id}_idle`, 130, 110, 6, `${id}.png`);
  const m = {
    battle: await phoneMock('battle_slime', '#111210'),
    map: await phoneMock('map', '#111210'),
    quiz: await phoneMock('quiz_slime', '#111210'),
    knight: await hero('knight_m'),
    mage: await hero('mage_f'),
    archer: await hero('archer_m'),
    slime: await sprite('slime', 112, 88, 4, 'slime.png'),
  };
  const [cover, battle] = slidesB(m);
  const deck = [cover, s02(m), s03(m), s04(m), s05(m), s06(m), s07(m), battle, s09(m), s10(m), s11(m), s12(m), s13(m)];
  const notes = JSON.parse(fs.readFileSync(path.join(ROOT, 'notes.json'), 'utf8'));
  deck.forEach((s, i) => { s.notes = notes[i]; });
  for (const f of fs.readdirSync(PREVIEW)) if (f.endsWith('.html')) fs.rmSync(path.join(PREVIEW, f));
  deck.forEach((s, i) => toHtml(s, path.join(PREVIEW, `${String(i + 1).padStart(2, '0')}.html`)));
  await toPptx(deck, path.join(ROOT, 'study_quest_proposal.pptx'));
  console.log(`built study_quest_proposal.pptx and ${deck.length} previews`);
})();
