-- the grounds of all maps: is every place reachable, does nothing stand where a hero has to go, and is
-- the big field the same for both sides? With "dump" the plan of each ground is written for field.py.
local fs, luau, serde, process = require("@lune/fs"), require("@lune/luau"), require("@lune/serde"), require("@lune/process")
local ROOT = "../src/ReplicatedStorage/Oathsteel/Shared/"
local function load(name) return luau.load(fs.readFile(ROOT .. name .. ".luau"), { debugName = name })() end
local Field, Maps = load("Field"), load("Maps")
local R, STEP = 1.6, 2
local out, bad = {}, {}
local function check(ok, text) if not ok then bad[#bad + 1] = text end end

for _, m in Maps.List do
	for _, kind in { "duel", "field" } do
		local g = m[kind]
		if g then
			local name = m.id .. " " .. kind
			local f = Field.new(g)
			local hx, hz = g.hx or g.radius, g.hz or g.radius
			local function free(x, z)
				local a, b = f:hold(x, z, R, false)
				return math.abs(a - x) + math.abs(b - z) < 0.01
			end
			-- flood from the first spawn
			local start = g.spawns and g.spawns[1] or { 0, g.spawn }
			local seen, queue, n = {}, { { math.round(start[1] / STEP), math.round(start[2] / STEP) } }, 0
			while #queue > 0 do
				local c = table.remove(queue)
				local k = c[1] * 1000 + c[2]
				if not seen[k] and math.abs(c[1] * STEP) <= hx and math.abs(c[2] * STEP) <= hz and free(c[1] * STEP, c[2] * STEP) then
					seen[k] = true
					n += 1
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do queue[#queue + 1] = { c[1] + d[1], c[2] + d[2] } end
				end
			end
			local function reached(x, z) return seen[math.round(x / STEP) * 1000 + math.round(z / STEP)] == true end
			-- every free place belongs to the same ground: no closed pockets
			local pockets = 0
			for x = -hx, hx, STEP do
				for z = -hz, hz, STEP do
					if free(x, z) and not reached(x, z) and (x * x + z * z < (g.radius or 1e9) ^ 2) then pockets += 1 end
				end
			end
			check(pockets == 0, name .. ": " .. pockets .. " free places cannot be reached")
			local way = 0
			if kind == "field" then
				for _, z in g.zones do
					for i = 0, 11 do
						local a = i / 12 * math.pi * 2
						check(reached(z.x + math.cos(a) * z.r * 0.8, z.z + math.sin(a) * z.r * 0.8), name .. ": zone " .. z.id .. " is blocked")
					end
				end
				for _, s in g.spawns do
					check(free(s[1], s[2]) and free(-s[1], -s[2]), name .. ": a spawn is blocked")
				end
				-- the same ground after half a turn
				for x = -hx, hx, 3 do for z = -hz, hz, 3 do check(free(x, z) == free(-x, -z), name .. " is not even at " .. x .. "," .. z) end end
				for i, p in g.nodes do check(free(p[1], p[2]), name .. ": way point " .. i .. " stands in a wall (" .. p[1] .. "," .. p[2] .. ")") end
				-- walking from everywhere to every zone along the way points
				local rng = Random and Random.new(5) or nil
				for t = 1, 260 do
					local x, z
					repeat x, z = math.random() * 2 * hx - hx, math.random() * 2 * hz - hz until reached(x, z) and free(x, z)
					local goal = g.zones[t % 3 + 1]
					local px, pz, len = x, z, 0
					local keep = f:near(goal.x, goal.z)
					for _ = 1, 2400 do
						local wx, wz = f:way(px, pz, goal.x, goal.z, keep)
						local dx, dz = wx - px, wz - pz
						local d = math.sqrt(dx * dx + dz * dz)
						if math.sqrt((goal.x - px) ^ 2 + (goal.z - pz) ^ 2) < 3 then break end
						px, pz = f:hold(px + dx / math.max(d, 0.01) * 0.6, pz + dz / math.max(d, 0.01) * 0.6, R, false)
						len += 0.6
					end
					check(math.sqrt((goal.x - px) ^ 2 + (goal.z - pz) ^ 2) < 3, ("%s: no way from %.0f,%.0f to %s, stuck at %.0f,%.0f"):format(name, x, z, goal.id, px, pz))
				end
				local s = g.spawns[2]
				for _, z in g.zones do
					local _, _, d = f:way(s[1], s[2], z.x, z.z)
					print(("   %s: spawn to %s %.0f studs, %.1f s at a sprint"):format(m.id, z.id, d, d / 17.5))
				end
			else
				check(free(0, g.spawn) and free(0, -g.spawn) and free(7, g.spawn) and free(-7, -g.spawn), name .. ": the start is blocked")
			end
			out[#out + 1] = { name = m.id .. "_" .. kind, hx = hx, hz = hz, radius = g.radius, solids = g.solids or {}, zones = g.zones or {}, nodes = g.nodes or {}, spawns = g.spawns or { { 0, g.spawn }, { 0, -g.spawn } }, area = n * STEP * STEP }
		end
	end
end
if table.find(process.args, "dump") then fs.writeFile("shots/fields.json", serde.encode("json", out)) end
for i, b in bad do if i <= 12 then print("FAIL", b) end end
print(#bad == 0 and "ok fields" or "BAD fields " .. #bad)
