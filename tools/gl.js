// What the graphics chip has been told already, so that it is not told the same again.
//
// The engine sets everything anew for each thing it draws: in a busy park 4400 calls to the browser for one picture, half of them for what is already so, and another 800 that
// switch something on and off again. Each call takes a phone time. tools/tune.mjs puts this file into the page's copy of the engine: the first part as it is, then each function
// below in place of the engine's own. The line "was:" is the engine's own text. If a new version of the engine reads differently, the build stops and says which one.
//
// A name that ends in Now is what the browser has been told. The same name without it is what the engine wants. The difference is passed on when it matters: before a draw or an upload.

var cwVao = null, cwVaoNow = null;      // the vertex array
var cwBuf = null, cwBufNow = null;      // ARRAY_BUFFER
var cwUnit = 33984, cwUnitNow = 33984;  // the texture unit that is being talked about
var cwTex = [];                         // the texture in each unit: unit * 4 + kind
var cwUbo = null, cwBase = [];          // UNIFORM_BUFFER, and the numbered places for blocks of uniforms
var cwCap = new Map();                  // enable and disable

// How one vertex array reads its buffers. Five numbers for each of the 16 attributes: size, type (with a flag for normalized and one for whole numbers), stride, offset, divisor.
class CwArrays {
	constructor() { this.dirty = 0; this.on = 0; this.onNow = 0; this.buf = new Array(16).fill(null); this.bufNow = new Array(16).fill(null); this.num = new Int32Array(80); this.numNow = new Int32Array(80); this.index = null; }
}
var cwNone = new CwArrays(), cwAt = cwNone; // cwAt belongs to cwVao

var cwVaoSet = () => { if (cwVao !== cwVaoNow) GLctx.bindVertexArray(cwVaoNow = cwVao); return GLctx; };
var cwUnitSet = () => { if (cwUnit !== cwUnitNow) GLctx.activeTexture(cwUnitNow = cwUnit); return GLctx; };
var cwBufSet = (target) => { if (target === 34962) { if (cwBuf !== cwBufNow) GLctx.bindBuffer(34962, cwBufNow = cwBuf); } else if (target === 34963) cwVaoSet(); return GLctx; };
var cwPointer = (i, size, type, stride, offset) => {
	const s = cwAt, k = i * 5, w = s.num; s.buf[i] = cwBuf; w[k] = size; w[k + 1] = type; w[k + 2] = stride; w[k + 3] = offset; s.dirty |= 1 << i;
};
// Everything a draw reads from is as the engine wants it.
var cwDraw = () => {
	cwVaoSet(); const s = cwAt; let d = s.dirty; s.dirty = 0;
	while (d) {
		const i = 31 - Math.clz32(d), b = 1 << i; d ^= b;
		if ((s.on ^ s.onNow) & b) { s.onNow ^= b; if (s.on & b) GLctx.enableVertexAttribArray(i); else GLctx.disableVertexAttribArray(i); }
		if (!(s.on & b)) continue; // nobody reads it. Switching it on brings it here again
		const k = i * 5, w = s.num, n = s.numNow;
		if (s.buf[i] !== s.bufNow[i] || w[k] !== n[k] || w[k + 1] !== n[k + 1] || w[k + 2] !== n[k + 2] || w[k + 3] !== n[k + 3]) {
			if (s.buf[i] !== cwBufNow) GLctx.bindBuffer(34962, cwBufNow = s.buf[i]);
			if (w[k + 1] & 131072) GLctx.vertexAttribIPointer(i, w[k], w[k + 1] & 65535, w[k + 2], w[k + 3]); else GLctx.vertexAttribPointer(i, w[k], w[k + 1] & 65535, (w[k + 1] & 65536) !== 0, w[k + 2], w[k + 3]);
			s.bufNow[i] = s.buf[i]; n[k] = w[k]; n[k + 1] = w[k + 1]; n[k + 2] = w[k + 2]; n[k + 3] = w[k + 3];
		}
		if (w[k + 4] !== n[k + 4]) GLctx.vertexAttribDivisor(i, n[k + 4] = w[k + 4]);
	}
	return GLctx;
};
// A deleted buffer leaves the places where it is bound, but not the vertex arrays that are not in use.
var cwBufGone = (b) => {
	cwVaoSet(); const s = cwAt; for (let i = 0; i < 16; i++) { if (s.buf[i] === b) s.buf[i] = null; if (s.bufNow[i] === b) s.bufNow[i] = null; } if (s.index === b) s.index = null;
	if (cwBuf === b) cwBuf = null; if (cwBufNow === b) cwBufNow = null; if (cwUbo === b) cwUbo = null; for (let i = 0; i < cwBase.length; i++) if (cwBase[i] === b) cwBase[i] = null;
};
// Uniforms belong to their program. 17 numbers for each: how many are known, then their bits.
var cwKnown = (location) => {
	const p = GLctx.currentProgram; if (!p || !(location > 0 && location < p.uniformIdCounter)) return null;
	return p.cwUniforms || (p.cwUniforms = new Int32Array(p.uniformIdCounter * 17));
};
var cwForget = (location, count) => { const c = cwKnown(location); if (c) for (let k = location * 17; count > 0 && k < c.length; count--, k += 17) c[k] = 0; return false; };
var cwSame = (location, count, at, n) => { // does it hold these numbers already?
	const c = count === 1 ? cwKnown(location) : null; if (!c) return cwForget(location, count);
	const k = location * 17; at >>= 2; let i = 0; if (c[k] === n) { while (i < n && c[k + 1 + i] === HEAP32[at + i]) i++; if (i === n) return true; }
	c[k] = n; for (; i < n; i++) c[k + 1 + i] = HEAP32[at + i]; return false;
};

// Programs that the browser is still learning. For a big one it needs up to one and a half seconds, and the engine would stand still for each of them, one after another: on
// Windows more than eight seconds when somebody sits down on a ride. So the engine hears at once that all is well, the browser learns them side by side in the background, and what
// is painted with such a program is left out until then. What the engine tells a program only once, the numbers of its textures and blocks, waits with it in cwWait.
var cwLate = new Set(), cwSkip = false; // cwSkip: the engine draws with one that is not ready
var cwSide = null, cwCan = () => cwSide ?? (cwSide = !!GLctx.getExtension('KHR_parallel_shader_compile')); // where a browser cannot tell when it is done, all is as before
var cwLearn = () => { // before each picture
	let n = 0;
	for (const p of cwLate) {
		if (n > 3) break; if (!GLctx.getProgramParameter(p, 37297)) continue;
		n++; cwLate.delete(p);
		if (!GLctx.getProgramParameter(p, 35714)) { console.error('This paint does not work, and what needs it stays away: ' + GLctx.getProgramInfoLog(p) + GLctx.getAttachedShaders(p).map((s) => GLctx.getShaderInfoLog(s)).join(' ')); continue; }
		const w = p.cwWait; p.cwWait = null; GLctx.useProgram(p);
		for (const [name, id] of p.cwNames) p.uniformLocsById[id] = GLctx.getUniformLocation(p, name);
		for (const [id, numbers] of w.numbers) GLctx.uniform1iv(p.uniformLocsById[id], numbers);
		for (const [name, place] of w.blocks) { const i = GLctx.getUniformBlockIndex(p, name); if (place !== undefined && i !== 4294967295) GLctx.uniformBlockBinding(p, i, place); }
	}
	if (n) { const p = GLctx.currentProgram || null; cwSkip = !!(p && p.cwWait); GLctx.useProgram(cwSkip ? null : p); }
};
var cwName = (p, name) => { // where a uniform is. Before anybody knows whether there is one, it gets a number all the same
	let id = p.cwNames.get(name);
	if (id === undefined) { p.cwNames.set(name, id = p.cwNames.size + 1); p.uniformLocsById[id] = p.cwWait ? null : GLctx.getUniformLocation(p, name); p.uniformIdCounter = id + 1; p.cwUniforms = null; }
	return p.cwWait || p.uniformLocsById[id] ? id : -1;
};
var cwMute = (location) => { const p = GLctx.currentProgram; return !!(p && p.cwNames && !p.uniformLocsById[location]); }; // nobody listens there, or not yet
var cwHold = (location, numbers) => { const p = GLctx.currentProgram; if (p && p.cwWait) p.cwWait.numbers.set(location, numbers); return cwMute(location); };
globalThis.cwLearning = () => cwLate.size;

// ---- the engine's calls

// was: x0=>GLctx.activeTexture(x0)
_emscripten_glActiveTexture = (unit) => { cwUnit = unit; }

// was: (target,texture)=>{GLctx.bindTexture(target,GL.textures[texture])}
_emscripten_glBindTexture = (target, texture) => {
	const t = GL.textures[texture] || null; let k = target === 3553 ? 0 : target === 35866 ? 1 : target === 34067 ? 2 : target === 32879 ? 3 : -1;
	if (k >= 0) { k += (cwUnit - 33984) * 4; if (cwTex[k] === t) return; cwTex[k] = t; }
	cwUnitSet().bindTexture(target, t);
}

// was: (n,textures)=>{for(var i=0;i<n;i++){var id=HEAP32[textures+i*4>>2];var texture=GL.textures[id];if(!texture)continue;GLctx.deleteTexture(texture);texture.name=0;GL.textures[id]=null}}
_emscripten_glDeleteTextures = (n, textures) => { cwTex.length = 0; for (let i = 0; i < n; i++) { const id = HEAP32[textures + i * 4 >> 2], t = GL.textures[id]; if (!t) continue; GLctx.deleteTexture(t); t.name = 0; GL.textures[id] = null; } }

// was: (target,buffer)=>{if(target==35051){GLctx.currentPixelPackBufferBinding=buffer}else if(target==35052){GLctx.currentPixelUnpackBufferBinding=buffer}GLctx.bindBuffer(target,GL.buffers[buffer])}
_emscripten_glBindBuffer = (target, buffer) => {
	const b = GL.buffers[buffer] || null;
	if (target === 34962) { cwBuf = b; return; }
	if (target === 34963) { if (cwAt.index === b) return; cwAt.index = b; cwVaoSet(); }
	else if (target === 35345) { if (cwUbo === b) return; cwUbo = b; }
	else if (target === 35051) GLctx.currentPixelPackBufferBinding = buffer; else if (target === 35052) GLctx.currentPixelUnpackBufferBinding = buffer;
	GLctx.bindBuffer(target, b);
}

// was: (target,index,buffer)=>{GLctx.bindBufferBase(target,index,GL.buffers[buffer])}
_emscripten_glBindBufferBase = (target, index, buffer) => {
	const b = GL.buffers[buffer] || null; if (target === 35345) { if (cwBase[index] === b && cwUbo === b) return; cwBase[index] = cwUbo = b; } else cwBufSet(34962);
	GLctx.bindBufferBase(target, index, b);
}

// was: (target,index,buffer,offset,ptrsize)=>{GLctx.bindBufferRange(target,index,GL.buffers[buffer],offset,ptrsize)}
_emscripten_glBindBufferRange = (target, index, buffer, offset, size) => {
	const b = GL.buffers[buffer] || null; if (target === 35345) { cwBase[index] = undefined; cwUbo = b; } else cwBufSet(34962);
	GLctx.bindBufferRange(target, index, b, offset, size);
}

// was: (n,buffers)=>{for(var i=0;i<n;i++){var id=HEAP32[buffers+i*4>>2];var buffer=GL.buffers[id];if(!buffer)continue;GLctx.deleteBuffer(buffer);buffer.name=0;GL.buffers[id]=null;if(id==GLctx.currentPixelPackBufferBinding)GLctx.currentPixelPackBufferBinding=0;if(id==GLctx.currentPixelUnpackBufferBinding)GLctx.currentPixelUnpackBufferBinding=0}}
_emscripten_glDeleteBuffers = (n, buffers) => {
	for (let i = 0; i < n; i++) {
		const id = HEAP32[buffers + i * 4 >> 2], b = GL.buffers[id]; if (!b) continue;
		cwBufGone(b); GLctx.deleteBuffer(b); b.name = 0; GL.buffers[id] = null;
		if (id == GLctx.currentPixelPackBufferBinding) GLctx.currentPixelPackBufferBinding = 0; if (id == GLctx.currentPixelUnpackBufferBinding) GLctx.currentPixelUnpackBufferBinding = 0;
	}
}

// was: (target,size,data,usage)=>{if(GL.currentContext.version>=2){if(data&&size){GLctx.bufferData(target,HEAPU8,usage,data,size)}else{GLctx.bufferData(target,size,usage)}return}GLctx.bufferData(target,data?HEAPU8.subarray(data,data+size):size,usage)}
_emscripten_glBufferData = (target, size, data, usage) => { cwBufSet(target); if (data && size) GLctx.bufferData(target, HEAPU8, usage, data, size); else GLctx.bufferData(target, size, usage); }

// was: (target,offset,size,data)=>{if(GL.currentContext.version>=2){size&&GLctx.bufferSubData(target,offset,HEAPU8,data,size);return}GLctx.bufferSubData(target,offset,HEAPU8.subarray(data,data+size))}
_emscripten_glBufferSubData = (target, offset, size, data) => { cwBufSet(target); if (size) GLctx.bufferSubData(target, offset, HEAPU8, data, size); }

// was: (x0,x1,x2,x3,x4)=>GLctx.copyBufferSubData(x0,x1,x2,x3,x4)
_emscripten_glCopyBufferSubData = (from, to, at, put, size) => { cwBufSet(34962); cwVaoSet().copyBufferSubData(from, to, at, put, size); }

// was: vao=>{GLctx.bindVertexArray(GL.vaos[vao])}
_emscripten_glBindVertexArray = (vao) => { cwVao = GL.vaos[vao] || null; cwAt = cwVao ? cwVao.cwArrays || (cwVao.cwArrays = new CwArrays()) : cwNone; }

// was: (n,vaos)=>{for(var i=0;i<n;i++){var id=HEAP32[vaos+i*4>>2];GLctx.deleteVertexArray(GL.vaos[id]);GL.vaos[id]=null}}
_emscripten_glDeleteVertexArrays = (n, vaos) => {
	for (let i = 0; i < n; i++) {
		const id = HEAP32[vaos + i * 4 >> 2], v = GL.vaos[id]; if (v && v === cwVao) { cwVao = null; cwAt = cwNone; } if (v && v === cwVaoNow) cwVaoNow = null;
		GLctx.deleteVertexArray(v); GL.vaos[id] = null;
	}
}

// was: index=>{GLctx.enableVertexAttribArray(index)}
_emscripten_glEnableVertexAttribArray = (index) => { cwAt.on |= 1 << index; cwAt.dirty |= 1 << index; }

// was: index=>{GLctx.disableVertexAttribArray(index)}
_emscripten_glDisableVertexAttribArray = (index) => { cwAt.on &= ~(1 << index); cwAt.dirty |= 1 << index; }

// was: (index,divisor)=>{GLctx.vertexAttribDivisor(index,divisor)}
_emscripten_glVertexAttribDivisor = (index, divisor) => { cwAt.num[index * 5 + 4] = divisor; cwAt.dirty |= 1 << index; }

// was: (index,size,type,normalized,stride,ptr)=>{GLctx.vertexAttribPointer(index,size,type,!!normalized,stride,ptr)}
_emscripten_glVertexAttribPointer = (index, size, type, normalized, stride, ptr) => { cwPointer(index, size, normalized ? type | 65536 : type, stride, ptr); }

// was: (index,size,type,stride,ptr)=>{GLctx.vertexAttribIPointer(index,size,type,stride,ptr)}
_emscripten_glVertexAttribIPointer = (index, size, type, stride, ptr) => { cwPointer(index, size, type | 131072, stride, ptr); }

// was: (mode,first,count)=>{GLctx.drawArrays(mode,first,count)}
_emscripten_glDrawArrays = (mode, first, count) => { if (!cwSkip) cwDraw().drawArrays(mode, first, count); }

// was: (mode,first,count,primcount)=>{GLctx.drawArraysInstanced(mode,first,count,primcount)}
_emscripten_glDrawArraysInstanced = (mode, first, count, copies) => { if (!cwSkip) cwDraw().drawArraysInstanced(mode, first, count, copies); }

// was: (mode,count,type,indices)=>{GLctx.drawElements(mode,count,type,indices)}
_emscripten_glDrawElements = (mode, count, type, indices) => { if (!cwSkip) cwDraw().drawElements(mode, count, type, indices); }

// was: (mode,count,type,indices,primcount)=>{GLctx.drawElementsInstanced(mode,count,type,indices,primcount)}
_emscripten_glDrawElementsInstanced = (mode, count, type, indices, copies) => { if (!cwSkip) cwDraw().drawElementsInstanced(mode, count, type, indices, copies); }

// was: x0=>GLctx.beginTransformFeedback(x0)
_emscripten_glBeginTransformFeedback = (mode) => { cwDraw(); cwBufSet(34962).beginTransformFeedback(mode); }

// was: program=>{program=GL.programs[program];GLctx.useProgram(program);GLctx.currentProgram=program}
_emscripten_glUseProgram = (program) => {
	const p = GL.programs[program] || null; if (p && p === GLctx.currentProgram) return;
	GLctx.currentProgram = p; cwSkip = !!(p && p.cwWait); if (!cwSkip) GLctx.useProgram(p);
}

// was: program=>{program=GL.programs[program];GLctx.linkProgram(program);program.uniformLocsById=0;program.uniformSizeAndIdsByName={}}
_emscripten_glLinkProgram = (program) => {
	const p = GL.programs[program], long = Math.max(...GLctx.getAttachedShaders(p).map((s) => GLctx.getShaderSource(s).length));
	p.uniformLocsById = 0; p.uniformSizeAndIdsByName = {}; p.cwUniforms = p.cwNames = p.cwWait = null; cwLate.delete(p);
	if (cwCan() && !p.cwOut && (long > 20000 || long < 100)) {
		p.cwWait = { numbers: new Map(), blocks: [] }; p.cwNames = new Map(); p.uniformLocsById = {};
		if (long < 100) return; // shell.html has emptied it, because nobody ever draws with it
		cwLate.add(p);
	}
	GLctx.linkProgram(p);
}

// was: (shader,pname,p)=>{if(!p){GL.recordError(1281);return}if(pname==35716){var log=GLctx.getShaderInfoLog(GL.shaders[shader]);if(log===null)log="(unknown error)";var logLength=log?log.length+1:0;HEAP32[p>>2]=logLength}else if(pname==35720){var source=GLctx.getShaderSource(GL.shaders[shader]);var sourceLength=source?source.length+1:0;HEAP32[p>>2]=sourceLength}else{HEAP32[p>>2]=GLctx.getShaderParameter(GL.shaders[shader],pname)}}
_emscripten_glGetShaderiv = (shader, what, p) => {
	const s = GL.shaders[shader]; // half a program that is wrong makes the whole one wrong, and that is asked later
	HEAP32[p >> 2] = what === 35713 && cwCan() ? 1 : what === 35716 ? (GLctx.getShaderInfoLog(s) || '').length + 1 : what === 35720 ? GLctx.getShaderSource(s).length + 1 : GLctx.getShaderParameter(s, what);
}

// was: (program,uniformBlockName)=>GLctx.getUniformBlockIndex(GL.programs[program],UTF8ToString(uniformBlockName))
_emscripten_glGetUniformBlockIndex = (program, name) => { const p = GL.programs[program]; name = UTF8ToString(name); return p.cwWait ? p.cwWait.blocks.push([name]) - 1 : GLctx.getUniformBlockIndex(p, name); }

// was: (program,uniformBlockIndex,uniformBlockBinding)=>{program=GL.programs[program];GLctx.uniformBlockBinding(program,uniformBlockIndex,uniformBlockBinding)}
_emscripten_glUniformBlockBinding = (program, index, place) => { const p = GL.programs[program]; if (p.cwWait) p.cwWait.blocks[index][1] = place; else GLctx.uniformBlockBinding(p, index, place); }

// was: (program,count,varyings,bufferMode)=>{program=GL.programs[program];var vars=[];for(var i=0;i<count;i++)vars.push(UTF8ToString(HEAP32[varyings+i*4>>2]));GLctx.transformFeedbackVaryings(program,vars,bufferMode)}
_emscripten_glTransformFeedbackVaryings = (program, count, varyings, mode) => {
	const p = GL.programs[program], names = []; for (let i = 0; i < count; i++) names.push(UTF8ToString(HEAP32[varyings + i * 4 >> 2]));
	p.cwOut = true; GLctx.transformFeedbackVaryings(p, names, mode); // it writes numbers and not a picture: those cannot be left out
}

// was: id=>{if(!id)return;var program=GL.programs[id];if(!program){GL.recordError(1281);return}GLctx.deleteProgram(program);program.name=0;GL.programs[id]=null}
_emscripten_glDeleteProgram = (id) => { const p = GL.programs[id]; if (!p) return; cwLate.delete(p); GLctx.deleteProgram(p); p.name = 0; GL.programs[id] = null; }

// was: (location,v0)=>{GLctx.uniform1i(webglGetUniformLocation(location),v0)}
_emscripten_glUniform1i = (location, v0) => { if (!cwHold(location, [v0])) GLctx.uniform1i(webglGetUniformLocation(location), v0); }

// was: (location,count,value)=>{if(GL.currentContext.version>=2){count&&GLctx.uniform1iv(webglGetUniformLocation(location),HEAP32,value>>2,count);return}if(count<=288){var view=miniTempWebGLIntBuffers[count];for(var i=0;i<count;++i){view[i]=HEAP32[value+4*i>>2]}}else{var view=HEAP32.subarray(value>>2,value+count*4>>2)}GLctx.uniform1iv(webglGetUniformLocation(location),view)}
_emscripten_glUniform1iv = (location, count, value) => { if (count && !cwHold(location, HEAP32.slice(value >> 2, (value >> 2) + count))) GLctx.uniform1iv(webglGetUniformLocation(location), HEAP32, value >> 2, count); }

// was: (location,v0)=>{GLctx.uniform1ui(webglGetUniformLocation(location),v0)}
_emscripten_glUniform1ui = (location, v0) => {
	if (cwMute(location)) return;
	const c = cwKnown(location), k = location * 17; if (c) { if (c[k] === 1 && c[k + 1] === (v0 | 0)) return; c[k] = 1; c[k + 1] = v0; }
	GLctx.uniform1ui(webglGetUniformLocation(location), v0);
}

// was: (location,count,value)=>{count&&GLctx.uniform1uiv(webglGetUniformLocation(location),HEAPU32,value>>2,count)}
_emscripten_glUniform1uiv = (location, count, value) => { if (count && !cwMute(location) && !cwSame(location, count, value, 1)) GLctx.uniform1uiv(webglGetUniformLocation(location), HEAPU32, value >> 2, count); }

// was: (location,count,value)=>{if(GL.currentContext.version>=2){count&&GLctx.uniform3fv(webglGetUniformLocation(location),HEAPF32,value>>2,count*3);return}if(count<=96){count*=3;var view=miniTempWebGLFloatBuffers[count];for(var i=0;i<count;i+=3){view[i]=HEAPF32[value+4*i>>2];view[i+1]=HEAPF32[value+(4*i+4)>>2];view[i+2]=HEAPF32[value+(4*i+8)>>2]}}else{var view=HEAPF32.subarray(value>>2,value+count*12>>2)}GLctx.uniform3fv(webglGetUniformLocation(location),view)}
_emscripten_glUniform3fv = (location, count, value) => { if (count && !cwMute(location) && !cwSame(location, count, value, 3)) GLctx.uniform3fv(webglGetUniformLocation(location), HEAPF32, value >> 2, count * 3); }

// was: (location,v0,v1,v2,v3)=>{GLctx.uniform4f(webglGetUniformLocation(location),v0,v1,v2,v3)}
_emscripten_glUniform4f = (location, v0, v1, v2, v3) => { if (cwMute(location)) return; cwForget(location, 1); GLctx.uniform4f(webglGetUniformLocation(location), v0, v1, v2, v3); }

// was: (location,count,value)=>{if(GL.currentContext.version>=2){count&&GLctx.uniform4fv(webglGetUniformLocation(location),HEAPF32,value>>2,count*4);return}if(count<=72){var view=miniTempWebGLFloatBuffers[4*count];var heap=HEAPF32;value=value>>2;count*=4;for(var i=0;i<count;i+=4){var dst=value+i;view[i]=heap[dst];view[i+1]=heap[dst+1];view[i+2]=heap[dst+2];view[i+3]=heap[dst+3]}}else{var view=HEAPF32.subarray(value>>2,value+count*16>>2)}GLctx.uniform4fv(webglGetUniformLocation(location),view)}
_emscripten_glUniform4fv = (location, count, value) => { if (count && !cwMute(location) && !cwSame(location, count, value, 4)) GLctx.uniform4fv(webglGetUniformLocation(location), HEAPF32, value >> 2, count * 4); }

// was: (location,count,transpose,value)=>{if(GL.currentContext.version>=2){count&&GLctx.uniformMatrix4fv(webglGetUniformLocation(location),!!transpose,HEAPF32,value>>2,count*16);return}if(count<=18){var view=miniTempWebGLFloatBuffers[16*count];var heap=HEAPF32;value=value>>2;count*=16;for(var i=0;i<count;i+=16){var dst=value+i;view[i]=heap[dst];view[i+1]=heap[dst+1];view[i+2]=heap[dst+2];view[i+3]=heap[dst+3];view[i+4]=heap[dst+4];view[i+5]=heap[dst+5];view[i+6]=heap[dst+6];view[i+7]=heap[dst+7];view[i+8]=heap[dst+8];view[i+9]=heap[dst+9];view[i+10]=heap[dst+10];view[i+11]=heap[dst+11];view[i+12]=heap[dst+12];view[i+13]=heap[dst+13];view[i+14]=heap[dst+14];view[i+15]=heap[dst+15]}}else{var view=HEAPF32.subarray(value>>2,value+count*64>>2)}GLctx.uniformMatrix4fv(webglGetUniformLocation(location),!!transpose,view)}
_emscripten_glUniformMatrix4fv = (location, count, transpose, value) => { if (count && !cwMute(location) && !(transpose ? cwForget(location, count) : cwSame(location, count, value, 16))) GLctx.uniformMatrix4fv(webglGetUniformLocation(location), !!transpose, HEAPF32, value >> 2, count * 16); }

// was: x0=>GLctx.enable(x0)
_emscripten_glEnable = (what) => { if (cwCap.get(what) !== true) { cwCap.set(what, true); GLctx.enable(what); } }

// was: x0=>GLctx.disable(x0)
_emscripten_glDisable = (what) => { if (cwCap.get(what) !== false) { cwCap.set(what, false); GLctx.disable(what); } }
