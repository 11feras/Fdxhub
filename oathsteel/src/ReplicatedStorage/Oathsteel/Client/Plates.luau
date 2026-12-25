-- OATHSTEEL plates: name, health and breath over every fighter's head, the way they are worn in the fight.
-- Yours is light blue with a green line for breath, friends are blue, enemies are red with an orange line.
-- The small shield next to a bar shows the banner; gold rises in it, against more than one enemy, until Revenge is ready.
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local Sprites = require(script.Parent.Sprites)
local new, C = Ui.new, Ui.C
local Plates = {}
Plates.__index = Plates

local LOW = Vector2.new(0.5, 1)
local ME = { name = Color3.fromRGB(150, 200, 255), hp = Color3.fromRGB(214, 232, 255), st = Color3.fromRGB(40, 178, 92), badge = Color3.fromRGB(58, 128, 226) }
local MATE = { name = Color3.fromRGB(120, 178, 245), hp = Color3.fromRGB(104, 164, 236), st = Color3.fromRGB(40, 158, 88), badge = Color3.fromRGB(58, 128, 226) }
local FOE = { name = Color3.fromRGB(255, 84, 66), hp = Color3.fromRGB(226, 40, 34), st = Color3.fromRGB(236, 164, 48), badge = Color3.fromRGB(196, 44, 36) }
local SHADE = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 176, 182))

local function line(parent, y, h, color, shine)
	local back = new("Frame", { Position = UDim2.fromOffset(2, y), Size = UDim2.new(1, -4, 0, h), BackgroundColor3 = Color3.fromRGB(16, 20, 26), ZIndex = 3, ClipsDescendants = true, Parent = parent })
	local lag = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 214, 150), ZIndex = 3, Parent = back })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, ZIndex = 4, Parent = back }, shine and { new("UIGradient", { Rotation = 90, Color = SHADE }) } or nil)
	return { back = back, fill = fill, lag = lag, v = 1, l = 1 }
end

-- parent: the fight screen; wide: the width of the locked fighters' bars
function Plates.new(parent, roster, you, wide)
	local self = setmetatable({ list = {}, roster = roster, you = you, wide = wide }, Plates)
	for i, r in roster do
		local hero = Heroes.ById[r.hero]
		local look = i == you and ME or r.team == roster[you].team and MATE or FOE
		local f = new("Frame", { Name = "Plate" .. i, AnchorPoint = LOW, Size = UDim2.fromOffset(wide, 38), BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = parent })
		local scale = new("UIScale", { Parent = f })
		-- people are called by their own name next to the hero's
		local title = (r.bot or i == you or #roster == 2 and r.bot ~= false) and hero.En or r.name
		local name = Ui.text({ Size = UDim2.new(1, 80, 0, 18), Position = UDim2.fromOffset(i == you and -80 or 0, 0), Text = title, TextSize = 15, FontFace = Ui.Bold, TextColor3 = look.name, TextStrokeTransparency = 0.25, TextWrapped = false, TextXAlignment = i == you and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, ZIndex = 3, Parent = f })
		local box = new("Frame", { Position = UDim2.fromOffset(0, 19), Size = UDim2.new(1, 0, 0, 17), BackgroundColor3 = C.black, BackgroundTransparency = 0.05, ZIndex = 2, Parent = f })
		local hp, st = line(box, 2, 8, look.hp, true), line(box, 11, 4, look.st)
		-- one step for every 20 points of health
		local full = r.hp or hero.hp
		for k = 1, math.ceil(full / 20) - 1 do
			new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k * 20 / full, 0), Size = UDim2.new(0, 1.6, 1, 0), BackgroundColor3 = C.black, ZIndex = 6, Parent = hp.back })
		end
		local p = { f = f, scale = scale, name = name, hp = hp, st = st, look = look, hero = hero, full = full, box = box }
		-- the banner on a small shield, filled with gold as Revenge grows
		local b = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 3, 0, 27), Size = UDim2.fromOffset(25, 25), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
		if not Sprites.image("Badge", { Size = UDim2.fromScale(1, 1), ImageColor3 = look.badge, ZIndex = 3, Parent = b }) then
			new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.86), BackgroundColor3 = look.badge, ZIndex = 3, Parent = b }, { Ui.corner(5), Ui.stroke(C.white, 1.2, 0.2) })
		end
		local cup = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4, Parent = b })
		p.gold = Sprites.image("Badge", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(25, 25), ImageColor3 = C.gold, ZIndex = 4, Parent = cup })
		if not p.gold then new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(19, 21), BackgroundColor3 = C.gold, ZIndex = 4, Parent = cup }, { Ui.corner(5) }) end
		Ui.emblem(b, hero.faction, 12, C.white, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), ZIndex = 5 })
		p.badge, p.cup = b, cup
		p.info = Ui.text({ Size = UDim2.new(1, 120, 0, 16), Position = UDim2.fromOffset(i == you and -120 or 0, 37), Text = "", FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.gold, TextXAlignment = i == you and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, TextStrokeTransparency = 0.4, TextWrapped = false, ZIndex = 3, Parent = f })
		self.list[i] = p
	end
	return self
end

function Plates:resize(wide)
	self.wide = wide
	for _, p in self.list do p.f.Size = UDim2.fromOffset(wide, 38) end
end

local function status(r, hero)
	local t = {}
	if r.raging then t[#t + 1] = "REVENGE" .. (r.shield > 0 and " +" .. r.shield or "") end
	if hero.stack and r.stacks > 0 then t[#t + 1] = hero.stack.En:upper() .. " " .. r.stacks .. "/" .. hero.stack.max end
	if r.stance > 0 then t[#t + 1] = hero.stances[hero.stanceIds[r.stance]].En end
	if r.burning then t[#t + 1] = "BURNING" end
	if r.bleeding then t[#t + 1] = "BLEEDING" end
	if r.winded then t[#t + 1] = "OUT OF BREATH" end
	return table.concat(t, "  ")
end

local function set(b, v, dt)
	v = math.clamp(v, 0, 1)
	b.v = v
	b.l = v > b.l and v or b.l + (v - b.l) * (1 - math.exp(-3 * dt))
	b.fill.Size, b.lag.Size = UDim2.fromScale(v, 1), UDim2.fromScale(b.l, 1)
end

-- d: rows, foe (the slot you face), quiet, at(slot) -> Vector2? of the place above the head, w, h (screen), top,
-- ready (what to press for Revenge, nil where the button itself lights up), gone(row) -> true for somebody who lies on the ground,
-- mark, reach: middle of the guard sign (or nil) and how far it reaches up,
-- nook: corners where only we and the enemy we face get a bar: left of `left` above `leftLow`, the same on the right
function Plates:update(dt, d)
	self.t = (self.t or 0) + dt
	for i, p in self.list do
		local r = d.rows[i]
		local me, foe = i == self.you, i == d.foe
		local at = r and not d.quiet and not d.gone(r) and d.at(i) or nil
		-- your own bar stays on the screen even when your head does not
		if me and r and not d.quiet and not d.gone(r) then
			-- it hangs outward from the head, away from the enemy's
			local half = self.wide / 2
			at = at and at - Vector2.new(self.wide * 0.5, 0) or p.last or Vector2.new(d.w * 0.25, d.top + 60)
			at = Vector2.new(math.clamp(at.X, half + 14 + (d.wall or 0), d.w - half - 44), math.clamp(at.Y, d.top + 48, d.h * 0.6))
			p.last = p.last and p.last:Lerp(at, 1 - math.exp(-16 * dt)) or at
			at = p.last
		elseif at and foe then
			local x, y = at.X + self.wide * 0.42, math.max(at.Y, d.top + 48)
			-- where the bar comes down to the guard sign it moves aside, so the name can be read
			if d.mark then x = x + math.max(0, d.mark.X + 48 + self.wide / 2 - x) * math.clamp((y + 16 - d.mark.Y + d.reach) / 24, 0, 1) end
			at = Vector2.new(math.clamp(x, self.wide / 2 + 14, d.w - self.wide / 2 - 44), y)
		elseif at and d.nook then
			local n, half, y = d.nook, self.wide * 0.4, at.Y - 34
			if at.X - half < n.left and y < n.leftLow or at.X + half > n.right and y < n.rightLow then at = nil end
		end
		p.f.Visible = at ~= nil
		if not at then continue end
		p.f.Position = UDim2.fromOffset(at.X, at.Y)
		local near = me or foe
		p.scale.Scale = near and 1 or 0.72
		set(p.hp, r.hp / p.full, dt)
		set(p.st, r.sta / p.hero.st, dt)
		p.st.fill.BackgroundColor3 = r.winded and (math.sin(self.t * 12) > 0 and C.dim or Color3.fromRGB(110, 60, 50)) or p.look.st
		p.st.back.Visible = near
		p.box.Size = UDim2.new(1, 0, 0, near and 17 or 12)
		p.badge.Visible = near
		p.info.Visible = near
		if near then
			local full = r.wrath >= 100
			-- one against one nobody ever gets that angry
			local empty = r.wrath <= 0 and #self.roster <= 2
			p.cup.Size = UDim2.fromScale(1, r.raging and 1 or empty and 0 or 0.06 + 0.94 * r.wrath / 100)
			local hot = (full or r.raging) and 0.5 + 0.5 * math.sin(self.t * 9) or 0
			if p.gold then p.gold.ImageColor3 = C.gold:Lerp(C.white, hot * 0.7) end
			local k = 25 + hot * 5
			p.badge.Size = UDim2.fromOffset(k, k)
			local text = full and me and (d.ready and "REVENGE READY: " .. d.ready or "REVENGE READY") or status(r, p.hero)
			if p.info.Text ~= text then p.info.Text = text end
		end
	end
end

function Plates:destroy()
	for _, p in self.list do p.f:Destroy() end
	table.clear(self.list)
end

return Plates
