// Pictures of single pieces out of grounds.npz, side by side:  node piece_view.mjs out.png Name[@yaw[@pitch]] ... [size=480] [craft=craft2]
import { createRequire } from "module"
import { execFileSync } from "child_process"
const { chromium } = createRequire(import.meta.url)("playwright")
const OUT = process.env.ART_OUT || "/tmp/claude-0/s/025640417456/scratchpad/bl/out"
const THREE = process.env.ART_THREE || "/tmp/claude-0/s/025640417456/scratchpad/three/node_modules/three/build"
const PY = process.env.ART_PY || "/tmp/claude-0/s/025640417456/scratchpad/bl/venv/bin/python"
const [out, ...args] = process.argv.slice(2)
const craft = (args.find(a => a.startsWith("craft=")) || "craft=craft").slice(6)
const size = Number((args.find(a => a.startsWith("size=")) || "size=480").slice(5)), names = args.filter(a => !a.includes("="))
execFileSync(PY, ["kit_bin.py", OUT])
const page_ = `<body style="margin:0"><script type="importmap">{"imports":{"three":"http://film/three/three.module.js"}}</script><script type=module>
import * as T from "three"
window.draw = async job => {
	const buf = await (await fetch("http://film/kit.bin")).arrayBuffer(), idx = await (await fetch("http://film/kit.idx")).json()
	const n = job.names.length, cols = Math.min(4, n), rows = Math.ceil(n / cols)
	const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true }); r.setSize(cols * job.size, rows * job.size); document.body.append(r.domElement); r.setScissorTest(true)
	r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.toneMapping = T.ACESFilmicToneMapping
	const sheet = async (n, more) => {
		const tex = async (k, c) => { const t = await new T.TextureLoader().loadAsync("http://film/" + n + "_" + k + ".png"); t.anisotropy = 8; t.flipY = false; if (c) t.colorSpace = T.SRGBColorSpace; return t }
		return new T.MeshStandardMaterial({ map: await tex("color", 1), normalMap: await tex("normal"), roughnessMap: await tex("rough"), vertexColors: true, normalScale: new T.Vector2(1, 1), ...more })
	}
	const wood = await sheet(job.craft, {}), leaf = job.names.some(q => idx[q.split("@")[0] + "_leaf"]) || job.names.some(q => q.includes("_leaf")) ? await sheet("leaf", { alphaTest: .5 }) : null
	for (const [i, q] of job.names.entries()) {
		const [name, yaw = "35", pitch = "18"] = q.split("@"), box = new T.Box3(), list = []
		for (const n of [name, name + "_leaf"]) {
			const k = idx[n]; if (!k) continue
			const g = new T.BufferGeometry()
			for (const [a, b, z] of [["position", "V", 3], ["normal", "N", 3], ["uv", "UV", 2], ["color", "C", 3]]) g.setAttribute(a, new T.BufferAttribute(new Float32Array(buf, k[b][0], k[b][1]), z))
			g.setIndex(new T.BufferAttribute(new Uint32Array(buf, k.T[0], k.T[1]), 1)); g.computeBoundingBox(); box.union(g.boundingBox)
			const o = new T.Mesh(g, n.endsWith("_leaf") ? leaf : wood); o.castShadow = o.receiveShadow = true; list.push(o)
		}
		const ball = box.getBoundingSphere(new T.Sphere())
		const s = new T.Scene(), c = ball.center, R = ball.radius; s.add(...list); s.background = new T.Color(0x8fa0b4)
		const f = new T.Mesh(new T.PlaneGeometry(400, 400), new T.MeshStandardMaterial({ color: 0x7c8078 })); f.rotation.x = -Math.PI / 2; f.position.y = -0.02; f.receiveShadow = true; s.add(f)
		const L = new T.DirectionalLight(0xfff0d8, 3); L.position.copy(c).add(new T.Vector3(1, 1.4, .8).multiplyScalar(R * 2)); L.target.position.copy(c); L.castShadow = true; Object.assign(L.shadow.camera, { left: -R * 1.4, right: R * 1.4, top: R * 1.4, bottom: -R * 1.4, near: .1, far: R * 6 }); L.shadow.mapSize.set(2048, 2048); L.shadow.normalBias = .03 * R / 8; s.add(L, L.target, new T.HemisphereLight(0xc4d4ee, 0x60584c, 1.5))
		const cam = new T.PerspectiveCamera(32, 1, .1, 900), y = yaw * Math.PI / 180, p = pitch * Math.PI / 180; cam.position.set(Math.sin(y) * Math.cos(p), Math.sin(p), Math.cos(y) * Math.cos(p)).multiplyScalar(R * 3.5).add(c); cam.lookAt(c)
		const x = i % cols * job.size, z = (rows - 1 - Math.floor(i / cols)) * job.size; r.setViewport(x, z, job.size, job.size); r.setScissor(x, z, job.size, job.size); r.render(s, cam)
	}
	return r.domElement.toDataURL("image/png")
}; window.ready = 1</script>`
import fs from "fs"
const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] })
const p = await b.newPage()
p.on("console", m => { if (!/GPU stall/.test(m.text())) console.log(m.text().slice(0, 300)) }); p.on("pageerror", e => console.log("ERR", e.message))
await p.route("http://film/**", r => { const u = new URL(r.request().url()).pathname.slice(1); return u ? r.fulfill({ path: u.startsWith("three/") ? `${THREE}/${u.slice(6)}` : `${OUT}/${u}`, headers: { "access-control-allow-origin": "*" }, ...(u.endsWith(".js") ? { contentType: "text/javascript" } : {}) }) : r.fulfill({ body: page_, contentType: "text/html" }) })
await p.goto("http://film/"); await p.waitForFunction("window.ready")
fs.writeFileSync(out, Buffer.from((await p.evaluate(j => draw(j), { names, size, craft })).split(",")[1], "base64"))
await b.close()
