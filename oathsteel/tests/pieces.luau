-- the body of a hero in stiff pieces, as Models.luau builds it where a mesh cannot bend, for art/film.mjs:
--   lune run pieces.luau Quillon out.filmr
local fs, luau, roblox, serde, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde"), require("@lune/process")
local env = table.clone(roblox)
local Codec = luau.load(fs.readFile("../src/ReplicatedStorage/Oathsteel/Shared/ArtCodec.luau"), { debugName = "ArtCodec", environment = env, codegenEnabled = true })()
local file = buffer.fromstring(fs.readFile("../dist/art/" .. process.args[1] .. ".bin"))
local text, at = Codec.open(file)
local head = serde.decode("json", text)
local info = head.parts.mesh
local raw = buffer.fromstring(serde.decompress("zstd", buffer.readstring(file, at + info.at, info.size)))
local m = Codec.mesh(raw, info)
local n0, t0 = #m.place, #m.corners / 3
local clock = os.clock()
local pieces = Codec.pieces(m)
local took, tris = os.clock() - clock, 0
for _, p in pieces do tris += #p.corners / 3 end
print(("%-13s %d pieces, corners %d -> %d, triangles %d -> %d, %.2f s"):format(process.args[1], #pieces, n0, #m.place, t0, tris, took))
if not process.args[2] then return end
local out = buffer.create(8 + 1280 + tris * 3 * 64 + tris * 12)
buffer.writeu32(out, 0, tris * 3) buffer.writeu32(out, 4, tris)
local function f32(o, ...) for i, x in { ... } do buffer.writef32(out, o + (i - 1) * 4, x) end end
for i, b in head.bones do
	local c = { roblox.CFrame.new(table.unpack(b.cf)):Inverse():GetComponents() }
	f32(8 + (i - 1) * 64, c[4], c[7], c[10], 0, c[5], c[8], c[11], 0, c[6], c[9], c[12], 0, c[1], c[2], c[3], 1)
end
local o, k = 1288, 0
for _, p in pieces do
	local b, w = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	for i, x in p.blend do b[i], w[i] = x[1] - 1, x[2] end
	for _, i in p.corners do
		local P, N, U = m.place[i], m.normal[i], m.sheet[i]
		f32(o, P.X, P.Y, P.Z, N.X, N.Y, N.Z, U.X, U.Y, w[1], w[2], w[3], w[4], b[1], b[2], b[3], b[4])
		o += 64
		buffer.writeu32(out, 1288 + tris * 192 + k * 4, k)
		k += 1
	end
end
fs.writeFile(process.args[2], buffer.tostring(out))
