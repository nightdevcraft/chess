// Графика App Store из кадров приложения: HTML + Playwright (Chromium) в
// точном размере, PNG без альфа-канала.
//
//   cd apps/chess/tool/store_art && npm ci && node render.mjs [slides|art|all|battle-preview]
//
// Обычно запускается из tool/make_screenshots.sh. Вход —
// store/appstore/_frames/ (кадры и manifest.json из
// test/shots/store_shots_test.dart, тег appstore). Выход:
//   store/appstore/<ru|en>/<устройство>/NN.png  — скриншоты;
//   store/appstore/header/header_5244x2950.png, header_3840x1646.png —
//     заголовок страницы (только картинка, без текста);
//   store/appstore/search/<ru|en>_3840x2560.png, _1920x1280.png —
//     картинка результатов поиска;
//   store/appstore/splash/splash_2752x1548.png — исходник экрана запуска
//     (tool/render_splash.sh делает из него JPEG для iOS и macOS).
//
// Оформление — как на слайдах RuStore (store/rustore_chess/*.jpg): заголовок
// Unbounded ExtraBold, вторая строка — акцент; подпись Onest; стикер; фон
// цвета темы со свечением сверху и тёмным низом; экран в скруглённой рамке с
// тонкой обводкой и тенью. iPhone Duo — с системной колонкой: кнопки в ней
// рисует приложение (кадр снят с шеллом), часы, Wi-Fi и батарею — этот файл.

import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = dirname(fileURLToPath(import.meta.url));
const app = resolve(here, '../..');
const out = join(app, 'store/appstore');
const frames = join(out, '_frames');
const work = join(out, '_html');
const fonts = join(here, 'node_modules/@fontsource');

const url = (p) => 'file://' + resolve(app, p);
const manifest = JSON.parse(readFileSync(join(frames, 'manifest.json'), 'utf8'));
const accent = manifest.accent;

/// Размер слайда Connect для устройства.
const kSlide = {
  iphone: [1206, 2622],
  ipad: [2064, 2752],
  'ipad-landscape': [2752, 2064],
  'duo-folded': [1398, 2034],
  'duo-unfolded': [2853, 2007],
  mac: [2880, 1800],
};

const fontCss = `
@font-face { font-family: Unbounded; font-weight: 800; src: url(file://${fonts}/unbounded/files/unbounded-cyrillic-800-normal.woff2) format('woff2'); unicode-range: U+0400-045F, U+0490-0491, U+04B0-04B1, U+2116; }
@font-face { font-family: Unbounded; font-weight: 800; src: url(file://${fonts}/unbounded/files/unbounded-latin-800-normal.woff2) format('woff2'); }
${[500, 600].map((w) => `
@font-face { font-family: Onest; font-weight: ${w}; src: url(file://${fonts}/onest/files/onest-cyrillic-${w}-normal.woff2) format('woff2'); unicode-range: U+0400-045F, U+0490-0491, U+04B0-04B1, U+2116; }
@font-face { font-family: Onest; font-weight: ${w}; src: url(file://${fonts}/onest/files/onest-latin-${w}-normal.woff2) format('woff2'); }`).join('')}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body { overflow: hidden; }
`;

/// Цвет темы ярче в [k] раз: свечение сверху, как на JPG RuStore (у «Ночи»
/// #0D1224 → #1B264C, у «Форума» #24170E → #4C301D).
function lift(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  const c = [n >> 16, (n >> 8) & 255, n & 255].map((v) => Math.min(255, Math.round(v * k)));
  return `rgb(${c.join(',')})`;
}

function background(hex) {
  return `radial-gradient(120% 70% at 30% 0%, ${lift(hex, 2.1)} 0%, ${hex} 62%),
    linear-gradient(180deg, transparent 55%, ${lift(hex, 0.75)} 100%), ${hex}`;
}

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const lines = (s) => esc(s).replace(/\n/g, '<br>');

/// Часы, Wi-Fi и батарея системной колонки iPhone Duo — в её статус-зоне.
function duoStatus(device, k) {
  const [l, t, r, b] = device.duo.status;
  const w = (r - l) * k;
  const icon = 15 * k;
  return `<div class="status" style="left:${l * k}px;top:${t * k}px;width:${w}px;height:${(b - t) * k}px;padding-top:${16 * k}px;gap:${7 * k}px">
    <div style="font:600 ${15.5 * k}px/1 Onest;letter-spacing:${-0.2 * k}px">9:41</div>
    <svg width="${icon * 1.2}" height="${icon}" viewBox="0 0 24 20"><path fill="#fff" d="M12 17.5l3-3.4a4.4 4.4 0 0 0-6 0zM5.6 10.3l2 2.2a6.4 6.4 0 0 1 8.8 0l2-2.2a9.4 9.4 0 0 0-12.8 0zM1.5 5.8l2 2.2a12.4 12.4 0 0 1 17 0l2-2.2a15.4 15.4 0 0 0-21 0z"/></svg>
    <svg width="${icon * 1.6}" height="${icon * 0.8}" viewBox="0 0 28 13"><rect x="0.5" y="0.5" width="23" height="12" rx="3.5" fill="none" stroke="#fff" stroke-opacity=".45"/><rect x="2" y="2" width="20" height="9" rx="2" fill="#fff"/><path d="M25.5 4.5v4a2 2 0 0 0 0-4z" fill="#fff" fill-opacity=".45"/></svg>
  </div>`;
}

/// Экран в рамке. [corners] — радиусы углов (лево-верх, право-верх,
/// право-низ, лево-низ): у сложенного Duo левый край — шарнир, прямой.
function frame(device, src, x, y, w, unit, corners) {
  const [ww, wh] = device.window;
  const h = (w * wh) / ww;
  const r = corners.map((c) => `${c * 44 * unit}px`).join(' ');
  const status = device.duo ? duoStatus(device, w / ww) : '';
  return `<div class="frame" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px;border-radius:${r};border:${1.5 * unit}px solid rgba(255,255,255,.12);box-shadow:0 ${16 * unit}px ${60 * unit}px rgba(0,0,0,.5)">
    <img src="${src}" style="width:100%;height:100%;display:block">${status}</div>`;
}

const baseCss = `
.slide { position: relative; overflow: hidden; }
.title { font-family: Unbounded; font-weight: 800; color: #fff; line-height: 1.16; }
.title em { font-style: normal; color: ${accent}; white-space: nowrap; }
.sub { font-family: Onest; font-weight: 500; color: #BCC0CC; line-height: 1.35; white-space: nowrap; }
.frame { position: absolute; overflow: hidden; background: #000; }
.status { position: absolute; display: flex; flex-direction: column; align-items: center; color: #fff; }
.sticker { position: absolute; object-fit: contain; }
`;

/// Уменьшает шрифт [el], пока текст не влезет по ширине (ни одно слово не
/// вылезает). Только после загрузки шрифтов: иначе мерится запасной шрифт.
/// [then] — раскладка после подгонки; конец — флаг готовности для снимка.
const fit = (then = '') => `<script>document.fonts.ready.then(() => {
for (const el of document.querySelectorAll('[data-fit]')) {
  const maxH = Number(el.dataset.maxh || 0);
  let size = parseFloat(getComputedStyle(el).fontSize);
  const min = size * 0.5;
  const over = () => el.scrollWidth > el.clientWidth + 1 || [...el.querySelectorAll('em')].some((e) => e.offsetWidth > el.clientWidth + 1) || (maxH && el.getBoundingClientRect().bottom > maxH);
  while (over() && size > min) { size *= 0.97; el.style.fontSize = size + 'px'; }
}
${then}
window.__ready = true;
});</script>`;

function slideHtml(device, slide, lang) {
  const [W, H] = kSlide[device.id];
  const [white, acc, sub] = slide[lang];
  const src = url(`store/appstore/_frames/${lang}/${device.id}/${slide.n}.png`);
  const sticker = url(slide.stickers[0]);
  const [ww, wh] = device.window;
  let body;
  if (!device.landscape) {
    // Телефон RuStore 1080 × 1920: поля 72, заголовок 80, стикер 300 справа
    // сверху, экран шириной 824 с 30 % высоты, обрезан низом.
    const u = W / 1080;
    const top = 0.3 * H;
    const w = Math.min(0.9 * W, Math.max(0.763 * W, (H * 1.03 - top) * (ww / wh)));
    const corners = device.duo ? [0, 1, 1, 0] : [1, 1, 1, 1];
    const stickerH = 300 * u;
    body = `
      <img class="sticker" src="${sticker}" style="right:${80 * u}px;top:${70 * u}px;height:${stickerH}px;max-width:${280 * u}px">
      <div style="position:absolute;left:${72 * u}px;top:${105 * u}px;width:${W - 72 * u - 80 * u - 290 * u}px">
        <div class="title" data-fit style="font-size:${80 * u}px">${esc(white)}<br><em>${esc(acc)}</em></div>
      </div>
      <div class="sub" data-fit style="position:absolute;left:${72 * u}px;top:var(--subtop);font-size:${36 * u}px;width:${W - 144 * u}px">${lines(sub)}</div>
      ${frame(device, src, (W - w) / 2, top, w, u, corners)}
      ${fit(`document.body.style.setProperty('--subtop', (document.querySelector('.title').getBoundingClientRect().bottom + ${24 * u}) + 'px');
        // Экран — не выше 30 % высоты и не ближе ${48} u к подписи.
        const f = document.querySelector('.frame');
        f.style.top = Math.max(${top}, document.querySelector('.sub').getBoundingClientRect().bottom + ${48 * u}) + 'px';`)}`;
  } else {
    // Планшет RuStore 2560 × 1440: стикер слева сверху (412), текст слева
    // внизу (заголовок 120, подпись 45), экран справа по центру.
    const u = H / 1440;
    const w = 0.6 * W;
    const h = (w * wh) / ww;
    const x = W - 98 * u - w;
    const col = x - 112 * u - 70 * u;
    body = `
      <img class="sticker" src="${sticker}" style="left:${112 * u}px;top:${130 * u}px;height:${412 * u}px;max-width:${col}px;object-position:left">
      <div style="position:absolute;left:${112 * u}px;bottom:${190 * u}px;width:${col}px">
        <div class="title" data-fit style="font-size:${120 * u}px">${esc(white)}<br><em>${esc(acc)}</em></div>
        <div class="sub" data-fit style="font-size:${45 * u}px;margin-top:${30 * u}px">${lines(sub)}</div>
      </div>
      ${frame(device, src, x, (H - h) / 2, w, u, [1, 1, 1, 1])}
      ${fit()}`;
  }
  return `<!doctype html><meta charset="utf-8"><style>${fontCss}${baseCss}</style>
    <body><div class="slide" style="width:${W}px;height:${H}px;background:${background(slide.background)}">${body}</div></body>`;
}

// --- Заголовок, поиск, экран запуска -------------------------------------

const board = JSON.parse(readFileSync(join(frames, 'art/board.json'), 'utf8'));
const night = manifest.slides[0].background;

/// Цвет краёв сцены: углы картинки — ровно он. Им же закрашены экран запуска
/// iOS и окно macOS под картинкой (kSplashBackground в lib/app/splash.dart).
const kEdge = '#05070F';

/// Доска с фигурами из кадра приложения: вырезка по прямоугольнику доски.
function boardImg(size, extra = '') {
  const [l, t, w, h] = board.rect;
  const k = size / w;
  return `<div style="position:relative;width:${size}px;height:${h * k}px;overflow:hidden;border-radius:${size * 0.035}px;${extra}">
    <img src="${url('store/appstore/_frames/art/board.png')}" style="position:absolute;left:${-l * k}px;top:${-t * k}px;width:${(760 * k)}px"></div>`;
}

/// Сцена заголовка: доска в лёгкой перспективе в центре, свечение темы под
/// ней, края уходят в темноту, низ затемнён. Без текста — название и иконку
/// App Store кладёт сам. [boardSize] — ширина доски, [tilt] — наклон.
function sceneHtml(W, H, boardSize, tilt) {
  return `<!doctype html><meta charset="utf-8"><style>${fontCss}
    body { width:${W}px; height:${H}px; background:#070A16; }
    .scene { position:absolute; inset:0; background: radial-gradient(55% 60% at 50% 46%, ${lift(night, 2.6)} 0%, ${night} 55%, #05070F 100%); }
    .board { position:absolute; left:50%; top:50%; transform: translate(-50%,-50%) perspective(${boardSize * 3}px) rotateX(${tilt}deg);
             filter: drop-shadow(0 ${boardSize * 0.05}px ${boardSize * 0.08}px rgba(0,0,0,.7)); }
    .vignette { position:absolute; inset:0; background:
       radial-gradient(72% 82% at 50% 45%, transparent 42%, ${kEdge} 76%),
       linear-gradient(180deg, transparent 58%, ${kEdge} 100%); }
    </style><body><div class="scene"></div><div class="board">${boardImg(boardSize)}</div><div class="vignette"></div><script>document.fonts.ready.then(() => { window.__ready = true; });</script></body>`;
}

/// Результаты поиска: слева персонаж, заголовок и подпись, справа экран
/// iPhone в рамке, обрезанный снизу.
function searchHtml(W, H, lang) {
  const slide = manifest.slides[0];
  const [white, acc, sub] = slide[lang];
  const u = H / 2560;
  const iphone = manifest.devices.find((d) => d.id === 'iphone');
  // Экран крупнее высоты слайда: низ обрезан краем.
  const fw = 1480 * u;
  return `<!doctype html><meta charset="utf-8"><style>${fontCss}${baseCss}</style>
    <body><div class="slide" style="width:${W}px;height:${H}px;background:${background(slide.background)}">
      <img class="sticker" src="${url(slide.stickers[0])}" style="left:${230 * u}px;top:${260 * u}px;height:${760 * u}px">
      <div style="position:absolute;left:${230 * u}px;top:${1130 * u}px;width:${1900 * u}px">
        <div class="title" data-fit style="font-size:${190 * u}px">${esc(white)}<br><em>${esc(acc)}</em></div>
        <div class="sub" style="font-size:${84 * u}px;margin-top:${50 * u}px">${lines(sub)}</div>
      </div>
      ${frame(iphone, url(`store/appstore/_frames/${lang}/iphone/01.png`), W - 300 * u - fw, 330 * u, fw, 2.2 * u, [1, 1, 1, 1])}
      ${fit()}
    </div></body>`;
}

/// Предпросмотр отдельно от готовых материалов. Заголовок без текста,
/// для поиска берём реальные доски из кадров взятия 09 и 10.
function battlePreview(W, H, lang) {
  const scale = W / 1600;
  const h = H / scale;
  const y = h * 0.44;
  const image = (path, x, top, size, style = '') =>
    `<img src="${url('assets/' + path + '.webp')}" style="position:absolute;left:${x-size/2}px;top:${top}px;width:${size}px;${style}">`;
  const scenery = ['forum', 'forest'].map((id, i) =>
    `<div style="position:absolute;inset:0;background:url('${url('assets/backdrops/' + id + '.webp')}') ${i ? 'right' : 'left'} center / 62% 100% no-repeat;
    mask-image:linear-gradient(to right,${i ? 'transparent 40%,black 60%' : 'black 40%,transparent 60%'});"></div>`).join('');
  const sparks = Array.from({length: 120}, (_, i) => {
    const x = (i * 197) % 1600;
    const r = 1 + i % 4;
    const color = x < 800 ? '#ffcf77' : '#9dffc5';
    return `<i style="position:absolute;left:${x}px;top:${(i*i*31+71)%h}px;width:${r}px;height:${r}px;border-radius:50%;background:${color};box-shadow:0 0 9px 2px ${color};opacity:${0.25 + i%6/10}"></i>`;
  }).join('');
  const backdrop = `${scenery}<div style="position:absolute;inset:0;background:linear-gradient(#05081399, transparent 37%,#080d1999 72%,#05070f 100%),linear-gradient(90deg,#50200755,#14060922 40%,#002b2755)"></div>`;
  const board = `<div style="position:absolute;left:800px;top:${y+165}px;width:2600px;height:930px;
    transform:translateX(-50%) perspective(1400px) rotateX(63deg);transform-origin:center top;
    background:linear-gradient(90deg,#ff953354,#13182b00,#37e3c054),
      repeating-conic-gradient(#796e62 0 25%,#292431 0 50%) center/310px 310px;
    mask-image:linear-gradient(transparent,black 16%)"></div>
    <div style="position:absolute;inset:0;background:linear-gradient(transparent 62%,#070915 100%)"></div>`;
  const character = (side, role, x, size, flip = false) => image('armies/' + side + '/' + role,
    x, y + 230 - size, size, `transform:scaleX(${flip ? -1 : 1});filter:drop-shadow(0 13px 10px #000b) drop-shadow(0 0 6px #ffe2a855)`);
  const clash = (x, color) => `<svg width="450" height="420" viewBox="0 0 450 420" style="position:absolute;left:${x-225}px;top:${y-180}px;filter:drop-shadow(0 0 7px ${color})">
    <path d="M118 87 Q278 127 387 360 Q253 149 118 87" fill="#fffada"/>
    <path d="M102 304 Q225 232 348 49 Q251 233 102 304" fill="${color}"/>
    <path d="M250 115L257 182L305 161L264 194L320 204L261 205L272 252L247 211L180 245L233 200L186 177L240 186Z" fill="#fffadd"/>
    ${Array.from({ length: 28 }, (_, i) => `<path transform="translate(250 195) rotate(${i * 137})" d="M0 ${32+i%6*12}l3 ${9+i%5*6} -5 5Z" fill="${color}"/>`).join('')}
  </svg>`;
  const hero = () => board + sparks +
    character('romans','black_bishop', 505, 470, true) + character('romans','white_pawn', 245, 505) +
    character('elves','black_bishop', 1360, 480) + character('elves','white_pawn', 1065, 490) +
    image('armies/staunton/white_king', 800, y-305, 580, 'filter:drop-shadow(0 18px 14px #000b) drop-shadow(0 0 36px #ffcf80aa)') +
    clash(346, '#ffb042') + clash(1175, '#aaffdc');
  // Кадр 402 × 720, доска начинается в (8, 146), сторона 386.
  const search = () => {
    const ru = lang === 'ru';
    const cards = ['09','10'].map((n,i) => {
      const color = i ? '#9aebc4' : '#ffcb79';
      const title = manifest.slides.find(s => s.n === (i ? '03' : '02'))[lang].slice(0,2).join(' ');
      return `<div style="position:absolute;left:${i?851:109}px;top:270px;transform:rotate(${i?3:-3}deg)">
        <div style="width:640px;height:640px;position:relative;overflow:hidden;border-radius:24px;box-shadow:0 22px 40px #0009;outline:3px solid ${color}aa">
          <img src="${url('store/appstore/_frames/'+lang+'/iphone/'+n+'.png')}" style="position:absolute;width:${402 * 640 / 386}px;left:${-8 * 640 / 386}px;top:${-146 * 640 / 386}px">
        </div></div>
        <div style="position:absolute;left:${i?851:109}px;top:960px;width:640px;text-align:center;color:${color};font:800 43px Unbounded">${esc(title)}</div>`;
    }).join('');
    return `<div style="position:absolute;inset:0;background:linear-gradient(#04060de6, #06080d33 60%,#04060d)"></div>${sparks}
      <div style="position:absolute;top:66px;width:100%;text-align:center;font:800 95px Unbounded;color:#fff4dc;text-shadow:0 6px 16px #0009">${ru?'Шахматы':'Chess'}</div>${cards}`;
  };
  return `<!doctype html><meta charset="utf-8"><style>${fontCss}</style><body style="width:100vw;height:100vh;background:#05070f">
    <div style="width:1600px;height:${h}px;overflow:hidden;position:relative;transform-origin:top left;transform:scale(${scale})">
      ${backdrop}${lang ? search() : hero()}
    </div><script>document.fonts.ready.then(() => {window.__ready=true})</script></body>`;
}

// --- Запуск -----------------------------------------------------------------

async function shoot(browser, html, W, H, file) {
  mkdirSync(work, { recursive: true });
  mkdirSync(dirname(file), { recursive: true });
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  const htmlFile = join(work, 'page.html');
  writeFileSync(htmlFile, html);
  await page.goto('file://' + htmlFile);
  await page.waitForFunction(() => window.__ready === true);
  await page.waitForFunction(() => [...document.images].every((i) => i.complete && i.naturalWidth > 0));
  await page.screenshot({ path: file, clip: { x: 0, y: 0, width: W, height: H } });
  await page.close();
  // Connect не принимает PNG с альфа-каналом.
  execFileSync('magick', [file, '-alpha', 'off', '-define', 'png:color-type=2', file]);
  console.log('  ' + file.slice(app.length + 1));
}

const what = process.argv[2] ?? 'all';
const browser = await chromium.launch();
try {
  if (what === 'battle-preview') {
    for (const [w, h] of [[5244, 2950], [3840, 1646]]) {
      await shoot(browser, battlePreview(w, h), w, h, join(out, 'preview/header_' + w + '.png'));
    }
    for (const lang of ['ru', 'en']) {
      await shoot(browser, battlePreview(3840, 2560, lang), 3840, 2560, join(out, 'preview/search_' + lang + '.png'));
    }
  }
  if (what === 'all' || what === 'slides') {
    for (const device of manifest.devices) {
      for (const lang of ['ru', 'en']) {
        for (const slide of manifest.slides) {
          const [W, H] = kSlide[device.id];
          await shoot(browser, slideHtml(device, slide, lang), W, H, join(out, lang, device.id, `${slide.n}.png`));
        }
      }
    }
  }
  if (what === 'all' || what === 'art') {
    await shoot(browser, sceneHtml(5244, 2950, 1900, 22), 5244, 2950, join(out, 'header/header_5244x2950.png'));
    await shoot(browser, sceneHtml(3840, 1646, 1120, 22), 3840, 1646, join(out, 'header/header_3840x1646.png'));
    for (const lang of ['ru', 'en']) {
      await shoot(browser, searchHtml(3840, 2560, lang), 3840, 2560, join(out, `search/${lang}_3840x2560.png`));
      await shoot(browser, searchHtml(1920, 1280, lang), 1920, 1280, join(out, `search/${lang}_1920x1280.png`));
    }
    // Экран запуска: та же сцена, перекомпонованная под обрезку aspect fill.
    // На iPhone в портрете видна средняя четверть ширины (712 из 2752 px) —
    // доска уже неё; на Mac и iPad в альбоме видна вся высота.
    await shoot(browser, sceneHtml(2752, 1548, 660, 14), 2752, 1548, join(out, 'splash/splash_2752x1548.png'));
  }
} finally {
  await browser.close();
  rmSync(work, { recursive: true, force: true });
}
