// A map written by tests/scene.luau in a browser, close to how the engine shows it: smooth terrain made of
// 4 stud cells, parts with their colours, sun or moon with shadows.
//   node ground_view.mjs scene.json out.png view[,view...] [size=960x540]     view: x:y:z:tx:ty:tz[:fov]
import { createRequire } from "module"
import fs from "fs"
import { execFileSync } from "child_process"
const { chromium } = createRequire(import.meta.url)("playwright")
const OUT = process.env.ART_OUT || "/tmp/claude-0/s/025640417456/scratchpad/bl/out"
const THREE = process.env.ART_THREE || "/tmp/claude-0/s/025640417456/scratchpad/three/node_modules/three/build"
const [file, out, views, ...rest] = process.argv.slice(2)
const opt = Object.fromEntries(rest.map(a => a.split("=")))
const [w, h] = (opt.size || "960x540").split("x").map(Number)
const d = JSON.parse(fs.readFileSync(file))

// ---- terrain: how full every cell is and with what. The surface of a cell that is full lies half a cell
// outside it, one that holds little ends near its middle (see Client/Land.luau)
const NX = 190, NY = 78, NZ = 190, X0 = -380, Y0 = -84, Z0 = -380, C = 4
const occ = new Float32Array(NX * NY * NZ), kind = new Uint8Array(NX * NY * NZ), names = ["Air"]
let water = null
for (const [k, c, s, m] of d.fills) {
	const inv = (x, y, z) => { x -= c[0]; y -= c[1]; z -= c[2]; return [c[3] * x + c[6] * y + c[9] * z, c[4] * x + c[7] * y + c[10] * z, c[5] * x + c[8] * y + c[11] * z] }
	const half = k == "b" ? s.map(v => v / 2) : k == "c" ? [s[0], s[1] / 2, s[2]] : s
	if (m == "Water") { water = Math.max(water ?? -1e9, c[1] + half[1]); continue }
	const ext = [0, 1, 2].map(i => Math.abs(c[3 + i * 3]) * half[0] + Math.abs(c[4 + i * 3]) * half[1] + Math.abs(c[5 + i * 3]) * half[2] + C)
	const lo = [X0, Y0, Z0].map((o, i) => Math.max(0, Math.floor((c[i] - ext[i] - o) / C))), hi = [X0, Y0, Z0].map((o, i) => Math.min([NX, NY, NZ][i] - 1, Math.ceil((c[i] + ext[i] - o) / C)))
	let id = names.indexOf(m); if (id < 0) id = names.push(m) - 1
	for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) for (let x = lo[0]; x <= hi[0]; x++) {
		const p = inv(X0 + (x + .5) * C, Y0 + (y + .5) * C, Z0 + (z + .5) * C)
		let f
		if (k == "b") f = Math.min(...[0, 1, 2].map(i => Math.min(1, Math.max(0, (half[i] - Math.abs(p[i])) / C + .5))))
		else if (k == "c") f = Math.min(Math.min(1, Math.max(0, (half[1] - Math.abs(p[1])) / C + .5)), Math.min(1, Math.max(0, (half[0] - Math.hypot(p[0], p[2])) / C + .5)))
		else f = Math.min(1, Math.max(0, (half[0] - Math.hypot(...p)) / C + .5))
		if (f <= 0) continue
		const i = x + NX * (z + NZ * y)
		if (m == "Air") occ[i] = Math.min(occ[i], 1 - f)
		else { if (f >= .5 || occ[i] <= 0) kind[i] = id; occ[i] = Math.max(occ[i], f) }
	}
}
const BASE = { Rock: [.4, .4, .43], Snow: [.9, .93, .97], Grass: [.35, .45, .28], Ground: [.4, .36, .3], Ice: [.6, .75, .85], Pavement: [.5, .5, .52], Limestone: [.6, .58, .52] }
const kit = d.parts.some(p => p[0].startsWith("Mesh:"))
if (kit) execFileSync(process.env.ART_PY || "/tmp/claude-0/s/025640417456/scratchpad/bl/venv/bin/python", [new URL("kit_bin.py", import.meta.url).pathname, OUT])
const P = [], N = [], K = [], I = [], at = new Int32Array(NX * NY * NZ).fill(-1), idx = (x, y, z) => x + NX * (z + NZ * y)
const lin = v => Math.pow(v, 2.2)
for (let y = 0; y < NY - 1; y++) for (let z = 0; z < NZ - 1; z++) for (let x = 0; x < NX - 1; x++) {
	const v = []; let in_ = 0
	for (let q = 0; q < 8; q++) { const o = occ[idx(x + (q & 1), y + (q >> 1 & 1), z + (q >> 2))]; v.push(o); if (o > .02) in_++ }
	if (in_ == 0 || in_ == 8) continue
	let n = 0, s = [0, 0, 0]
	for (const [a, b] of [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]) if (v[a] > .02 != v[b] > .02) { const t = v[a] > .02 ? v[a] : 1 - v[b]; n++; for (let i = 0; i < 3; i++) s[i] += (a >> i & 1) + ((b >> i & 1) - (a >> i & 1)) * t }
	at[idx(x, y, z)] = P.length / 3
	P.push(X0 + (x + .5 + s[0] / n) * C, Y0 + (y + .5 + s[1] / n) * C, Z0 + (z + .5 + s[2] / n) * C)
	const g = [0, 1, 2].map(i => { let e = 0; for (let q = 0; q < 8; q++) e += (q >> i & 1 ? 1 : -1) * v[q]; return -e }), L = Math.hypot(...g) || 1
	N.push(g[0] / L, g[1] / L, g[2] / L)
	const c = [0, 0, 0]; let W = 0
	for (let q = 0; q < 8; q++) if (v[q] > .02) { const m = names[kind[idx(x + (q & 1), y + (q >> 1 & 1), z + (q >> 2))]], co = d.colours[m] || BASE[m] || [.5, .5, .5], w = 1 + 3 * (q >> 1 & 1); for (let i = 0; i < 3; i++) c[i] += co[i] * w; W += w }
	K.push(...c.map(q => lin(q / W)))
}
for (let y = 1; y < NY - 1; y++) for (let z = 1; z < NZ - 1; z++) for (let x = 1; x < NX - 1; x++) {
	const a = occ[idx(x, y, z)] > .02
	for (const [b, q] of [[idx(x + 1, y, z), [[0, -1, -1], [0, 0, -1], [0, 0, 0], [0, -1, 0]]], [idx(x, y + 1, z), [[-1, 0, -1], [-1, 0, 0], [0, 0, 0], [0, 0, -1]]], [idx(x, y, z + 1), [[-1, -1, 0], [0, -1, 0], [0, 0, 0], [-1, 0, 0]]]]) {
		if (a == occ[b] > .02) continue
		const v = q.map(o => at[idx(x + o[0], y + o[1], z + o[2])])
		if (v.includes(-1)) continue
		I.push(...(a ? [v[0], v[1], v[2], v[0], v[2], v[3]] : [v[0], v[2], v[1], v[0], v[3], v[2]]))
	}
}
const f32 = a => Buffer.from(new Float32Array(a).buffer), u32 = a => Buffer.from(new Uint32Array(a).buffer)
const land = Buffer.concat([u32([P.length / 3, I.length]), f32(P), f32(N), f32(K), u32(I)])

const page_ = `<body style="margin:0"><script type="importmap">{"imports":{"three":"http://film/three/three.module.js"}}</script><script type=module>
import * as T from "three"
const MOOD = {
	arena: { sun: [.55, .30, -.55], light: 0xffba78, power: 3.0, top: [.26, .20, .30], low: [.80, .50, .38], glow: [.9, .5, .3], hemi: [0xb49a9c, 0x6a4a44, 1.0], fog: [0xa87866, 60, 620], exposure: 1.0 },
	frost: { sun: [.5, .72, .48], light: 0xf0f4ff, power: 3.0, top: [.42, .54, .74], low: [.78, .84, .92], glow: [.5, .5, .5], hemi: [0xc4d2ec, 0x8890a4, 1.15], fog: [0xb8c4d6, 40, 520], exposure: .92 },
	moon: { sun: [.70, .62, .35], light: 0xaac4ff, power: 2.5, top: [.03, .05, .12], low: [.13, .19, .33], glow: [.5, .6, .8], hemi: [0x6c86c8, 0x28304a, 1.1], fog: [0x26344f, 40, 430], exposure: 1.25 },
}
window.draw = async job => {
	const D = await (await fetch("http://film/scene.json")).json(), buf = await (await fetch("http://film/land.bin")).arrayBuffer(), O = MOOD[D.mood]
	const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true }); r.setSize(job.w, job.h); document.body.append(r.domElement)
	r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.toneMapping = T.ACESFilmicToneMapping; r.toneMappingExposure = O.exposure
	const s = new T.Scene(), sun = new T.Vector3(...O.sun).normalize(), v3 = a => "vec3(" + a.map(x => x.toFixed(3)).join(",") + ")"
	const sky = new T.Mesh(new T.SphereGeometry(1300, 48, 24), new T.ShaderMaterial({ side: T.BackSide, depthWrite: false, fog: false, uniforms: { S: { value: sun } }, vertexShader: "varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.); }",
		fragmentShader: "varying vec3 d; uniform vec3 S; void main(){ vec3 v = normalize(d); float a = max(dot(v, S), 0.); vec3 c = mix(" + v3(O.low) + "," + v3(O.top) + ", smoothstep(-.02, .55, v.y)); c += " + v3(O.glow) + " * (pow(a, 24.) * .35 + 5. * smoothstep(.9992, .9995, a)); gl_FragColor = vec4(c, 1.); }" }))
	s.add(sky)
	const pm = new T.PMREMGenerator(r), es = new T.Scene(); es.add(sky.clone()); s.environment = pm.fromScene(es, 0.02).texture; s.environmentIntensity = .5
	s.fog = new T.Fog(...O.fog)
	const L = new T.DirectionalLight(O.light, O.power); L.castShadow = true; Object.assign(L.shadow.camera, { left: -130, right: 130, top: 130, bottom: -130, near: 10, far: 520 }); L.shadow.mapSize.set(4096, 4096); L.shadow.bias = -0.0006; L.shadow.normalBias = 0.1; L.position.copy(sun).multiplyScalar(260); s.add(L)
	s.add(new T.HemisphereLight(...O.hemi))
	const [nv, ni] = new Uint32Array(buf, 0, 2), g = new T.BufferGeometry()
	g.setAttribute("position", new T.BufferAttribute(new Float32Array(buf, 8, nv * 3), 3)); g.setAttribute("normal", new T.BufferAttribute(new Float32Array(buf, 8 + nv * 12, nv * 3), 3)); g.setAttribute("color", new T.BufferAttribute(new Float32Array(buf, 8 + nv * 24, nv * 3), 3)); g.setIndex(new T.BufferAttribute(new Uint32Array(buf, 8 + nv * 36, ni), 1))
	const land = new T.Mesh(g, new T.MeshStandardMaterial({ vertexColors: true, roughness: .95, side: T.DoubleSide })); land.castShadow = land.receiveShadow = true; s.add(land)
	if (job.water !== null) { const q = new T.Mesh(new T.PlaneGeometry(1600, 1600), new T.MeshStandardMaterial({ color: 0x0c2230, roughness: .12, metalness: .3 })); q.rotation.x = -Math.PI / 2; q.position.y = job.water; q.receiveShadow = true; s.add(q) }
	const tri = (...f) => { const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(f.flat(2), 3)); g.computeVertexNormals(); return g }
	const a = .5, W = tri([[-a, -a, -a], [a, -a, a], [-a, -a, a]], [[-a, -a, -a], [a, -a, -a], [a, -a, a]], [[-a, -a, a], [a, -a, a], [a, a, a]], [[-a, -a, a], [a, a, a], [-a, a, a]], [[-a, -a, -a], [-a, -a, a], [-a, a, a]], [[a, -a, -a], [a, a, a], [a, -a, a]], [[-a, -a, -a], [a, a, a], [a, -a, -a]], [[-a, -a, -a], [-a, a, a], [a, a, a]])
	// a corner wedge is highest above (+x, -z)
	const Q = tri([[-a, -a, -a], [a, -a, a], [-a, -a, a]], [[-a, -a, -a], [a, -a, -a], [a, -a, a]], [[-a, -a, -a], [a, a, -a], [a, -a, -a]], [[a, -a, -a], [a, a, -a], [a, -a, a]], [[-a, -a, a], [a, -a, a], [a, a, -a]], [[-a, -a, -a], [-a, -a, a], [a, a, -a]])
	const cyl = new T.CylinderGeometry(.5, .5, 1, 24); cyl.rotateZ(Math.PI / 2)
	const shape = { Block: new T.BoxGeometry(1, 1, 1), Ball: new T.SphereGeometry(.5, 20, 14), Cylinder: cyl, Wedge: W, Corner: Q }, mats = {}, m4 = new T.Matrix4()
	if (job.kit) {
		const buf = await (await fetch("http://film/kit.bin")).arrayBuffer(), idx = await (await fetch("http://film/kit.idx")).json()
		for (const [n, k] of Object.entries(idx)) { const g = new T.BufferGeometry(); for (const [a, b, z] of [["position", "V", 3], ["normal", "N", 3], ["uv", "UV", 2], ["color", "C", 3]]) g.setAttribute(a, new T.BufferAttribute(new Float32Array(buf, k[b][0], k[b][1]), z)); g.setIndex(new T.BufferAttribute(new Uint32Array(buf, k.T[0], k.T[1]), 1)); g.computeBoundingBox(); const c = g.boundingBox.getCenter(new T.Vector3()), q = g.boundingBox.getSize(new T.Vector3()); g.translate(-c.x, -c.y, -c.z).scale(1 / q.x, 1 / q.y, 1 / q.z); shape["Mesh:" + n] = g }
		const tex = async (k, c) => { const t = await new T.TextureLoader().loadAsync("http://film/craft_" + k + ".png"); t.anisotropy = 8; t.flipY = false; if (c) t.colorSpace = T.SRGBColorSpace; return t }
		mats.craft = new T.MeshStandardMaterial({ map: await tex("color", 1), normalMap: await tex("normal"), roughnessMap: await tex("rough"), vertexColors: true, normalScale: new T.Vector2(1, -1) })
	}
	const lin = c => new T.Color(...c).convertSRGBToLinear()
	const sets = {}
	for (const p of D.parts) (sets[p[0] + p[4] + (p[5] > 0)] ||= []).push(p)
	for (const list of Object.values(sets)) {
		const p = list[0], neon = p[4] == "Neon" || p[4] == "CrackedLava", o = new T.InstancedMesh(shape[p[0]], p[0].startsWith("Mesh:") ? mats.craft : neon ? new T.MeshBasicMaterial() : new T.MeshStandardMaterial({ roughness: p[4] == "Metal" ? .45 : p[4] == "Glass" ? .1 : .9, metalness: p[4] == "Metal" ? .7 : 0, side: T.DoubleSide, transparent: p[5] > 0, opacity: 1 - p[5] }), list.length)
		list.forEach((p, i) => { const c = p[1]; m4.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1).scale(new T.Vector3(...p[2])); o.setMatrixAt(i, m4); o.setColorAt(i, lin(p[3]))
			if (p[6]) { const l = new T.PointLight(new T.Color(p[6][2], p[6][3], p[6][4]), 90 * p[6][1], p[6][0] * 1.4, 1.6); l.position.set(c[0], c[1] + 1, c[2]); s.add(l) } })
		o.castShadow = !neon; o.receiveShadow = true; o.frustumCulled = false; s.add(o)
	}
	const cam = new T.PerspectiveCamera(50, job.w / job.h, .3, 1500), pics = []
	for (const v of job.views) { cam.fov = v[6] || 60; cam.updateProjectionMatrix(); cam.position.set(v[0], v[1], v[2]); cam.lookAt(v[3], v[4], v[5]); r.render(s, cam); pics.push(r.domElement.toDataURL("image/png")) }
	return pics
}; window.ready = 1</script>`
const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] })
const p = await b.newPage({ viewport: { width: w, height: h } })
p.on("console", m => { if (!/GPU stall/.test(m.text())) console.log(m.text().slice(0, 300)) }); p.on("pageerror", e => console.log("ERR", e.message))
const cors = { "access-control-allow-origin": "*" }
await p.route("http://film/**", r => { const u = new URL(r.request().url()).pathname.slice(1)
	if (u == "land.bin") return r.fulfill({ body: land, headers: cors })
	if (u == "scene.json") return r.fulfill({ path: file, headers: cors })
	return u ? r.fulfill({ path: u.startsWith("three/") ? `${THREE}/${u.slice(6)}` : `${OUT}/${u}`, headers: cors, ...(u.endsWith(".js") ? { contentType: "text/javascript" } : {}) }) : r.fulfill({ body: page_, contentType: "text/html" }) })
await p.goto("http://film/"); await p.waitForFunction("window.ready")
const list = views.split(",").map(v => v.split(":").map(Number))
const pics = await p.evaluate(j => draw(j), { views: list, w, h, water, kit })
pics.forEach((u, i) => fs.writeFileSync(pics.length > 1 ? out.replace(/\.png$/, `_${i + 1}.png`) : out, Buffer.from(u.split(",")[1], "base64")))
await b.close()
