// Changes the engine's own page code in a few places after every export, so that it suits a phone. tools/build.mjs runs this.
// Each change names the text it replaces. If a new version of the engine reads differently, the build stops here and says where.
import fs from 'node:fs';
import path from 'node:path';

// Half of the engine's calls to the browser change nothing. tools/gl.js holds the ones that notice, each below the engine's own text.
const [first, calls] = fs.readFileSync(new URL('./gl.js', import.meta.url), 'utf8').split("// ---- the engine's calls\n");
const bare = (t) => t.split('\n').map((l) => l.replace(/(^|\s)\/\/ .*$/, '').trim()).filter(Boolean).join('\n'); // without remarks and indents
const own = [...calls.matchAll(/^\/\/ was: (.*)\n(_emscripten_gl\w+) = ([\s\S]*?)\n(?=\n|$)/gm)].map(([, was, name, now]) => ['index.js', name + '=' + was, name + '=' + bare(now)]);
if (own.length !== calls.split('// was: ').length - 1) throw new Error('tools/gl.js: a call is not written as expected');

const text = (t) => t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/ /g, '\\s*'); // a blank stands for any or no space
export const CHANGES = [
  // Every sound that plays would tell the page 375 times a second how far it is. Nothing here asks for that, and it needs a part of the browser that only exists over https:
  // without it a phone on the same Wi-Fi can play over plain http.
  ['index.js', 'audioPositionWorkletPromise = ctx.audioWorklet.addModule(path)', 'audioPositionWorkletPromise=Promise.resolve()'],
  ['index.js', 'this._source.connect(this.getPositionWorklet())', '0'],
  // The browser plays the sounds of this game itself, but the engine keeps mixing its own silence, 375 small helpings a second, each with a message there and one back.
  // Half a buffer at a time is 47 a second.
  ['index.audio.worklet.js', "this.port.postMessage({ 'cmd': 'read', 'data': chunk });", "if ((this.owed = (this.owed || 0) + chunk) >= this.output.buffer.length / 2) { this.port.postMessage({ 'cmd': 'read', 'data': this.owed }); this.owed = 0; }"],
  // The engine would draw into a picture of its own and copy that to the page, and for the copy it asks the graphics chip two questions. The game stands still until the chip
  // has caught up and answers, a fifth of the time for a picture. The browser would keep one more copy. So it draws on the page itself, as other games do.
  ['index.js', 'if (contextAttributes.explicitSwapControl && !contextAttributes.renderViaOffscreenBackBuffer) { contextAttributes.renderViaOffscreenBackBuffer = true }', 'contextAttributes.explicitSwapControl=false;'],
  // Screens with 120 pictures a second and more: every other one is plenty, and the phone stays cooler. 60 and 90 stay as they are.
  ['index.js', 'if (globalThis.requestAnimationFrame) { requestAnimationFrame(func) }', 'if(globalThis.requestAnimationFrame){const go=(t)=>{if(t-MainLoop.drawn<9.5)requestAnimationFrame(go);else{MainLoop.drawn=t;if(cwLate.size)cwLearn();func(t)}};requestAnimationFrame(go)}'],
  // The engine hears that a big program is ready although the browser is still learning it, see tools/gl.js.
  ['index.js', 'if (program >= GL.counter) { GL.recordError(1281); return } program = GL.programs[program]; if (pname == 35716) {', 'if(program>=GL.counter){GL.recordError(1281);return}program=GL.programs[program];if(pname==35714&&program.cwWait){HEAP32[p>>2]=1;return}if(pname==35716){'],
  ['index.js', 'if (program = GL.programs[program]) { webglPrepareUniformLocationsBeforeFirstUse(program);', 'if(program=GL.programs[program]){if(program.cwNames)return cwName(program,name);webglPrepareUniformLocationsBeforeFirstUse(program);'],
  // The engine writes away all files that it holds in its memory and wipes out those it does not know. A tab that has made room for another one must not do that any more, see cwMine in shell.html.
  ['index.js', 'sync: function () { if (GodotFS._syncing) {', 'sync:function(){if(window.cwMine&&!window.cwMine())return Promise.resolve();if(GodotFS._syncing){'],
  // A phone may drop the connection to the browser's store while the page sleeps, and the engine would keep asking the dead one. So it connects again and tries once more.
  ['index.js', 'FS.syncfs(false, function (error) { if (error) {', 'FS.syncfs(false,function done(error){if(error&&!done.again){done.again=true;try{IDBFS.quit()}catch(e){IDBFS.dbs={}}FS.syncfs(false,done);return}if(error){'],
  // A tab may fall asleep between looking at the store and writing into it, or in the middle of writing, which the browser breaks off then. Another tab may play in the meantime. So it asks again right
  // before it writes. While it starts it only reads, or it would wait a minute for a tab that sleeps with the files in its hands. And it says when it has handed over all, so that the browser can
  // finish without it. tests/files.test.mjs tries all this.
  // A page that was opened before all this writes whenever it likes. It leaves another list of parks than the one this tab has read or written, so that is looked at first, see cwOther in shell.html.
  ['index.js', 'reconcile:(src,dst,callback)=>{var total=0;', 'reconcile:(src,dst,callback)=>{const list=s=>{for(const k in s.entries)if(k.endsWith("/parks/index.json"))return +s.entries[k].timestamp;return 0};const seen=IDBFS.seen||=new Set;if(dst.type==="remote"){if(window.cwMine&&!window.cwMine())return callback(null);const t=list(dst);if(t&&!seen.has(t)&&window.cwOther){window.cwOther();return callback(null)}}seen.add(list(src));var total=0;'],
  ['index.js', 'var transaction=db.transaction([IDBFS.DB_STORE_NAME],"readwrite");', 'var transaction=db.transaction([IDBFS.DB_STORE_NAME],dst.type==="remote"?"readwrite":"readonly");'],
  ['index.js', 'IDBFS.removeRemoteEntry(store,path,done)}}}};', 'IDBFS.removeRemoteEntry(store,path,done)}}if(dst.type==="remote")try{transaction.commit?.()}catch(e){}}};'],
  ['index.js', 'var _emscripten_glActiveTexture=', bare(first) + '\nvar _emscripten_glActiveTexture='],
  ...own,
  ['index.js', 'gl.GLctx["getBufferSubData"](', 'cwBufSet(target);gl.GLctx["getBufferSubData"]('],
];
// These speak about the texture in the unit chosen last, so the choice has to be passed on first.
const UNIT = /GLctx\.((?:compressedTex|tex)\w+|generateMipmap)\(/g, HARMLESS = /^(activeTexture|bindTexture|deleteTexture|framebufferTexture\w*)$/;

export function tune(dir) {
  for (const [file, from, to] of CHANGES) {
    const p = path.join(dir, file), s = fs.readFileSync(p, 'utf8'), n = s.match(new RegExp(text(from), 'g'))?.length;
    if (n !== 1) { console.error(`Engine changed: expected one match in ${file} for\n  ${from}\nand found ${n || 0}`); process.exit(1); }
    fs.writeFileSync(p, s.replace(new RegExp(text(from)), () => to));
  }
  const p = path.join(dir, 'index.js'), s = fs.readFileSync(p, 'utf8').replace(UNIT, 'cwUnitSet().$1('), left = [...s.matchAll(/GLctx\.(\w*[tT]ex\w*)\(/g)].map((m) => m[1]).filter((n) => !HARMLESS.test(n) && !n.toLowerCase().includes("vertex"));
  if (left.length) { console.error('Engine changed: tools/tune.mjs does not know what to do with ' + left.join(', ')); process.exit(1); }
  fs.writeFileSync(p, s);
}
