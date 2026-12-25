// Many poses of the finished models in one picture, within seconds (WebGL), to judge how a hero moves:
//   node film.mjs out.png poses.json columns yaw [view=8.5] [cell=300x300] [skin=1] [rigid=1]
// rigid=1 shows the body in pieces, the way Models.luau builds it where a mesh cannot bend.
// poses.json comes from tests/pose.luau. The grid on the ground is one stud wide and stands still in the world,
// so a foot that slides shows at once.
import { createRequire } from "module"
import fs from "fs"
import { execFileSync } from "child_process"
const { chromium } = createRequire(import.meta.url)("playwright")
const OUT = process.env.ART_OUT || "/tmp/claude-0/s/025640417456/scratchpad/bl/out"
const PY = process.env.ART_PY || "/tmp/claude-0/s/025640417456/scratchpad/bl/venv/bin/python"
const [out, file, cols = "8", yaw = "35", ...rest] = process.argv.slice(2)
const opt = Object.fromEntries(rest.map(a => a.split("=")))
const view = +(opt.view || 8.5), [cw, ch] = (opt.cell || "300x300").split("x").map(Number), skin = opt.skin || "1", end = opt.rigid ? ".filmr" : ".film"
const poses = JSON.parse(fs.readFileSync(file))
const heroes = [...new Set(poses.map(p => p.hero))]
for (const h of heroes) {
	const bin = `${OUT}/${h}${end}`
	if (opt.rigid) execFileSync("lune", ["run", "pieces.luau", h, bin], { cwd: new URL("../tests", import.meta.url).pathname, stdio: "inherit" })
	else if (!fs.existsSync(bin) || fs.statSync(bin).mtimeMs < fs.statSync(`${OUT}/${h}.npz`).mtimeMs) execFileSync(PY, ["-c", `
import numpy as np, sys
z = np.load(sys.argv[1]); V, N, UV, W, T, K = z["V"], z["N"], z["UV"], z["W"], z["T"], z["K"]
j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); w = w / w.sum(1, keepdims=True)
f = open(sys.argv[2], "wb"); np.array([len(V), len(T)], np.uint32).tofile(f)
np.linalg.inv(K).transpose(0, 2, 1).astype(np.float32).tofile(f)
np.concatenate([V, N, UV, w, j.astype(np.float32)], 1).astype(np.float32).tofile(f); T.astype(np.uint32).tofile(f)`, `${OUT}/${h}.npz`, bin])
}
const page_ = `<canvas id=c></canvas><script>
const BONES = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split(" ")
const VS = \`#version 300 es
layout(location=0) in vec3 P; layout(location=1) in vec3 N; layout(location=2) in vec2 U; layout(location=3) in vec4 W; layout(location=4) in vec4 J;
uniform mat4 B[20]; uniform mat3 R; uniform vec4 cam; uniform float flat_; out vec3 p, n; out vec2 u;
void main() {
	mat4 M = B[int(J.x)]*W.x + B[int(J.y)]*W.y + B[int(J.z)]*W.z + B[int(J.w)]*W.w;
	p = (M * vec4(P, 1)).xyz; n = mat3(M) * N; u = U;
	if (flat_ > 0.5) { p += vec3(0.55, -1, 0.5) * max(p.y, 0.); p.y = 0.01; }
	vec3 q = R * p; q.y -= cam.z;
	float s = .16, c = .987; // looks down a little
	gl_Position = vec4(-q.x * cam.x, (q.y * c + q.z * s) * cam.y, (q.z * c - q.y * s) * .02, 1);
}\`
const FS = \`#version 300 es
precision highp float; in vec3 p, n; in vec2 u; out vec4 o; uniform float flat_; uniform mat3 R;
uniform sampler2D C, Q, G, M;
vec3 sky(vec3 d, float r) { float t = clamp(d.y * .5 + .5, 0., 1.); float k = mix(.06, .5, r);
	return mix(vec3(.05,.045,.05), mix(vec3(1.05,.78,.6), vec3(.34,.42,.6), smoothstep(.5, .95, t)), smoothstep(.5 - k, .5 + k, t)); }
void main() {
	if (flat_ > 0.5) { o = vec4(.10,.095,.10,1); return; }
	vec3 N = normalize(n), a = dFdx(p), b = dFdy(p); vec2 s = dFdx(u), t = dFdy(u);
	vec3 bp = cross(b, N), ap = cross(N, a); vec3 T = bp * s.x + ap * t.x, Bt = bp * s.y + ap * t.y;
	float k = inversesqrt(max(max(dot(T,T), dot(Bt,Bt)), 1e-12)); vec3 m = texture(Q, u).xyz * 2. - 1.;
	N = normalize(T * k * m.x - Bt * k * m.y + N * m.z);
	vec3 c = pow(texture(C, u).rgb, vec3(2.2)); float r = clamp(texture(G, u).r, .08, 1.), me = texture(M, u).r;
	vec3 V = normalize(transpose(R) * vec3(0, .16, -1)), f0 = mix(vec3(.04), c, me); vec3 L = normalize(transpose(R) * vec3(.55, 1., -.75)), H = normalize(L + V);
	float nl = max(dot(N, L), 0.), nv = max(dot(N, V), .02), nh = max(dot(N, H), 0.), a2 = r*r*r*r, d = nh*nh*(a2-1.)+1.;
	vec3 F = f0 + (1. - f0) * pow(1. - max(dot(H, V), 0.), 5.); float g = (r+1.)*(r+1.)/8.;
	vec3 sp = F * (a2 / (3.14159*d*d)) / (4. * (nl*(1.-g)+g) * (nv*(1.-g)+g));
	vec3 lit = (c * (1. - me) / 3.14159 + sp) * nl * vec3(3.6, 3.2, 2.8);
	vec3 Fe = f0 + (max(vec3(1. - r), f0) - f0) * pow(1. - nv, 5.);
	lit += c * (1. - me) * mix(vec3(.16,.14,.14), vec3(.5,.52,.62), N.y * .5 + .5) + sky(reflect(-V, N), r) * Fe * mix(1., .7, r);
	lit *= .95; lit = (lit*(2.51*lit+.03))/(lit*(2.43*lit+.59)+.14); o = vec4(pow(clamp(lit, 0., 1.), vec3(1./2.2)), 1);
}\`
const GV = \`#version 300 es
layout(location=0) in vec3 P; uniform mat3 R; uniform vec4 cam; out vec3 p;
void main() { p = P; vec3 q = R * P; q.y -= cam.z; gl_Position = vec4(-q.x * cam.x, (q.y * .987 + q.z * .16) * cam.y, (q.z * .987 - q.y * .16) * .02, 1); }\`
const GF = \`#version 300 es
precision highp float; in vec3 p; out vec4 o; uniform vec4 at;
void main() { vec2 w = at.xy + mat2(at.z, -at.w, at.w, at.z) * p.xz; vec2 g = abs(fract(w + .5) - .5) / fwidth(w); vec2 h = abs(fract(w / 5. + .5) - .5) / fwidth(w / 5.);
	float a = 1. - min(min(g.x, g.y), 1.), b = 1. - min(min(h.x, h.y) * .5, 1.); o = vec4(vec3(.27,.26,.28) + a * .06 + b * .14, 1); }\`
async function draw(job) {
	const c = document.getElementById("c"), rows = Math.ceil(job.poses.length / job.cols); c.width = job.cw * job.cols; c.height = job.ch * rows
	const gl = c.getContext("webgl2", { preserveDrawingBuffer: true, antialias: true })
	const prog = (v, f) => { const p = gl.createProgram(); for (const [k, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const x = gl.createShader(k); gl.shaderSource(x, s); gl.compileShader(x); if (!gl.getShaderParameter(x, gl.COMPILE_STATUS)) throw gl.getShaderInfoLog(x); gl.attachShader(p, x) } gl.linkProgram(p); return p }
	const P = prog(VS, FS), Gp = prog(GV, GF), loc = {}; for (const n of ["B", "R", "cam", "flat_", "C", "Q", "G", "M"]) loc[n] = gl.getUniformLocation(P, n)
	const models = {}
	await Promise.all(job.heroes.map(async h => {
		const d = await (await fetch("http://film/" + h + job.end)).arrayBuffer(), [nv, nt] = new Uint32Array(d, 0, 2), inv = new Float32Array(d, 8, 320)
		const vao = gl.createVertexArray(); gl.bindVertexArray(vao); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(d, 8 + 1280, nv * 16), gl.STATIC_DRAW)
		let o = 0; [3, 3, 2, 4, 4].forEach((n, i) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, 64, o * 4); o += n })
		gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint32Array(d, 8 + 1280 + nv * 64, nt * 3), gl.STATIC_DRAW); gl.bindVertexArray(null)
		const tex = await Promise.all(["color" + job.skin, "normal", "rough", "metal"].map(async k => { const b = await createImageBitmap(await (await fetch("http://film/" + h + "_" + k + ".png")).blob(), { colorSpaceConversion: "none" }); const t = gl.createTexture(); return [t, b] }))
		for (const [t, b] of tex) { gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, b); gl.generateMipmap(gl.TEXTURE_2D); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR) }
		models[h] = { vao, nt, inv, tex: tex.map(x => x[0]) }
	}))
	const q = gl.createVertexArray(); gl.bindVertexArray(q); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-30, 0, -30, 30, 0, -30, 30, 0, 30, -30, 0, -30, 30, 0, 30, -30, 0, 30]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 0, 0); gl.bindVertexArray(null)
	gl.enable(gl.DEPTH_TEST); gl.enable(gl.SCISSOR_TEST); gl.clearColor(.36, .35, .38, 1)
	job.poses.forEach((s, i) => {
		const x = (i % job.cols) * job.cw, y = c.height - (Math.floor(i / job.cols) + 1) * job.ch; gl.viewport(x, y, job.cw, job.ch); gl.scissor(x, y, job.cw, job.ch); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT)
		const a = (s.yaw ?? job.yaw) * Math.PI / 180, R = [Math.cos(a), 0, Math.sin(a), 0, 1, 0, -Math.sin(a), 0, Math.cos(a)], cam = [2 / job.view, 2 / (job.view * job.ch / job.cw), job.view * job.ch / job.cw * .43, 0]
		const r = s.root || [0, 0, 0]
		gl.useProgram(Gp); gl.uniformMatrix3fv(gl.getUniformLocation(Gp, "R"), false, R); gl.uniform4fv(gl.getUniformLocation(Gp, "cam"), cam); gl.uniform4f(gl.getUniformLocation(Gp, "at"), r[0], r[1], Math.cos(r[2]), Math.sin(r[2])); gl.bindVertexArray(q); gl.drawArrays(gl.TRIANGLES, 0, 6)
		const m = models[s.hero], B = new Float32Array(320)
		BONES.forEach((b, k) => { const A = s[b], I = m.inv.subarray(k * 16, k * 16 + 16); for (let col = 0; col < 4; col++) for (let row = 0; row < 4; row++) { let v = 0; for (let j = 0; j < 4; j++) v += A[row * 4 + j] * I[col * 4 + j]; B[k * 16 + col * 4 + row] = v } })
		gl.useProgram(P); gl.uniformMatrix4fv(loc.B, false, B); gl.uniformMatrix3fv(loc.R, false, R); gl.uniform4fv(loc.cam, cam)
		m.tex.forEach((t, k) => { gl.activeTexture(gl.TEXTURE0 + k); gl.bindTexture(gl.TEXTURE_2D, t) }); gl.uniform1i(loc.C, 0); gl.uniform1i(loc.Q, 1); gl.uniform1i(loc.G, 2); gl.uniform1i(loc.M, 3)
		gl.bindVertexArray(m.vao); for (const f of [1, 0]) { gl.uniform1f(loc.flat_, f); gl.drawElements(gl.TRIANGLES, m.nt * 3, gl.UNSIGNED_INT, 0) }
	})
	return c.toDataURL("image/png")
}</script>`
const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] })
const p = await b.newPage()
p.on("console", m => console.log(m.text()))
await p.route("http://film/**", r => { const u = new URL(r.request().url()).pathname.slice(1); return u ? r.fulfill({ path: `${OUT}/${u}`, headers: { "access-control-allow-origin": "*" } }) : r.fulfill({ body: page_, contentType: "text/html" }) })
await p.goto("http://film/")
const url = await p.evaluate(j => draw(j), { poses, heroes, cols: Math.min(+cols, poses.length), cw, ch, view, yaw: +yaw, skin, end })
fs.writeFileSync(out, Buffer.from(url.split(",")[1], "base64"))
await b.close()
