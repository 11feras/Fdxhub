-- Local rehearsal: the real server script and the real client scripts in one Lua process, joined by
-- stand-in remotes with lag and loss, on a simulated clock. Real layout maths and real input events.
local b64 = require("./b64")
local fs, luau, roblox, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde")
local workshop = require("./workshop")
local ROOT = "../src/"
local Inst = roblox.Instance
local Enum, V2, UDim2 = roblox.Enum, roblox.Vector2, roblox.UDim2

local function Random_new(seed)
	local st = seed or math.random(1, 2 ^ 30)
	local function r() st = (st * 16807) % 2147483647 return st / 2147483647 end
	return { NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * r() end, NextInteger = function(_, a, b) return a + math.floor(r() * (b - a + 1)) end }
end

return function(o)
	o = o or {}
	local l = { o = o, clock = 0, warns = {}, sent = {}, got = {}, errors = {}, W = o.w or 1280, H = o.h or 720, tweens = 0 }
	local rng = Random_new(o.seed or 5)

	------------------------------------------------ scheduler on the simulated clock
	local queue, n = {}, 0
	local function push(at, co, ...)
		n += 1
		table.insert(queue, { at = at, n = n, co = co, args = table.pack(...) })
	end
	local function resume(co, ...)
		local ok, e = coroutine.resume(co, ...)
		if not ok then table.insert(l.errors, tostring(e) .. "\n" .. debug.traceback(co)) end
	end
	local task = {}
	function task.spawn(f, ...)
		local co = type(f) == "thread" and f or coroutine.create(f)
		resume(co, ...)
		return co
	end
	function task.defer(f, ...) local co = type(f) == "thread" and f or coroutine.create(f) push(l.clock, co, ...) return co end
	function task.delay(t, f, ...) local co = type(f) == "thread" and f or coroutine.create(f) push(l.clock + (t or 0), co, ...) return co end
	function task.wait(t)
		local from = l.clock
		push(l.clock + (t or 0), coroutine.running())
		coroutine.yield()
		return l.clock - from
	end
	l.sleep, l.spawn = task.wait, task.spawn
	function task.cancel(co) for i, q in queue do if q.co == co then table.remove(queue, i) break end end end
	local function pump()
		local due = {}
		for i = #queue, 1, -1 do if queue[i].at <= l.clock then table.insert(due, table.remove(queue, i)) end end
		table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
		for _, q in due do resume(q.co, table.unpack(q.args, 1, q.args.n)) end
	end

	------------------------------------------------ signals
	local function signal()
		local s = { fns = {} }
		function s.Connect(_, fn) table.insert(s.fns, fn) return { Disconnect = function() local i = table.find(s.fns, fn) if i then table.remove(s.fns, i) end end } end
		function s.Once(_, fn) return s:Connect(fn) end
		function s.Wait() local co = coroutine.running() local c c = s:Connect(function(...) c.Disconnect() resume(co, ...) end) return coroutine.yield() end
		function s.fire(_, ...) for _, fn in table.clone(s.fns) do task.spawn(fn, ...) end end
		return s
	end
	l.signal = signal
	local sigs = setmetatable({}, { __mode = "k" })
	local function sigOf(i, name)
		local m = sigs[i]
		if not m then m = { of = i } sigs[i] = m end -- of: keeps the button alive while nobody but its signal knows it
		if not m[name] then m[name] = signal() end
		return m[name]
	end
	l.sig = sigOf
	local function prop(class, name, get, set) pcall(roblox.implementProperty, class, name, get, set) end
	for c, list in { GuiButton = { "Activated", "MouseButton1Down", "MouseButton1Up" }, GuiObject = { "MouseEnter", "MouseLeave", "InputBegan", "InputEnded", "InputChanged" }, Instance = { "Destroying" } } do
		for _, p in list do prop(c, p, function(i) return sigOf(i, p) end) end
	end
	pcall(roblox.implementMethod, "Instance", "WaitForChild", function(i, k) return i:FindFirstChild(k) or error("waits for ever for " .. k) end)
	roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(i, p) return sigOf(i, "Changed_" .. p) end)
	local calls = {}
	l.calls = calls
	local function count(class, name) roblox.implementMethod(class, name, function(...)
		calls[class .. "." .. name] = (calls[class .. "." .. name] or 0) + 1
		if o.watch and o.watch[name] then o.watch[name](...) end
	end) end
	for _, m in { "Clear", "FillBlock", "FillCylinder", "FillBall", "SetMaterialColor", "FillRegion", "FillWedge" } do count("Terrain", m) end
	count("ParticleEmitter", "Emit") count("Sound", "Play") count("Sound", "Stop") count("HapticEffect", "Play") count("AudioTextToSpeech", "Play") count("AudioTextToSpeech", "LoadAsync")
	pcall(roblox.implementMethod, "Workspace", "BulkMoveTo", function(_, parts, frames)
		assert(#parts == #frames, "BulkMoveTo needs a frame for every part")
		for i, p in parts do p.CFrame = frames[i] end
	end)
	-- where an attachment is in the world (WorldCFrame)
	local function base(i) return i.Parent and i.Parent:IsA("BasePart") and i.Parent.CFrame or roblox.CFrame.new() end
	-- how far a part is faded for this player alone (LocalTransparencyModifier): never saved, 0 at first
	local faded = setmetatable({}, { __mode = "k" })
	prop("BasePart", "RigFade", function(i) return faded[i] or 0 end, function(i, v) faded[i] = v end)
	prop("Attachment", "RigWorld", function(i) return base(i) * i.CFrame end, function(i, v) i.CFrame = base(i):ToObjectSpace(v) end)

	------------------------------------------------ the data model
	local game = Inst.new("DataModel")
	local ws = game:GetService("Workspace")
	Inst.new("Terrain").Parent = ws
	local cam = { ViewportSize = V2.new(l.W, l.H), CameraType = Enum.CameraType.Custom, CFrame = roblox.CFrame.new(), Focus = roblox.CFrame.new(), FieldOfView = 70 }
	l.cam = cam
	local camSig = signal()
	function cam.GetPropertyChangedSignal() return camSig end
	-- the point of the screen (pixels) where a place in the world is drawn
	function cam.WorldToViewportPoint(_, w)
		local p = cam.CFrame:PointToObjectSpace(w)
		local t = math.tan(math.rad(cam.FieldOfView / 2))
		local z = -p.Z
		local d = math.max(z, 0.01)
		local x, y = p.X / (d * t) * l.H / 2 + l.W / 2, -p.Y / (d * t) * l.H / 2 + l.H / 2
		return roblox.Vector3.new(x, y, z), z > 0 and x >= 0 and x <= l.W and y >= 0 and y <= l.H
	end
	pcall(roblox.implementProperty, "Workspace", "RigCamera", function() return cam end, function() end)
	local workspace = ws
	l.workspace, l.roblox = ws, roblox

	local host = Inst.new("Folder")
	host.Name = "Screen"
	l.host = host
	local function isGui(i) return i:IsA("GuiBase2d") end

	------------------------------------------------ layout: absolute boxes the way the engine computes them
	local TEXTW = { [32] = 0.29, [73] = 0.32, [105] = 0.27, [108] = 0.27, [109] = 0.95, [77] = 0.9, [87] = 1.02, [119] = 0.86, [116] = 0.38, [102] = 0.36, [114] = 0.4, [46] = 0.26, [44] = 0.26, [58] = 0.26, [33] = 0.28, [39] = 0.22, [49] = 0.4 }
	local function plain(s) return (s:gsub("<[^>]->", "")) end
	local function wide(s, size)
		local w = 0
		for _, c in utf8.codes(s) do w += TEXTW[c] or (c >= 65 and c <= 90 and 0.73) or 0.61 end
		return w * size
	end
	local function lines(t, w)
		local text = plain(t.Text)
		if not t.TextWrapped then return select(2, text:gsub("\n", "")) + 1 end
		local total = 0
		for para in (text .. "\n"):gmatch("(.-)\n") do
			local x, c = 0, 1
			for word in para:gmatch("%S+") do
				local ww = wide(word, t.TextSize)
				if x > 0 and x + ww > w then c += 1 x = 0 end
				x += ww + 0.29 * t.TextSize
			end
			total += c
		end
		return total
	end
	l.lines, l.wide, l.plain = lines, wide, plain
	local box -- [gui] = { x, y, w, h, scale }
	local function layout()
		box = {}
		local function place(g, px, py, pw, ph, scale, fx, fy)
			local s = g.Size
			local w, h = s.X.Scale * pw + s.X.Offset * scale, s.Y.Scale * ph + s.Y.Offset * scale
			local own = scale
			local us = g:FindFirstChildOfClass("UIScale")
			if us then own = scale * us.Scale end
			if us then w, h = w * us.Scale, h * us.Scale end
			local a, p = g.AnchorPoint, g.Position
			local x = fx or px + p.X.Scale * pw + p.X.Offset * scale - a.X * w
			local y = fy or py + p.Y.Scale * ph + p.Y.Offset * scale - a.Y * h
			local b = { x, y, w, h, own }
			box[g] = b
			-- children
			local cx, cy, cw, ch = x, y, w, h
			local pad = g:FindFirstChildOfClass("UIPadding")
			local scroll = g:IsA("ScrollingFrame")
			if scroll then cy -= g.CanvasPosition.Y * own end
			local pt, pb = 0, 0
			if pad then
				local pl, pr = pad.PaddingLeft.Offset * own, pad.PaddingRight.Offset * own
				pt, pb = pad.PaddingTop.Offset * own, pad.PaddingBottom.Offset * own
				cx, cw, cy, ch = cx + pl, cw - pl - pr, cy + pt, ch - pt - pb
			end
			local kids = {}
			for i, c in g:GetChildren() do if c:IsA("GuiObject") then kids[#kids + 1] = { c, i } end end
			local list, grid = g:FindFirstChildOfClass("UIListLayout"), g:FindFirstChildOfClass("UIGridLayout")
			local used = 0
			if list or grid then
				table.sort(kids, function(a, b) if a[1].LayoutOrder ~= b[1].LayoutOrder then return a[1].LayoutOrder < b[1].LayoutOrder end return a[2] < b[2] end)
			end
			if list then
				local gap = list.Padding.Offset * own
				local row = list.FillDirection == Enum.FillDirection.Horizontal
				local at = 0
				for _, k in kids do
					local c = k[1]
					if c.Visible then
						local r = row and place(c, cx, cy, cw, ch, own, cx + at, cy) or place(c, cx, cy, cw, ch, own, cx, cy + at)
						at += (row and r[3] or r[4]) + gap
					end
				end
				used = math.max(0, at - gap)
			elseif grid then
				local cs, cp = grid.CellSize, grid.CellPadding
				local gw, gh = cs.X.Scale * cw + cs.X.Offset * own, cs.Y.Scale * ch + cs.Y.Offset * own
				local dx, dy = gw + cp.X.Scale * cw + cp.X.Offset * own, gh + cp.Y.Scale * ch + cp.Y.Offset * own
				local per = math.max(1, math.floor((cw + dx - gw + 0.5) / dx))
				for i, k in kids do
					local c = k[1]
					local old = c.Size
					local r = place(c, cx, cy, gw, gh, own, cx + (i - 1) % per * dx, cy + (i - 1) // per * dy)
					-- a grid cell ignores the size of its child
					r[3], r[4] = gw, gh
					for _, d in c:GetChildren() do if d:IsA("GuiObject") then place(d, r[1], r[2], gw, gh, own) end end
				end
				used = #kids > 0 and ((#kids - 1) // per * dy + gh) or 0
			else
				for _, k in kids do
					local r = place(k[1], cx, cy, cw, ch, own)
					used = math.max(used, r[2] + r[4] - cy)
				end
			end
			if g.AutomaticSize == Enum.AutomaticSize.Y or g.AutomaticSize == Enum.AutomaticSize.XY then
				if g:IsA("TextLabel") and g.Text ~= "" then used = math.max(used, lines(g, cw / own) * g.TextSize * 1.2 * own) end
				local before = b[4]
				b[4] = math.max(b[4], used + pt + pb)
				if a.Y > 0 and not fy then b[2] -= a.Y * (b[4] - before) end
			end
			if scroll then b.canvas = used + pt + pb end
			return b
		end
		for _, g in host:GetChildren() do
			for _, c in g:GetChildren() do if c:IsA("GuiObject") then place(c, 0, 0, l.W, l.H, 1) end end
		end
	end
	l.layout = layout
	local dirty, laid = true, 0
	function l.fresh() dirty = true end
	local function boxOf(g)
		if dirty or not box or not box[g] then layout() dirty = false end
		return box[g] or { 0, 0, l.W, l.H, 1 }
	end
	l.box = boxOf
	prop("GuiBase2d", "RigSize", function(g) if g:IsA("LayerCollector") then return V2.new(l.W, l.H) end local b = boxOf(g) return V2.new(b[3], b[4]) end)
	prop("GuiBase2d", "RigPosition", function(g) if g:IsA("LayerCollector") then return V2.zero end local b = boxOf(g) return V2.new(b[1], b[2]) end)

	------------------------------------------------ tweens
	local active = {}
	local function mix(a, b, u)
		if type(a) == "number" then return a + (b - a) * u end
		if u >= 1 then return b end
		return a:Lerp(b, u)
	end
	local TweenService = {}
	function TweenService.Create(_, i, info, goal)
		l.tweens += 1
		for k in goal do local _ = i[k] end
		local mine
		return { Cancel = function()
			local at = mine and table.find(active, mine)
			if at then table.remove(active, at) end
		end, Play = function()
			local from = {}
			for k in goal do from[k] = i[k] end
			for j = #active, 1, -1 do
				local t = active[j]
				if t.i == i then for k in goal do t.goal[k] = nil end end
			end
			mine = { i = i, t = -(info[6] or 0), len = info[1] or 1, from = from, goal = table.clone(goal) }
			table.insert(active, mine)
		end }
	end
	local function tweens(dt)
		for j = #active, 1, -1 do
			local t = active[j]
			t.t += dt
			if t.t < 0 then continue end -- it waits first
			local u = math.min(1, t.t / t.len)
			local e = 1 - (1 - u) ^ 2
			for k, g in t.goal do t.i[k] = mix(t.from[k], g, u >= 1 and 1 or e) end
			if u >= 1 then table.remove(active, j) end
		end
	end

	------------------------------------------------ services
	local U = { InputBegan = signal(), InputEnded = signal(), InputChanged = signal(), WindowFocusReleased = signal(), GamepadConnected = signal(), GamepadDisconnected = signal(),
		TouchEnabled = o.touch == true, MouseEnabled = not o.touch and not o.console, KeyboardEnabled = not o.touch, GamepadEnabled = o.pad == true, MouseBehavior = Enum.MouseBehavior.Default, MouseIconEnabled = true,
		PreferredInput = o.pad and Enum.PreferredInput.Gamepad or o.touch and Enum.PreferredInput.Touch or Enum.PreferredInput.KeyboardAndMouse }
	function U.GetConnectedGamepads() return o.pad and { Enum.UserInputType.Gamepad1 } or {} end
	-- the names the engine gives for each kind of pad; o.nopad: one it does not know
	local PS, XB = { ButtonA = "ButtonCross", ButtonB = "ButtonCircle", ButtonX = "ButtonSquare", ButtonY = "ButtonTriangle" }, { ButtonL1 = "ButtonLB", ButtonR1 = "ButtonRB", ButtonL2 = "ButtonLT", ButtonR2 = "ButtonRT" }
	function U.GetStringForKeyCode(_, k) return not o.nopad and (o.xbox and XB or PS)[k.Name] or k.Name end
	l.U = U
	local G = { MenuOpened = signal(), MenuClosed = signal(), IsTenFootInterface = function() return o.console == true end, GetGuiInset = function() return V2.new(0, o.inset or 0) end, AutoSelectGuiEnabled = true, GuiNavigationEnabled = true }
	l.G = G
	local motors = {}
	l.motors = motors
	local heartbeat, bound, rs = signal(), {}, signal()
	local function wire(v, at)
		local t = type(v)
		if t == "table" and not v.isPlayer then
			assert(getmetatable(v) == nil, "metatable sent at " .. at)
			local out, arr, named = {}, 0, 0
			for k, x in v do
				if type(k) == "number" then arr += 1 elseif type(k) == "string" then named += 1 else error("bad key sent at " .. at) end
				out[k] = wire(x, at .. "." .. tostring(k))
			end
			assert(arr == 0 or named == 0, "mixed table sent at " .. at)
			assert(arr == #v, "array with holes sent at " .. at)
			return out
		end
		assert(t ~= "function" and t ~= "thread", t .. " sent at " .. at)
		return v
	end
	local wireQ, last, posted = {}, {}, 0
	local function post(ch, reliable, fn)
		if not reliable and rng:NextNumber() < (o.loss or 0) then return end
		local at = l.clock + (o.lag or 0) + rng:NextNumber() * (o.jitter or 0)
		if reliable then at = math.max(at, last[ch] or 0) last[ch] = at end
		posted += 1
		table.insert(wireQ, { at = at, n = posted, fn = fn })
	end
	local me = { isPlayer = true, GetNetworkPing = function() return 2 * (o.lag or 0) + (o.jitter or 0) end, Name = "Tester", DisplayName = "Tester", UserId = 1, Parent = ws }
	l.me = me
	local function remote(name, reliable)
		local r = { OnServerEvent = signal(), OnClientEvent = signal() }
		function r.FireServer(_, ...)
			local a = table.pack(...)
			for i = 1, a.n do a[i] = wire(a[i], name) end
			local key = name .. "." .. (type(a[1]) == "string" and a[1] or "")
			l.sent[key] = (l.sent[key] or 0) + 1
			post("up", reliable, function() r.OnServerEvent:fire(me, table.unpack(a, 1, a.n)) end)
		end
		function r.FireClient(_, who, ...)
			if who ~= me then return end
			local a = table.pack(...)
			for i = 1, a.n do a[i] = wire(a[i], name .. "[" .. i .. "]") end
			local key = name .. (type(a[1]) == "string" and "." .. a[1] or "")
			l.got[key] = (l.got[key] or 0) + 1
			post("down", reliable, function() r.OnClientEvent:fire(table.unpack(a, 1, a.n)) end)
		end
		return r
	end
	local remotes = { Lobby = remote("Lobby", true), Intent = remote("Intent", true), Move = remote("Move", false), Event = remote("Event", true), Snapshot = remote("Snapshot", false) }
	-- asks the server and waits for the answer, there and back over the same slow line
	remotes.Art = { InvokeServer = function(self, ...)
		local a, co = table.pack(...), coroutine.running()
		l.sent.Art = (l.sent.Art or 0) + 1
		post("up", true, function()
			local r = table.pack(self.OnServerInvoke(me, table.unpack(a, 1, a.n)))
			post("down", true, function() resume(co, table.unpack(r, 1, r.n)) end)
		end)
		return coroutine.yield()
	end }
	function remotes.FindFirstChild(_, k) return rawget(remotes, k) end
	l.remotes = remotes

	------------------------------------------------ modules
	local env = {}
	for k, v in roblox do env[k] = v end
	local os2 = { clock = function() return l.clock end, time = function(...) return ... == nil and o.date or os.time(...) end, date = os.date } -- o.date: the bots act the same every time
	env.workspace, env.Instance, env.task, env.os, env.shared = workspace, Inst, task, os2, {}
	env.Random = { new = Random_new }
	env.TweenInfo = { new = function(...) return { ... } end }
	env.warn = function(...) local t = {} for _, x in { ... } do t[#t + 1] = tostring(x) end local m = table.concat(t, " ") if not m:find("Mesh API unavailable") and not (o.allow and m:find(o.allow)) then table.insert(l.warns, m) end end
	env.tick, env.gcinfo = function() return l.clock end, function() return 0 end
	local sources = {}
	local function scan(dir)
		for _, n in fs.readDir(ROOT .. dir) do
			local p = dir .. "/" .. n
			if fs.isDir(ROOT .. p) then scan(p)
			elseif n:match("%.luau$") then sources[p:gsub("%.luau$", "")] = fs.readFile(ROOT .. p):gsub("AbsoluteSize", "RigSize"):gsub("AbsolutePosition", "RigPosition"):gsub("CurrentCamera", "RigCamera"):gsub("WorldCFrame", "RigWorld"):gsub("LocalTransparencyModifier", "RigFade"):gsub("l%.ImageContent = (%a+)", 'l:SetAttribute("Fixed", %1.opaque ~= nil)') end
		end
	end
	for _, d in { "ReplicatedStorage", "ServerScriptService", "StarterPlayer", "ReplicatedFirst" } do scan(d) end
	local function source(p) return assert(sources[p], "no such script: " .. p) end
	local cache = {}
	l.cache = cache
	local ref
	local function req(r)
		local p = assert(rawget(r, "__p"), "require of something that is not a module")
		if cache[p] ~= nil then return cache[p] end
		local e = table.clone(env)
		e.script, e.require = ref(p), req
		cache[p] = luau.load(source(p), { debugName = p, environment = e, codegenEnabled = true })()
		return cache[p]
	end
	function ref(path)
		return setmetatable({ __p = path }, { __index = function(_, k)
			if k == "Parent" then return ref(path:match("^(.*)/[^/]+$") or "") end
			if k == "WaitForChild" then return function(_, s) return s == "Remotes" and remotes or ref(path .. "/" .. s) end end
			if k == "FindFirstChild" then return function(_, s)
				if s == "Remotes" then return remotes end
				if s == "Models" and path == "ReplicatedStorage/Oathsteel" then return l.uploaded end
				for p in sources do if p == path .. "/" .. s or p:sub(1, #path + #s + 2) == path .. "/" .. s .. "/" then return ref(path .. "/" .. s) end end
				return nil
			end end
			if k == "Remotes" then return remotes end
			return ref(path .. "/" .. k)
		end })
	end
	function remotes.WaitForChild(_, k) return remotes[k] end
	l.req = function(p) return req(ref(p)) end
	-- a place whose models are uploaded: a table like dist/models.json
	if o.uploads then
		local e = table.clone(roblox)
		local root = Inst.new("Folder")
		luau.load(fs.readFile("../tools/models.luau"), { debugName = "models", environment = e })()(root, o.uploads, function(id, size, skinned)
			local m = Inst.new("MeshPart")
			m.MeshId, m.Size, m.InitialSize, m.HasSkinnedMesh = id, size, size, skinned
			return m
		end)
		l.uploaded = root.Models
	end
	local playerGui = Inst.new("Folder")
	local services = {
		ReplicatedStorage = { WaitForChild = function(_, k) return ref("ReplicatedStorage/" .. k) end },
		Players = { PlayerRemoving = signal(), PlayerAdded = signal(), GetPlayers = function() return { me } end, LocalPlayer = { WaitForChild = function(_, k) return k == "PlayerGui" and host or { FindFirstChild = function() end } end } },
		RunService = { IsStudio = function() return true end, Heartbeat = heartbeat, RenderStepped = rs, BindToRenderStep = function(_, name, _, fn) bound[name] = fn end },
		StarterGui = { SetCoreGuiEnabled = function() end, SetCore = function() end },
		UserInputService = U, GuiService = G, TweenService = TweenService,
		HapticService = { SetMotor = function(_, _, m, v) motors[m.Name] = v l.rumble = math.max(l.rumble or 0, v) end },
		AssetService = o.art and workshop(l, roblox) or o.plain and {} or { CreateEditableImage = function(_, s) return { WritePixelsBuffer = function(_, _, size, b) assert(size == s.Size and buffer.len(b) == size.X * size.Y * 4) end } end }, -- without: no mesh API, like a phone that has run out of its eight meshes
		EncodingService = { DecompressBuffer = function(_, b) return buffer.fromstring(serde.decompress("zstd", buffer.tostring(b))) end, Base64Decode = function(_, b) return b64.decode(b) end },
		HttpService = { JSONDecode = function(_, t) return serde.decode("json", t) end },
		ContentProvider = { PreloadAsync = function() if l.slowPictures then l.sleep(l.slowPictures) end end },
		DataStoreService = { GetDataStore = function() error("no store here") end },
		Debris = { AddItem = function() end },
		ReplicatedFirst = { RemoveDefaultLoadingScreen = function() end },
	}
	-- the hero files as they lie in the finished place: text pieces written by tools/pack.py
	services.ServerStorage = { FindFirstChild = function(_, n)
		if n ~= "OathsteelArt" or not o.art then return nil end
		return { FindFirstChild = function(_, hero)
			local home, set = "../build/art/" .. hero, {}
			if not fs.isDir(home) then return nil end
			for _, f in fs.readDir(home) do set[f:match("^(%d+)%.txt$")] = { Value = fs.readFile(home .. "/" .. f) } end
			return { GetChildren = function() local c = {} for _, v in set do c[#c + 1] = v end return c end, FindFirstChild = function(_, i) return set[i] end }
		end }
	end }
	env.Content = { fromObject = function(x) return { object = x } end, fromUri = function(x) return { opaque = x, SourceType = roblox.Enum.ContentSourceType.Uri } end }
	env.Enum = setmetatable({ CreateContentResult = { Success = "Success" }, CompressionAlgorithm = { Zstd = "zstd" } }, { __index = function(_, k) return roblox.Enum[k] end })
	l.services = services
	env.game = setmetatable({}, { __index = function(_, k)
		if k == "GetService" then return function(_, s) return services[s] or game:GetService(s) end end
		if k == "BindToClose" then return function() end end
		return ref(k)
	end })
	local function entry(p)
		local e = table.clone(env)
		e.script, e.require = ref(p), req
		luau.load(source(p), { debugName = p, environment = e })()
	end
	l.entry = function(p) task.spawn(function() entry(p) end) end

	------------------------------------------------ test hooks
	local Core = l.req("ReplicatedStorage/Oathsteel/Client/ClientCore")
	local start = Core.start
	Core.start = function(e) l.core = start(e) return l.core end
	local MS = l.req("ServerScriptService/OathsteelServer/MatchService")
	local newMatch = MS.new
	MS.new = function(...) l.m = newMatch(...) l.matches = (l.matches or 0) + 1 return l.m end
	local Profile = l.req("ServerScriptService/OathsteelServer/Profile")
	Profile.run = function() end
	if o.profile then
		local real = Profile.load
		Profile.load = function(p) local d = real(p) for k, v in o.profile do d[k] = v end return d end
	end
	if not ws:FindFirstChild("OathWorld") then l.req("ReplicatedStorage/Oathsteel/Client/World").build() end
	l.entry("ServerScriptService/OathsteelServer/Main.server")
	l.entry("StarterPlayer/StarterPlayerScripts/OathsteelClient.client")

	------------------------------------------------ hands: real input events
	local T = Enum.UserInputType
	local function io(kind, code, pos, delta) return { UserInputType = kind, KeyCode = code or Enum.KeyCode.None, Position = pos or roblox.Vector3.zero, Delta = delta or roblox.Vector3.zero } end
	l.T = T
	function l.down(code) U.InputBegan:fire(io(T.Gamepad1, Enum.KeyCode[code]), false) end
	function l.up(code) U.InputEnded:fire(io(T.Gamepad1, Enum.KeyCode[code]), false) end
	function l.stick(which, x, y) U.InputChanged:fire(io(T.Gamepad1, Enum.KeyCode["Thumbstick" .. which], roblox.Vector3.new(x, y, 0)), false) end
	function l.keyDown(code) U.InputBegan:fire(io(T.Keyboard, Enum.KeyCode[code]), false) end
	function l.keyUp(code) U.InputEnded:fire(io(T.Keyboard, Enum.KeyCode[code]), false) end
	function l.click(b) U.InputBegan:fire(io(T["MouseButton" .. b]), false) end
	function l.mouse(dx, dy) U.InputChanged:fire(io(T.MouseMovement, nil, nil, roblox.Vector3.new(dx, dy, 0)), false) end
	-- the topmost thing under a finger, as the engine would find it
	function l.touch(x, y)
		local i = io(T.Touch, nil, roblox.Vector3.new(x, y, 0))
		i.UserInputState = Enum.UserInputState.Begin
		U.InputBegan:fire(i, false)
		l.fresh()
		local hit
		local function look(g)
			if not g.Visible then return end
			for _, c in g:GetChildren() do if c:IsA("GuiObject") then look(c) end end
			local b = boxOf(g)
			if x >= b[1] and x <= b[1] + b[3] and y >= b[2] and y <= b[2] + b[4] then
				if g:IsA("TextButton") or g.Active then hit = hit or g end
				sigOf(g, "InputBegan"):fire(i)
			end
		end
		local guis = host:GetChildren()
		table.sort(guis, function(a, b) return a.DisplayOrder > b.DisplayOrder end)
		for _, g in guis do
			if hit then break end
			local list = g:GetChildren()
			for k = #list, 1, -1 do if list[k]:IsA("GuiObject") then look(list[k]) end end
		end
		i.hit = hit
		return i
	end
	function l.drag(i, x, y) i.Position = roblox.Vector3.new(x, y, 0) U.InputChanged:fire(i, false) end
	function l.lift(i)
		U.InputEnded:fire(i, false)
		if i.hit then sigOf(i.hit, "InputEnded"):fire(i) if i.hit:IsA("TextButton") then sigOf(i.hit, "Activated"):fire(i) end end
	end

	------------------------------------------------ time
	function l.step(dt)
		l.clock += dt
		if l.clock - laid > 0.25 then dirty, laid = true, l.clock end
		pump()
		table.sort(wireQ, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
		while wireQ[1] and wireQ[1].at <= l.clock do table.remove(wireQ, 1).fn() end
		if l.tick then l.tick(l, dt) end
		heartbeat:fire(dt)
		tweens(dt)
		for _, fn in bound do fn(dt) end
		rs:fire(dt)
	end
	function l.run(seconds, stop, dt)
		dt = dt or 1 / 60
		local fin = l.clock + seconds
		while l.clock < fin do
			l.step(dt)
			if #l.errors > 0 then error("client or server error: " .. l.errors[1], 0) end
			if #l.warns > 0 then error("warning: " .. l.warns[1], 0) end
			if stop and stop(l) then return true end
		end
		return false
	end

	------------------------------------------------ looking at the screen
	local function seen(g)
		local p = g
		while p and p ~= host do
			if p:IsA("GuiObject") and not p.Visible then return false end
			p = p.Parent
		end
		return p == host
	end
	l.seen = seen
	function l.find(text)
		for _, b in host:GetDescendants() do
			if b:IsA("TextButton") and seen(b) then
				for _, t in b:GetChildren() do if t:IsA("TextLabel") and t.Text == text then return b end end
			end
		end
		return nil
	end
	function l.texts()
		local out = {}
		for _, t in host:GetDescendants() do if t:IsA("TextLabel") and t.Text ~= "" and seen(t) and t.TextTransparency < 0.9 then table.insert(out, plain(t.Text)) end end
		return out
	end
	function l.tap(b) sigOf(b, "Activated"):fire() end
	function l.press(text)
		local b = assert(l.find(text), "no button says " .. text)
		sigOf(b, "Activated"):fire()
	end
	return l
end
