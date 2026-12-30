// Panels, buttons and small signs for the menus: cream paper, navy ink, enamel colours. Everything stretches by its middle.
import { writeFileSync } from 'node:fs'; import { Img, mix, hex } from './px.mjs';
const INK = '#2b2b44', PAPER = '#fff6e2', LIGHT = '#fffdf4', SHADE = '#f0dfbe', DEEP = '#d9c49c', C = { paper: '#f7e8c8', teal: '#1f9aa3', coral: '#e2574f', gold: '#f2bc52', green: '#5fa34c', blue: '#3f86c9', plum: '#7a4a9c', dark: '#3d3f5f' };
const o = new Img(256, 256), at = {}; let X = 0, Y = 0, H = 0;
const put = (name, im, m) => { if (X + im.w > 256) { X = 0; Y += H + 1; H = 0; } o.blit(im, X, Y); at[name] = [X, Y, im.w, im.h, ...(m || [])]; X += im.w + 1; H = Math.max(H, im.h); };
const round = (w, h, fill, edge, r = 2) => { const i = new Img(w, h, fill); i.box(0, 0, w, h, edge); const cut = r === 3 ? [[0, 0], [1, 0], [2, 0], [0, 1], [0, 2]] : r === 2 ? [[0, 0], [1, 0], [0, 1]] : [[0, 0]], ink = r === 3 ? [[1, 1], [2, 1], [1, 2]] : r === 2 ? [[1, 1]] : [];
  for (const [fx, fy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) { const p = ([x, y]) => [fx ? w - 1 - x : x, fy ? h - 1 - y : y]; for (const q of ink) i.set(...p(q), edge); for (const q of cut) i.clear(...p(q)); } return i; };
const shadow = (im, d = 2, c = [20, 18, 40, 110]) => { const n = new Img(im.w, im.h + d); for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) if (im.a(x, y)) n.set(x, y + d, c); n.blit(im, 0, 0); return n; };
// a sheet of paper
{ const p = round(24, 24, PAPER, INK, 3); p.hl(3, 20, 1, LIGHT); p.vl(1, 3, 20, LIGHT); p.hl(3, 20, 22, SHADE); p.vl(22, 3, 20, SHADE); p.hl(2, 21, 21, SHADE); put('panel', shadow(p), [6, 6, 6, 8]); }
{ const p = round(16, 16, SHADE, DEEP, 1); p.hl(1, 14, 1, mix(SHADE, DEEP, 0.55)); put('inset', p, [4, 4, 4, 4]); }
{ const p = round(16, 16, mix(PAPER, SHADE, 0.35), DEEP, 2); p.hl(2, 13, 1, LIGHT); put('card', p, [4, 4, 4, 4]); }
{ const p = round(16, 16, '#fff1c9', '#b9803a', 2); p.box(1, 1, 14, 14, '#f2bc52'); p.set(1, 1, '#b9803a').set(14, 1, '#b9803a').set(1, 14, '#b9803a').set(14, 14, '#b9803a'); put('card_on', p, [4, 4, 4, 4]); }
{ const p = round(16, 16, '#e4d6bd', '#c9b691', 2); put('card_off', p, [4, 4, 4, 4]); }
// signs for the top of the screen
{ const p = round(16, 15, [43, 43, 68, 232], INK, 2); p.hl(2, 13, 1, '#5a5d86'); put('chip', p, [5, 4, 5, 4]); }
{ const p = round(16, 15, '#fff6e2', INK, 2); p.hl(2, 13, 13, DEEP); p.hl(2, 13, 1, LIGHT); put('chip_light', p, [5, 4, 5, 4]); }
{ const p = round(12, 12, [35, 33, 62, 240], '#14121f', 2); put('tip', p, [4, 4, 4, 4]); }
// buttons: a lip at the bottom that goes flat when pressed
for (const [n, c] of Object.entries(C)) {
  const lip = mix(c, INK, 0.42), top = mix(c, '#ffffff', n === 'paper' ? 0.75 : 0.34), b = round(16, 18, c, INK, 2); b.rect(1, 14, 14, 3, lip); b.set(1, 16, INK).set(14, 16, INK); b.hl(2, 13, 1, top); b.set(1, 2, top); put(n, b, [5, 5, 5, 7]);
  const d = new Img(16, 18), e = round(16, 16, mix(c, INK, 0.12), INK, 2); e.hl(2, 13, 1, lip); e.hl(2, 13, 14, mix(c, '#ffffff', 0.12)); d.blit(e, 0, 2); put(n + '_in', d, [5, 7, 5, 5]); }
{ const b = round(16, 18, '#cfc4ae', '#7d7a86', 2); b.rect(1, 14, 14, 3, '#a89f8f'); b.set(1, 16, '#7d7a86').set(14, 16, '#7d7a86'); put('off', b, [5, 5, 5, 7]); }
// tabs along the top of a sheet
{ const t = new Img(16, 16), p = round(16, 20, PAPER, INK, 2); t.blit(p, 0, 0); t.hl(2, 13, 1, LIGHT); put('tab_on', t, [5, 5, 5, 2]); const u = new Img(16, 16), q = round(16, 20, DEEP, INK, 2); u.blit(q, 0, 2); u.hl(0, 15, 15, INK); put('tab', u, [5, 6, 5, 3]); }
// a ribbon with swallow tails for titles
{ const w = 34, r = new Img(w, 17); r.rect(4, 0, w - 8, 14, C.coral); r.hl(4, w - 5, 0, INK).hl(4, w - 5, 13, INK).hl(4, w - 5, 1, '#f08a7c').hl(4, w - 5, 12, '#b93f45'); for (let y = 3; y < 17; y++) { const n = Math.abs(y - 9.5) < 4 ? Math.round(3 - Math.abs(y - 9.5) * 0.8) : 0; for (let x = n; x < 6; x++) { if (x >= 4 && y < 14) continue; r.set(x, y, '#a83a44'); r.set(w - 1 - x, y, '#a83a44'); } r.set(n, y, INK); r.set(w - 1 - n, y, INK); } r.hl(0, 5, 3, INK).hl(0, 5, 16, INK).hl(w - 6, w - 1, 3, INK).hl(w - 6, w - 1, 16, INK); r.vl(4, 0, 13, INK).vl(w - 5, 0, 13, INK); r.rect(5, 1, w - 10, 12, C.coral).hl(5, w - 6, 1, '#f08a7c').hl(5, w - 6, 12, '#b93f45'); put('ribbon', r, [9, 5, 9, 6]); }
// a bar and what fills it
{ const b = round(12, 8, '#5a5670', INK, 1); b.hl(1, 10, 1, '#46425e'); put('bar', b, [3, 3, 3, 3]); for (const [n, c] of Object.entries({ green: '#6cc05a', gold: '#f2bc52', coral: '#e8695c', blue: '#5fa8e0', plum: '#a56cc4', teal: '#3cb8b4' })) { const f = new Img(4, 6, c); f.hl(0, 3, 0, mix(c, '#ffffff', 0.45)); f.hl(0, 3, 5, mix(c, INK, 0.3)); put('fill_' + n, f, [1, 2, 1, 2]); } }
{ const s = round(6, 12, '#c9b691', '#8f8266', 1); put('grab', s, [2, 3, 2, 3]); }
{ const s = new Img(10, 14); s.blit(round(10, 14, C.gold, INK, 2), 0, 0); s.hl(2, 7, 1, '#ffe39a'); s.rect(4, 4, 2, 6, '#b9803a'); put('knob', s); }
{ const t = new Img(20, 20), k = round(20, 20, '#fff1c9', '#b9803a', 3); t.blit(k, 0, 0); for (let i = 3; i < 17; i += 2) { t.set(i, 2, '#e0b45a'); t.set(i, 17, '#e0b45a'); } put('ticket', t, [6, 6, 6, 6]); }
// small signs, eleven rows
const pal = { k: INK, w: '#ffffff', y: '#f2bc52', Y: '#ffeb9c', o: '#b9803a', r: '#e2574f', R: '#a83a44', g: '#6cc05a', G: '#3f7a3c', b: '#5fa8e0', B: '#2f5f9e', s: '#c9ccd8', S: '#8a8396', n: '#a87a50', N: '#6b4530', p: '#ffd9b8', c: '#fff6e2', t: '#3cb8b4', T: '#14666f', v: '#a56cc4' };
const S = { cash: '...kkkkk...|..kYYYYYk..|.kYyyoyyYk.|kYyyooooyyk|kYyoyoyyyyk|kYyyooooyyk|kYyyyoyoyyk|kYyooooyyyk|.kYyyoyyok.|..koooook..|...kkkkk...',
  star: '.....k.....|....kYk....|....kYk....|kkkkYYykkkk|kYYYYyyyyok|.kYYyyyyok.|..kYyyyok..|..kyyyyok..|.kyyokyyok.|.kyok.kyok.|.kkk...kkk.',
  empty: '.....k.....|....kSk....|....kSk....|kkkkSSSkkkk|kSSSSSSSSSk|.kSSSSSSSk.|..kSSSSSk..|..kSSSSSk..|.kSSSkSSSk.|.kSSk.kSSk.|.kkk...kkk.',
  hammer: '..kkkkkk...|.kYYYYyyk..|.kYyyyyyokk|.kyyyyyyoyk|.kooooookkk|..kknnkk...|...knNk....|...knNk....|...knNk....|...knNk....|...kkkk....',
  guest: '...kkkkk...|..knnnnnk..|..knpppnk..|..kpkpkpk..|..kpppppk..|.kkkpppkkk.|krrrrrrrrRk|krkrrrrrkRk|kpkrrrrRkpk|.kkBBkBBkk.|..kkk.kkk..',
  clock: '...kkkkk...|..kcccccck.|.kccckcccck|kcccckccccck|kcccckccccck|kcccckkkccck|kccccccccck|kccccccccck.|.kccccccck.|..kccccck..|...kkkkk...',
  crew: '...........|....kkk....|..kkYYYkk..|.kYYyYyyok.|.kYyyYyyok.|kYyyyYyyyok|kYyyyyyyyok|kkkkkkkkkkk|kyyyyyyyyok|kkkkkkkkkkk|...........',
  up: '.....k.....|....kgk....|...kgggk...|..kgggggk..|.kgggggggk.|kkkkgggkkkk|...kggGk...|...kggGk...|...kggGk...|...kGGGk...|...kkkkk...',
  wave: '...........|...k.k.k...|..kpkpkpk..|..kpkpkpkk.|..kpkpkpkpk|.kkpppppkpk|kpkpppppppk|kppppppppk.|.kppppppk..|..kppppk...|...kkkk....',
  talk: '.kkkkkkkkk.|kwwwwwwwwwk|kwwwwwwwwwk|kwwBwBwBwwk|kwwwwwwwwwk|kwwwwwwwwwk|.kkkwwkkkk.|...kwwk....|...kwk.....|...kk......|...........',
  wow: '....kkk....|...kYYYk...|...kYyYk...|...kYyYk...|...kYyYk...|....kyk....|....kkk....|....kkk....|...kYyyk...|...kyyok...|....kkk....',
  pin: '...kkkkk...|..kwwwwwk..|.kwwkkkwwk.|.kwkkkkkwk.|.kwwkkkwwk.|..kwwwwwk..|..kwwwwwk..|...kwwwk...|...kwwwk...|....kwk....|.....k.....',
  dot: '...........|...kkkkk...|..kwwwwwk..|.kwwwwwwwk.|.kwwwwwwwk.|.kwwwwwwwk.|.kwwwwwwwk.|.kwwwwwwwk.|..kwwwwwk..|...kkkkk...|...........',
  heart: '...........|..kkk.kkk..|.krrrkrrrk.|krwrrrrrrRk|krrrrrrrrRk|krrrrrrrrRk|.krrrrrrRk.|..krrrrRk..|...krrRk...|....kRk....|.....k.....',
  warn: '.....k.....|....kYk....|....kYk....|...kYkyk...|...kYkyk...|..kYykyyk..|..kYykyyk..|.kYyyyyyok.|.kYyykyyok.|kYyyyyyyyok|kkkkkkkkkkk',
  wrench: '.kkk..kkk..|kssk.kSSk..|kSk..kSk...|kSSkkSSk.k.|kSSSSSSkkSk|.kkSSSSSSSk|...kkSSSSk.|....kSSkk..|...kSSk....|..kSSk.....|..kkk......',
  lock: '...kkkkk...|..kssSSSk..|..kskkkSk..|..ksk.kSk..|.kkkkkkkkk.|.kYYYyyyok.|.kYykkyyok.|.kYykkyyok.|.kYyykyyok.|.kooooooook|.kkkkkkkkk.',
  gear: '....kkk....|.kk.kSk.kk.|kSskksSkksk|kssSSSSSSsk|.ksSkkkSSk.|kkSSk.kSSkk|kSSSk.kSSSk|.kSSkkkSSk.|kSSSSSSSSSk|kSkkkSkkkSk|.kk.kSk.kk.',
  flag: '.kk........|.knkkkk....|.knrrrrkkk.|.knrrrrrrrk|.knrrrrrrk.|.knrrrrrk..|.knrrrrrrk.|.knkkkrrrrk|.kNk..kkkk.|.kNk.......|.kkk.......',
  idea: '...kkkkk...|..kYYYYYk..|.kYwYYYyyk.|.kYYYYYyyk.|.kYYYYYyyk.|.kYYYyyyok.|..kYyyyok..|..kkkkkkk..|...ksSSk...|...kSSSk...|....kkk....',
  bag: '....kkk....|...kGgk....|....kkk....|...kggGk...|..kgwggGk..|.kgggYgGGk.|.kggYYYgGk.|kgggYYggGGk|kggYYYgGGGk|.kGGGGGGGk.|..kkkkkkk..',
  look: '...........|...kkkkk...|.kkcccccckk|kccckkkccck|kcckBbBkcck|kcckbkbkcck|kcckBbBkcck|kccckkkccck|.kkcccccckk|...kkkkk...|...........',
  rain: '...kkkk....|..ksssskk..|.ksswsssSk.|kssssssssSk|kSssssssSSk|.kkkkkkkkk.|..b..b..b..|.b..b..b...|...........|..b..b..b..|.b..b..b...',
  bell: '.....k.....|....kYk....|...kYYyk...|..kYYyyok..|..kYYyyok..|..kYyyyok..|..kYyyyok..|.kYYyyyyok.|kkkkkkkkkkk|....kok....|.....k.....',
  link: '...........|.kkkk......|kbbbbk.....|kbkkbkkkkk.|kbk.kkbbbbk|kbkkbkkkkbk|kBbbbkk.kBk|.kkkkbkkkBk|.....kBBBBk|......kkkk.|...........',
  eye: '...........|...........|...kkkkk...|.kkwwwwwkk.|kwwwkkkwwwk|kwwkbbkkwwk|kwwwkkkwwwk|.kkwwwwwkk.|...kkkkk...|...........|...........',
  bin: '...kkkkk...|.kkSSSSSkk.|.kkkkkkkkk.|..ksSsSsk..|..ksSsSsk..|..ksSsSsk..|..ksSsSsk..|..ksSsSsk..|..ksSsSsk..|..kSSSSSk..|...kkkkk...',
  pen: '........kk.|.......krRk|......kYkRk|.....kYyykk|....kYyyok.|...kYyyok..|..kYyyok...|.kpyyok....|.kppok.....|.kkpk......|.kkk.......',
  sound: '....kk.....|...ksk..k..|kkkssk...k.|ksssSk.k.k.|ksssSk..kk.|ksssSk..kk.|ksssSk.k.k.|kkkSSk...k.|...kSk..k..|....kk.....|...........',
  save: 'kkkkkkkkkk.|kbkcccckbBk|kbkccSckbBk|kbkcccckbBk|kbkkkkkkbBk|kbbbbbbbbBk|kbkkkkkkkBk|kbkcccccckB|kbkcSSScckB|kbkcccccckB|kkkkkkkkkkk' };
for (const [n, s] of Object.entries(S)) { const r = s.split('|'); put('i_' + n, new Img(11, 11).map(r.map((l) => l.slice(0, 11)), pal)); }
// pictures for the coaster designer: a short bit of rail seen from above for turns, from the side for slopes
const rail = (w, h, f, n = 60, col = C.coral, thick = 3) => { const i = new Img(w, h); for (let k = 0; k <= n; k++) { const [x, y] = f(k / n); i.rect(Math.round(x - (thick - 1) / 2), Math.round(y - (thick - 1) / 2), thick, thick, col); } i.outline(INK); for (let k = 0; k <= n; k++) { const [x, y] = f(k / n); i.set(Math.round(x), Math.round(y), mix(col, '#ffffff', 0.55)); } return i; };
const W1 = 19, H1 = 17;
const arc = (r, t) => (q) => { const down = 13 - r, bend = r * Math.PI / 2, out = Math.max(0, 7 - r), s = q * (down + bend + out); if (s < down) return [9 - t * 3, 14 - s]; const u = s - down; if (u < bend) { const a = u / r; return [9 - t * 3 + t * (r - Math.cos(a) * r), 14 - down - Math.sin(a) * r]; } return [9 - t * 3 + t * (r + u - bend), 14 - down - r]; };
for (const [n, r] of [['1', 3], ['2', 6], ['3', 10]]) for (const t of [-1, 1]) put('p_' + (t < 0 ? 'l' : 'r') + n, rail(W1, H1, arc(r, t)));
put('p_st', rail(W1, H1, (q) => [9, 14 - q * 12]));
for (const t of [-1, 1]) put('p_s' + (t < 0 ? 'l' : 'r'), rail(W1, H1, (q) => [9 + t * 6 * (q < 0.2 ? 0 : q > 0.8 ? 1 : (1 - Math.cos((q - 0.2) / 0.6 * Math.PI)) / 2) - t * 3, 14 - q * 12]));
// slopes, side on, going right
put('p_flat', rail(W1, H1, (q) => [2 + q * 14, 8])); put('p_up', rail(W1, H1, (q) => [2 + q * 14, 12 - q * 7])); put('p_down', rail(W1, H1, (q) => [2 + q * 14, 5 + q * 7])); put('p_up2', rail(W1, H1, (q) => [5 + q * 8, 14 - q * 12])); put('p_down2', rail(W1, H1, (q) => [5 + q * 8, 2 + q * 12]));
put('p_up3', rail(W1, H1, (q) => q < 0.35 ? [3 + Math.sin(q / 0.35 * Math.PI / 2) * 7, 14 - (1 - Math.cos(q / 0.35 * Math.PI / 2)) * 5] : [10, 9 - (q - 0.35) / 0.65 * 7])); put('p_down3', rail(W1, H1, (q) => q < 0.65 ? [8, 2 + q / 0.65 * 7] : [15 - Math.cos((q - 0.65) / 0.35 * Math.PI / 2) * 7, 9 + Math.sin((q - 0.65) / 0.35 * Math.PI / 2) * 5]));
// special pieces
put('p_u03', rail(W1, H1, (q) => [2 + Math.sin(q * Math.PI / 2) * 12, 14 - (1 - Math.cos(q * Math.PI / 2)) * 12], 60, C.gold)); put('p_d03', rail(W1, H1, (q) => [3 + Math.sin(q * Math.PI / 2) * 12, 3 + (1 - Math.cos(q * Math.PI / 2)) * 11], 60, C.gold));
const loop = (r, cy) => (q) => { if (q < 0.18) return [2 + q / 0.18 * 7, 14]; if (q > 0.82) return [9 + (q - 0.82) / 0.18 * 7, 14]; const a = (q - 0.18) / 0.64 * Math.PI * 2; return [9 + Math.sin(a) * r, cy + Math.cos(a) * (14 - cy)]; };
put('p_lp', rail(W1, H1, loop(4, 9), 90)); put('p_bl', rail(W1, H1, loop(5.6, 8), 90, C.plum));
put('p_ck', rail(W1, H1, (q) => [3 + q * 12 - Math.sin(q * Math.PI * 4) * 2.6, 8.5 + Math.cos(q * Math.PI * 4) * 4.6], 120, C.gold)); put('p_br', rail(W1, H1, (q) => [2 + q * 14, 8 + Math.sin(q * Math.PI * 2) * 4.4], 80, C.blue)); put('p_zg', rail(W1, H1, (q) => [2 + q * 14, 13 - Math.sin(q * Math.PI) * 10], 90, C.teal));
put('p_im', rail(W1, H1, (q) => q < 0.35 ? [2 + q / 0.35 * 8, 14] : q < 0.75 ? [10 + Math.sin((q - 0.35) / 0.4 * Math.PI) * 5.5, 8.5 + Math.cos((q - 0.35) / 0.4 * Math.PI) * 5.5] : [10 - (q - 0.75) / 0.25 * 8, 3], 90, C.green)); put('p_dv', rail(W1, H1, (q) => q < 0.35 ? [2 + q / 0.35 * 8, 3] : q < 0.75 ? [10 + Math.sin((q - 0.35) / 0.4 * Math.PI) * 5.5, 8.5 - Math.cos((q - 0.35) / 0.4 * Math.PI) * 5.5] : [10 - (q - 0.75) / 0.25 * 8, 14], 90, C.coral));
const base = () => { const i = new Img(W1, H1); i.rect(1, 9, 17, 3, C.coral).hl(1, 17, 10, '#ffb3a4'); return i; };
{ const i = base(); i.rect(2, 2, 15, 3, C.teal).rect(4, 5, 1, 4, '#8a8396').rect(14, 5, 1, 4, '#8a8396').rect(1, 12, 17, 2, '#d9c49c').outline(INK); put('p_stn', i); }
{ const i = base(); for (const x of [4, 8, 12]) i.rect(x, 6, 2, 9, '#c9ccd8'); i.outline(INK); put('p_brk', i); }
{ const i = base(); for (const x of [2, 6]) i.rect(x, 6, 2, 9, '#c9ccd8'); i.rect(13, 1, 4, 4, '#6cc05a').rect(13, 5, 4, 3, C.coral).rect(14, 8, 2, 7, '#8a8396').outline(INK); put('p_blk', i); }
{ const i = new Img(W1, H1); for (const x of [2, 7, 12]) for (let k = 0; k < 5; k++) i.rect(x + k, 4 + k, 2, 1, C.gold).rect(x + k, 12 - k, 2, 1, C.gold); i.outline(INK); put('p_bst', i); }
{ const i = new Img(W1, H1); i.rect(3, 5, 13, 8, '#c9ccd8').rect(6, 3, 5, 2, '#8a8396').oval(9, 9, 3, 3, '#5fa8e0').set(8, 8, '#ffffff').rect(13, 6, 2, 1, C.gold).outline(INK); put('p_pho', i); }
{ const i = new Img(W1, H1); i.rect(1, 3, 6, 3, '#5fa8e0').rect(6, 3, 6, 10, '#9fd8f2').rect(1, 13, 17, 2, '#5fa8e0').vl(8, 5, 12, '#ffffff').vl(10, 4, 11, '#ffffff').outline(INK); put('p_fall', i); }
{ const i = new Img(W1, H1); for (const y of [4, 8, 12]) for (let x = 1; x < 18; x++) i.rect(x, y + Math.round(Math.sin((x + y) * 0.9)), 1, 2, y === 8 ? '#ffffff' : '#5fa8e0'); i.outline(INK); put('p_churn', i); }
{ const i = new Img(W1, H1); for (const x of [2, 8, 14]) i.box(x - 1, 6, 5, 5, '#a9adbd'); for (const x of [5, 11]) i.rect(x - 1, 8, 5, 1, '#ffffff'); i.outline(INK); put('p_chain', i); }
{ const i = new Img(W1, H1); i.line(3, 13, 15, 5, C.gold, 3).rect(3, 14, 13, 1, '#8a8396').line(7, 9, 5, 4, '#6cc05a', 2).rect(4, 2, 3, 3, '#ffd9b8').outline(INK); put('p_bank', i); }
// tools for the ground
const T = {
  lake: '.............|....k....k...|...kgk..kgk..|...kgk..kgk..|..kkgkkkkgkk.|.kYYbbbbbbYYk|kYbbbwwbbbbYk|kbbbbbbbbwbbk|kbwwbbbbbbbbk|kYbbbbbBBBbYk|.kYBBBBBBBYk.|..kkkkkkkkk..|.............',
  hill: '.............|.....kk......|....kggk.....|...kgggGk....|...kggGGkkk..|..kgggGGkggk.|..kggGGGkgGGk|.kgggGGGGgGGk|.kggGGGGGGGGk|kgggGGGGGGGGk|kgGGGGGGGGGGk|knnnnnnnnnnnk|kkkkkkkkkkkkk',
  raise: '......k......|.....kgk.....|....kgggk....|...kgggggk...|...kkkgkkk...|.....kgk.....|.....kkk.....|....kGGGk....|..kkgggggkk..|.kgggggggggk.|kGGGGGGGGGGGk|knnnnnnnnnnnk|kkkkkkkkkkkkk',
  lower: '.....kkk.....|.....krk.....|...kkkrkkk...|...krrrrrk...|....krrrk....|.....krk.....|kkkk..k..kkkk|kgggk...kgggk|kGGGGk.kGGGGk|knnnnnknnnnnk|knnnnnnnnnnnk|kNNNNNNNNNNNk|kkkkkkkkkkkkk',
  level: '.............|.............|.kkk.....kkk.|kbbkkkkkkkbbk|kbYYYYYYYYYbk|kbbkkkkkkkbbk|.kkk.....kkk.|kkkkkkkkkkkkk|kgggggggggggk|kGGGGGGGGGGGk|knnnnnnnnnnnk|kNNNNNNNNNNNk|kkkkkkkkkkkkk',
  soil: '.........kkk.|........knnnk|.......knnNk.|......knnNk..|.....kssNk...|....kSssk....|...kyySk.....|..kyyyok.....|.kyyyok......|kyyyokkkkkkk.|kkkkkrrrrrRRk|...krrrrrRRk.|....kkkkkkk..',
  wet: '......k......|.....kbk.....|.....kbk.....|....kbbbk....|...kbwbbbk...|...kbwbbbk...|..kbwbbbbBk..|..kbwbbbbBk..|..kbbbbbbBk..|..kbbbbbBBk..|...kBBBBBk...|....kkkkk....|.............',
  dry: '......k..kkk.|.....kbkkrrk.|.....kbkrrk..|....kbbrrk...|...kbwrrbk...|...kbrrbbk...|..kbrrbbbBk..|..krrbbbbBk..|..rrkbbbbBk..|.krkbbbbBBk..|krkkBBBBBk...|kk..kkkkk....|.............',
  plot: '.kkkkkkkkkkk.|kccccckccccck|kcccgggggccck|kccgcckcccccc|kcccggggccccc|kcccccckgcccc|kccgggggccccc|kccccckcccccc|.kkkkknkkkkk.|.....knk.....|.....knk.....|..kkkknkkkk..|..kggggggggk.',
  clear: '........kkk..|.......kYyyk.|...kkkkkrryk.|..krrrrkkkk..|..krwwrk.....|..krwwrkkk...|kkkrrrrrrrk..|ksskrrrrrrk..|kssskkkkkkkk.|ksskSkSkSkSk.|kssk.kSkSkSk.|.kkkkkkkkkkk.|.............',
  wand: '.....k....k..|....kYk..kYk.|..kkYYYkk.k..|...kYyYk.....|....kYkk..k..|..k..kknkkYk.|.kYk.knNk.k..|..k.knNk.....|...knNk..k...|..knNk..kYk..|.knNk....k...|knNk.........|.kk..........',
  pathy: '.........kkkk|........kccck|.......kcckck|......kccckk.|.....kckcck..|....kccckk...|...kckcck....|..kccckk.....|.kckcck......|kccckk.......|kckck........|kkkk.........|.............',
  queue: '..kk...kk....|.kppk.kppk...|.kppk.kppk...|krrrrkbbbbk..|krrrrkbbbbk..|.krrk.kbbk...|.kBBk.kNNk...|.kkkk.kkkk...|kkkkkkkkkkkkk|kttttttttttTk|ktkktkktkktTk|kttttttttttTk|kkkkkkkkkkkkk',
  bridge: '.............|...kkkkkkk...|.kkcccccccck.|kccckkkkkccck|kckk.....kkck|kk.........kk|knk.......knk|knk.......knk|knk.......knk|kbbbbbbbbbbbk|bbwbbbwbbbwbb|kbbbbbbbbbbbk|.kkkkkkkkkkk.',
  photo: '.............|...kkkkk.....|kkksssssskkk.|kSSSSSSSSyyk.|kSSkkkkkSSSk.|kSkbbbbbkSSk.|kSkbwbbbkSSk.|kSkbbbbbkSSk.|kSkbbbbbkSSk.|kSSkkkkkSSSk.|kSSSSSSSSSSk.|.kkkkkkkkkkk.|.............',
  point: '...kk........|..kwwk.......|..kwwk.......|..kwwk.......|..kwwkkk.....|..kwwkwwkkk..|.kkwwkwwkwwk.|kwkwwwwwwwwwk|kwwwwwwwwwwwk|.kwwwwwwwwwwk|..kwwwwwwwwk.|...kwwwwwwk..|...kkkkkkkk..',
  seat: '...kkkkk.....|..kpppppk....|..kpkpkpk....|..kpppppkkk..|...kkkkk.kpk.|kkkrrrrrkprk.|kNkrrrrrrrk..|kNkrrrrrkk...|kNkkkkkkkkkk.|kNNNNNNNNNNk.|kkkkkkkkkkkk.|..kk....kk...|..kk....kk...',
  gate: '..k.......k..|.krk.....krk.|krrrkkkkkrrrk|kkkkkyyykkkkk|kcckyrrrykcck|kcckkkkkkkcck|kcbk.....kcbk|kcck.....kcck|kcck.nnn.kcck|kcbk.nnn.kcbk|kcck.nnn.kcck|kcckgnnngkcck|kkkkkkkkkkkkk',
  map: 'kkkkkkkkkkkkk|kggggkbbbkcck|kggggkbbbkcrk|kgyggkbbbkrck|kggygkbwbkcrk|kgggykbbbkrck|kggggkybbkcck|kggGgkbyykcgk|kgGggkbbbygck|kggggkbbbkygk|kgggggbwbkcyk|kkkkkkkkkkkkk|.............' };
for (const [n, m] of Object.entries(T)) put('t_' + n, new Img(13, 13).map(m.split('|').map((l) => l.slice(0, 13)), pal));
o.save('project/art/ui.png'); writeFileSync('project/art/ui.json', JSON.stringify(at)); console.log('ui', Object.keys(at).length, 'pieces, used', Y + H, 'rows');
if (process.argv[2]) o.up(4, '#7fae5a').save(process.argv[2]);
