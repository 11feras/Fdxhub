-- Finishes the place file written by `rojo build`: runs the game's own arena builder on it, so the ring and its
-- light are there as soon as the place is opened. The terrain follows when the server starts.
--   lune run tools/place.luau build/raw.rbxl build/Oathsteel.rbxl
local fs, luau, roblox, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/process")
local place = roblox.deserializePlace(fs.readFile(process.args[1]))
local ws = place:GetService("Workspace")

local Random = {}
function Random.new(seed)
	local at = seed
	local function draw()
		at = at * 16807 % 2147483647
		return at / 2147483647
	end
	for _ = 1, 5 do draw() end
	local r = {}
	function r.NextNumber(_, a, b) return a and a + draw() * (b - a) or draw() end
	function r.NextInteger(_, a, b) return a + math.floor(draw() * (b - a + 1)) end
	return r
end

local done = {}
local function req(m)
	if done[m] == nil then
		local env = table.clone(roblox)
		env.game, env.workspace, env.script, env.Random, env.require = place, ws, m, Random, req
		done[m] = luau.load(m.Source, { debugName = m.Name, environment = env })()
	end
	return done[m]
end
if ws:FindFirstChildOfClass("Terrain") == nil then roblox.Instance.new("Terrain").Parent = ws end
req(place:GetService("ReplicatedStorage").Oathsteel.Client.World).build(true)

-- the view on opening the place
local eye = roblox.Instance.new("Camera")
eye.CFrame = roblox.CFrame.lookAt(roblox.Vector3.new(-17, 12, 47), roblox.Vector3.new(0, 4, 0))
eye.Focus, eye.FieldOfView, eye.Parent = roblox.CFrame.new(0, 4, 0), 60, ws
ws.CurrentCamera = eye

fs.writeFile(process.args[2], roblox.serializePlace(place))
local n = 0
for _, d in ws.OathWorld:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
print("arena of", n, "parts")
