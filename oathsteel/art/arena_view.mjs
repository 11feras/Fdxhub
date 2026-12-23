// The arena in a browser, close to how the game lights it (sunset sky, sun shadows, fire light):
//   node arena_view.mjs out.png view[,view...] [size=960x540] [heroes=1] [plain=1]   (heroes: poses in out/duel.json, two in the ring, one in the hall)
// views: names from VIEWS below or x:y:z:tx:ty:tz[:fov], or a screen written by tests/dump.luau (a.json): its camera and
// fighters are drawn into a.bg.png, over which tests/draw.js lays the interface
import { createRequire } from "module"
import fs from "fs"
const { chromium } = createRequire(import.meta.url)("playwright")
const OUT = process.env.ART_OUT || "/tmp/claude-0/s/025640417456/scratchpad/bl/out"
const THREE = process.env.ART_THREE || "/tmp/claude-0/s/025640417456/scratchpad/three/node_modules/three/build"
const [out, views, ...rest] = process.argv.slice(2)
const opt = Object.fromEntries(rest.map(a => a.split("=")))
const [w, h] = (opt.size || "960x540").split("x").map(Number)
const VIEWS = {
	duel: [9, 5.4, 14, -2, 2.7, -3, 52], duel2: [14, 5.4, -9, -4, 2.7, 2, 52], sun: [18, 5.2, 3, -20, 6, -1, 54], north: [0, 6, -22, 0, 11, 44, 58], south: [4, 6, 22, 0, 11, -44, 58],
	statue: [-5, 4.5, 24, -1.5, 11, 44, 50], floor: [3, 3.2, 8, 0, 0, 0, 55], window: [16, 5, 22, 20, 12, 41, 55], broken: [2, 5, -20, 0, 12, -44, 60], top: [-70, 62, 74, 0, 0, 0, 50], ledge: [-24, 5, 6, -60, 1, -4, 58], menu: [-3.4, 5.55, 434.5, -3.4, 4.3, 420, 40],
}
const BONES = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split(" ")
const list = views.split(",").map(v => {
	if (!v.endsWith(".json")) return { eye: VIEWS[v] || v.split(":").map(Number) }
	const d = JSON.parse(fs.readFileSync(v)), f = d.film
	return { file: v.replace(/\.json$/, ".bg.png"), w: d.w, h: d.h, cam: f.cam, fov: f.fov, men: f.men.map(m => ({ hero: m.hero, skin: m.skin, file: m.hero + ".film", bones: BONES.map(b => [...m.bones[b], 0, 0, 0, 1]), at: [0, 0, 0], turn: 0 })) }
})
const page_ = `<body style="margin:0"><script type="importmap">{"imports":{"three":"http://film/three/three.module.js"}}</script><script type=module>
import * as T from "three"
const FACTION = { Crown: [196,160,92], Rime: [128,178,204], Lantern: [206,62,50], Jade: [74,178,124], Tide: [224,134,58] }
window.draw = async job => {
	const A = await (await fetch("http://film/arena.json")).json(), buf = await (await fetch("http://film/arena.bin")).arrayBuffer(), idx = await (await fetch("http://film/arena.idx")).json()
	const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true }); r.setSize(job.w, job.h); document.body.append(r.domElement)
	r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.toneMapping = T.ACESFilmicToneMapping; r.toneMappingExposure = 1.0
	const s = new T.Scene(), sun = new T.Vector3(-0.978, 0.208, 0.009)
	// sky: a dome painted by a shader, also used for reflections
	const sky = new T.Mesh(new T.SphereGeometry(900, 48, 24), new T.ShaderMaterial({ side: T.BackSide, depthWrite: false, uniforms: { S: { value: sun } }, vertexShader: "varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.); }",
		fragmentShader: "varying vec3 d; uniform vec3 S; void main(){ vec3 v = normalize(d); float t = v.y, a = max(dot(v, normalize(S)), 0.); vec3 c = mix(vec3(.80,.40,.24), vec3(.26,.27,.42), smoothstep(-.02, .5, t)); c = mix(c, vec3(1.7,.85,.36), pow(a, 5.) * .75); c += vec3(7.,4.2,2.) * pow(a, 700.); if (t < 0.) c = mix(c, vec3(.30,.12,.08), smoothstep(0., -.3, t)); gl_FragColor = vec4(c, 1.); }" }))
	s.add(sky)
	const pm = new T.PMREMGenerator(r), es = new T.Scene(); es.add(sky.clone()); s.environment = pm.fromScene(es, 0.02).texture; s.environmentIntensity = 0.55
	s.fog = new T.Fog(0xb07a5c, 60, 620)
	const L = new T.DirectionalLight(0xffc48a, 4.2); L.position.copy(sun).multiplyScalar(140); L.castShadow = true; Object.assign(L.shadow.camera, { left: -62, right: 62, top: 40, bottom: -40, near: 10, far: 320 }); L.shadow.mapSize.set(4096, 4096); L.shadow.bias = -0.0006; L.shadow.normalBias = 0.05; s.add(L)
	s.add(new T.HemisphereLight(0x8a86a8, 0x4a3028, 0.7))
	const tex = async (n, c) => { const t = await new T.TextureLoader().loadAsync("http://film/" + n); t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 8; t.flipY = false; if (c) t.colorSpace = T.SRGBColorSpace; return t }
	const M = {}
	for (const k of ["stone", "pave"]) M[k] = new T.MeshStandardMaterial(job.plain ? { color: 0x8c857c, vertexColors: true } : { map: await tex(k + "_color.png", 1), normalMap: await tex(k + "_normal.png"), roughnessMap: await tex(k + "_rough.png"), vertexColors: true, metalness: 0, normalScale: new T.Vector2(1, -1) })
	const flat = (c, o) => new T.MeshStandardMaterial({ color: new T.Color(c[0] / 255, c[1] / 255, c[2] / 255).convertSRGBToLinear(), vertexColors: true, side: T.DoubleSide, ...o })
	const mat = (p, look) => { const c = p[8]; if (look.mat == "stone" || look.mat == "pave") return M[look.mat]
		const key = look.mat + (c || ""); return M[key] ||= look.mat == "bronze" ? flat(c == "gold" ? [214, 170, 90] : [122, 92, 54], { metalness: .85, roughness: .42 }) : look.mat == "iron" ? flat([52, 48, 48], { metalness: .7, roughness: .6 }) : look.mat == "cloth" ? flat((FACTION[c] || [120, 30, 30]).map(v => v * .62), { roughness: .95 }) : new T.MeshBasicMaterial({ color: 0xffa050 }) }
	const G = {}
	for (const [n, m] of Object.entries(idx)) { const g = new T.BufferGeometry(); for (const [k, a, z] of [["position", "V", 3], ["normal", "N", 3], ["uv", "UV", 2], ["color", "C", 3]]) g.setAttribute(k, new T.BufferAttribute(new Float32Array(buf, m[a][0], m[a][1]), z)); g.setIndex(new T.BufferAttribute(new Uint32Array(buf, m.T[0], m.T[1]), 1)); G[n] = g }
	const D = Math.PI / 180
	for (const p of [...A.place.ring, ...A.place.hall]) { const o = new T.Mesh(G[p[0]], mat(p, A.look[p[0]])); o.position.set(p[1], p[2], p[3]); o.rotation.set(p[4] * D, p[5] * D, p[6] * D, "YXZ"); o.scale.setScalar(p[7]); o.castShadow = !/Floor|Seal|Sigil|Circle|Keep|Cliff/.test(p[0]); o.receiveShadow = true; s.add(o)
		if (p[0] == "Brazier") { const l = new T.PointLight(0xff8e3e, 260, 34, 1.7); l.position.set(p[1], p[2] + 6, p[3]); s.add(l); const f = new T.Mesh(new T.SphereGeometry(.75, 10, 8), new T.MeshBasicMaterial({ color: 0xffb060 })); f.scale.y = 1.5; f.position.set(p[1], p[2] + 5.2, p[3]); s.add(f) } }
	const fill = async (men, room) => { for (const m of men) { const d = await (await fetch("http://film/" + m.file)).arrayBuffer(), [nv, nt] = new Uint32Array(d, 0, 2), inv = new Float32Array(d, 8, 320), a = new Float32Array(d, 1288, nv * 16), P = new Float32Array(nv * 3), N = new Float32Array(nv * 3), U = new Float32Array(nv * 2)
		const B = m.bones.map((A, k) => { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let q = 0; q < 4; q++) { let v = 0; for (let j = 0; j < 4; j++) v += A[q * 4 + j] * inv[k * 16 + c * 4 + j]; o[c * 4 + q] = v } return o })
		for (let i = 0; i < nv; i++) { const e = i * 16; U[i * 2] = a[e + 6]; U[i * 2 + 1] = a[e + 7]; for (let j = 0; j < 4; j++) { const w = a[e + 8 + j], b = B[a[e + 12 + j]]; if (w) for (let q = 0; q < 3; q++) { P[i * 3 + q] += w * (b[q] * a[e] + b[4 + q] * a[e + 1] + b[8 + q] * a[e + 2] + b[12 + q]); N[i * 3 + q] += w * (b[q] * a[e + 3] + b[4 + q] * a[e + 4] + b[8 + q] * a[e + 5]) } } }
		const g = new T.BufferGeometry(); g.setAttribute("position", new T.BufferAttribute(P, 3)); g.setAttribute("normal", new T.BufferAttribute(N, 3)); g.setAttribute("uv", new T.BufferAttribute(U, 2)); g.setIndex(new T.BufferAttribute(new Uint32Array(d, 1288 + nv * 64, nt * 3), 1))
		const t = k => tex(m.hero + "_" + k + ".png", k[0] == "c"), o = new T.Mesh(g, new T.MeshStandardMaterial({ map: await t("color" + (m.skin || 1)), normalMap: await t("normal"), roughnessMap: await t("rough"), metalnessMap: await t("metal"), metalness: 1, side: T.DoubleSide, normalScale: new T.Vector2(1, -1) })); o.position.set(...m.at); o.rotation.y = m.turn; o.castShadow = o.receiveShadow = true; room.add(o) } }
	const crowd = new T.Group(); s.add(crowd); await fill(job.men, crowd)
	const cam = new T.PerspectiveCamera(50, job.w / job.h, .3, 1500), pics = []
	for (const q of job.views) { const v = q.eye || [q.cam[3], q.cam[7], q.cam[11]], own = new T.Group(); crowd.visible = !q.men; s.add(own); if (q.men) await fill(q.men, own); if (q.w) { r.setSize(q.w, q.h); cam.aspect = q.w / q.h }
		const far = v[2] > 250 ? 420 : 0; L.position.copy(sun).multiplyScalar(140); L.position.z += far; L.target.position.set(0, 0, far); L.target.updateMatrixWorld(); cam.fov = q.fov || v[6] || 52; cam.updateProjectionMatrix(); cam.position.set(v[0], v[1], v[2]);
		if (q.cam) { const c = q.cam; cam.quaternion.setFromRotationMatrix(new T.Matrix4().set(c[0], c[1], c[2], 0, c[4], c[5], c[6], 0, c[8], c[9], c[10], 0, 0, 0, 0, 1)) } else cam.lookAt(v[3], v[4], v[5]); r.render(s, cam); s.remove(own); pics.push(r.domElement.toDataURL("image/png")) }
	return pics
}; window.ready = 1</script>`
// the meshes as one block of numbers
import { execFileSync } from "child_process"
const PY = process.env.ART_PY || "/tmp/claude-0/s/025640417456/scratchpad/bl/venv/bin/python"
execFileSync(PY, ["-c", `
import numpy as np, json, sys
O = sys.argv[1]; z = np.load(O + "/arena.npz"); hues = np.array(json.load(open(O + "/arena.json"))["hues"]); out, idx, at = [], {}, 0
for k in z.files:
    n, a = k.split("."); v = z[k]
    if a == "C": v = (hues[v // 32] * ((v % 32) / 24)[:, None]) ** 2.2
    v = v.astype(np.uint32 if a == "T" else np.float32).ravel(); idx.setdefault(n, {})[a] = [at, len(v)]; out.append(v.tobytes()); at += len(out[-1])
open(O + "/arena.bin", "wb").write(b"".join(out)); json.dump(idx, open(O + "/arena.idx", "w"))`, OUT])
let men = []
if (opt.heroes) { const p = JSON.parse(fs.readFileSync(`${OUT}/duel.json`)); men = p.map((q, i) => ({ hero: q.hero, file: q.hero + ".film", bones: BONES.map(b => q[b]), at: [[2.2, 0, 4.2], [-4.4, 0, -3.8], [0, .95, 420]][i], turn: [.69, Math.PI + .69, Math.PI + .28][i] })) }
const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] })
const p = await b.newPage({ viewport: { width: w, height: h } })
p.on("console", m => { if (!/GPU stall/.test(m.text())) console.log(m.text().slice(0, 300)) }); p.on("pageerror", e => console.log("ERR", e.message))
await p.route("http://film/**", r => { const u = new URL(r.request().url()).pathname.slice(1); return u ? r.fulfill({ path: u.startsWith("three/") ? `${THREE}/${u.slice(6)}` : `${OUT}/${u}`, headers: { "access-control-allow-origin": "*" }, ...(u.endsWith(".js") ? { contentType: "text/javascript" } : {}) }) : r.fulfill({ body: page_, contentType: "text/html" }) })
await p.goto("http://film/"); await p.waitForFunction("window.ready")
const pics = await p.evaluate(j => draw(j), { views: list, w, h, men, plain: !!opt.plain })
pics.forEach((u, i) => fs.writeFileSync(list[i].file || (pics.length > 1 ? out.replace(/\.png$/, `_${i + 1}.png`) : out), Buffer.from(u.split(",")[1], "base64")))
await b.close()
