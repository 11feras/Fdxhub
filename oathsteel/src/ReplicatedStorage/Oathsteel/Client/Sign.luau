-- OATHSTEEL guard sign: three curved blades around a small ring, on the chest of the enemy you face.
-- Silver: the side the enemy guards shines, the others are dull. A blow turns its side bright red, orange when
-- no guard holds it, blue when no dodge gets out of its way. The glow grows as it comes closer, and it flashes
-- white while a parry works. The small gold blade on the ring is your own guard. A broken guard shows as a
-- cracked red shield on the chest of whoever lost it.
local Ui = require(script.Parent.UiKit)
local Sprites = require(script.Parent.Sprites)
local new, C = Ui.new, Ui.C
local Sign = {}
Sign.__index = Sign

local ANG = { 0, -120, 120 } -- top, left, right
Sign.ANG = ANG
local HALF, MID = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local SILVER, DULL = Color3.fromRGB(246, 249, 255), Color3.fromRGB(214, 219, 228)
local RED, HOT = Color3.fromRGB(255, 44, 34), Color3.fromRGB(255, 96, 78)
local ORANGE = Color3.fromRGB(255, 150, 40)
local BLUE, ICE = Color3.fromRGB(46, 128, 255), Color3.fromRGB(120, 196, 255)

-- one blade as a picture, or as a row of small bars where pictures cannot be made
local function blade(parent, dir, size, z, name)
	local pic = Sprites.image(name or "Blade", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromOffset(size, size), Rotation = ANG[dir], ZIndex = z, Parent = parent })
	if pic then
		return {
			look = function(color, clear) pic.ImageColor3, pic.ImageTransparency = color, clear end,
			size = function(s) pic.Size = UDim2.fromOffset(s, s) end,
			turn = function(a) pic.Rotation = a end,
			show = function(on) pic.Visible = on end,
		}
	end
	local f = new("Frame", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromOffset(size, size), Rotation = 0, BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local bars, at, now = {}, ANG[dir], size
	local wide = name == "Glow" and 2.1 or 1
	for i = -5, 5 do
		local thick = (0.025 + 0.13 * (1 - math.abs(i) / 5.6) ^ 1.3) * wide
		bars[#bars + 1] = { i * 9.4, thick, new("Frame", { AnchorPoint = HALF, BackgroundColor3 = SILVER, ZIndex = z, Parent = f }, { Ui.corner(2) }) }
	end
	local function place()
		for _, b in bars do
			local a = math.rad(at + b[1])
			local r = now / 2 * (0.625 + b[2] / 2)
			b[3].Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r)
			b[3].Size, b[3].Rotation = UDim2.fromOffset(now * 0.058, math.max(2, now / 2 * b[2])), at + b[1]
		end
	end
	place()
	return {
		look = function(color, clear) for _, b in bars do b[3].BackgroundColor3, b[3].BackgroundTransparency = color, name == "Glow" and 0.6 + clear * 0.4 or clear end end,
		size = function(s) if math.abs(s - now) > 0.5 then now = s place() end end,
		turn = function(a) if a ~= at then at = a place() end end,
		show = function(on) f.Visible = on end,
	}
end

function Sign.new(parent)
	local self = setmetatable({ parent = parent, t = 0, size = 168, blades = {}, glows = {}, shields = {}, white = 0, noteLeft = 0 }, Sign)
	local f = new("Frame", { Name = "Sign", AnchorPoint = HALF, Size = UDim2.fromOffset(168, 168), BackgroundTransparency = 1, Visible = false, ZIndex = 3, Parent = parent })
	self.frame = f
	for d = 1, 3 do
		self.glows[d] = blade(f, d, 168, 3, "Glow")
		self.glows[d].show(false)
		self.blades[d] = blade(f, d, 168, 4)
	end
	-- the blow on its way: a second red blade that closes in on the side it will hit
	self.ghost = blade(f, 1, 168, 3)
	self.ghost.show(false)
	self.bolts = Sprites.image("Bolts", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromScale(1.12, 1.12), ZIndex = 5, Visible = false, Parent = f })
	self.ring = new("Frame", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.black, BackgroundTransparency = 0.6, ZIndex = 5, Parent = f }, { Ui.corner(30), Ui.stroke(SILVER, 2.5, 0) })
	self.ringLine = self.ring:FindFirstChildOfClass("UIStroke")
	self.mine = blade(f, 1, 76, 6)
	self.star = Sprites.image("Star", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromOffset(120, 120), ZIndex = 7, ImageTransparency = 1, Parent = f })
	self.note = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(380, 28), Text = "", FontFace = Ui.Bold, TextSize = 20, TextStrokeTransparency = 0.3, TextWrapped = false, ZIndex = 8, Parent = f })
	return self
end

function Sign:resize(s)
	self.size = s
	self.frame.Size = UDim2.fromOffset(s, s)
end

-- a short word under the sign: what just happened
function Sign:say(text, color)
	self.noteLeft = 1
	self.note.Text, self.note.TextColor3 = text, color or C.text
	self.note.TextSize = 28
	Ui.tween(self.note, 0.16, { TextSize = 20 }, Enum.EasingStyle.Back)
end

-- steel met steel at the right moment: the whole sign lights up, with a star on the side it happened
function Sign:flash(dir)
	self.white = 1
	if not self.star then return end
	local a = math.rad(ANG[dir or 1])
	local r = self.size * 0.36
	self.star.Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r)
	self.star.Size, self.star.ImageTransparency, self.star.Rotation = UDim2.fromOffset(self.size * 0.7, self.size * 0.7), 0, math.random(0, 90)
	Ui.tween(self.star, 0.42, { Size = UDim2.fromOffset(self.size * 1.7, self.size * 1.7), ImageTransparency = 1 }, Enum.EasingStyle.Quart)
end

-- s: at (Vector2 or nil), guards (0 none, 1 to 3, 4 all), mine (1 to 3, 4 all), threat (side or nil), all (every
-- side is struck), u (0 to 1, how far the blow has come), now (a parry works), ub, body (only a dodge
-- helps), grab (a guardbreak is coming), ud (no dodge helps)
function Sign:update(dt, s)
	self.t = self.t + dt
	self.noteLeft = self.noteLeft - dt
	if self.noteLeft <= 0 and self.note.Text ~= "" then self.note.Text = "" end
	if s.at and self.note.Text ~= "" then
		-- the word stays clear of the buttons on a touch screen (wall) and above the line of advice (floor)
		local dx = self.wall and math.min(0, self.wall - s.at.X - #self.note.Text * 5.2) or 0
		local dy = s.floor and math.min(0, s.floor - 26 - s.at.Y - self.size / 2) or 0
		self.note.Position = UDim2.new(0.5, dx, 1, math.max(dy, -self.size * 0.3))
	end
	self.white = math.max(0, self.white - dt * 3.2)
	self.frame.Visible = s.at ~= nil
	if not s.at then return end
	self.frame.Position = UDim2.fromOffset(s.at.X, s.at.Y)
	local t, size = self.t, self.size
	local danger = s.ub and ORANGE or s.ud and BLUE or RED
	for d = 1, 3 do
		local b, g = self.blades[d], self.glows[d]
		local hot = s.threat ~= nil and (s.threat == d or s.all)
		local col, clear, grow = SILVER, 0, 1
		if hot then
			local beat = 0.5 + 0.5 * math.sin(t * 26)
			col = s.now and C.white or danger:Lerp(s.ub and C.gold or s.ud and ICE or HOT, beat * 0.5)
			grow = 1 + 0.05 * s.u + (s.now and 0.05 or 0)
			g.show(true)
			g.look(s.now and Color3.fromRGB(255, 214, 190) or danger, 0.5 - 0.5 * s.u * (0.8 + 0.2 * beat))
			g.size(size * grow)
		else
			local held = s.guards == d or s.guards == 4
			g.show(held)
			if held then
				grow = 1.04
				g.look(SILVER, 0.55)
				g.size(size * grow)
			else
				col, clear = DULL, s.threat and 0.25 or 0.05
			end
		end
		if self.white > 0 then col, clear = col:Lerp(C.white, self.white), clear * (1 - self.white) end
		b.look(col, clear)
		b.size(size * grow)
	end
	local g = self.ghost
	g.show(s.threat ~= nil and s.u < 0.96)
	if s.threat then
		g.turn(ANG[s.threat])
		g.look(s.now and C.white or danger, 0.75 - 0.4 * s.u)
		g.size(size * (1.5 - 0.5 * s.u))
	end
	if self.bolts then
		self.bolts.Visible = s.threat ~= nil and s.u > 0.25
		if self.bolts.Visible and t > (self.boltAt or 0) then
			-- the sparks jump about a few times a second
			self.boltAt = t + 0.055
			self.bolts.Rotation = ANG[s.threat] + math.random(-13, 13)
			self.bolts.ImageColor3, self.bolts.ImageTransparency = s.now and C.white or danger:Lerp(C.white, 0.3), math.random() * 0.45
			local k = 1.02 + math.random() * 0.2
			self.bolts.Size = UDim2.fromScale(k, k)
		end
	end
	-- the ring: calm, or filled when the answer is not a guard: orange to dodge, red to break free
	local alarm = s.grab or s.body
	local k = alarm and size * (0.17 + 0.035 * math.sin(t * 24) + 0.07 * (s.u or 0)) or size * 0.115
	self.ring.Size = UDim2.fromOffset(k, k)
	self.ring.BackgroundColor3, self.ring.BackgroundTransparency = s.grab and RED or s.body and ORANGE or C.black, alarm and 0 or 0.6
	self.ringLine.Color = alarm and C.white or SILVER
	-- your own guard
	local m = s.mine
	self.mine.show(m ~= nil and m > 0)
	if m and m > 0 then
		self.mine.turn(ANG[m == 4 and 1 or m])
		self.mine.size(size * (s.threat == m and 0.5 or 0.45))
		self.mine.look(s.threat == m and Color3.fromRGB(255, 214, 120) or C.gold, 0)
	end
end

---------------------------------------------------------------- broken guards
-- on: { [slot] = Vector2 } for everyone whose guard is broken right now
function Sign:broken(dt, on)
	for slot, at in on do
		local b = self.shields[slot]
		if not b then
			local size = self.size * 0.68
			local pic = Sprites.image("Broken", { Name = "BrokenGuard", AnchorPoint = HALF, ZIndex = 6, Parent = self.parent })
				or Ui.emblem(self.parent, "broken", size * 0.7, RED, { Name = "BrokenGuard", AnchorPoint = HALF, ZIndex = 6 })
			b = { f = pic, t = 0, size = size, pic = pic:IsA("ImageLabel") }
			self.shields[slot] = b
		end
		b.seen = true
		b.f.Position = UDim2.fromOffset(at.X, at.Y)
	end
	for slot, b in self.shields do
		b.t = b.t + dt
		if not b.seen then b.gone = (b.gone or 0) + dt * 5 end
		b.seen = false
		if (b.gone or 0) >= 1 then
			b.f:Destroy()
			self.shields[slot] = nil
		elseif b.pic then
			-- it slams in, then glows like hot iron
			local k = b.size * (1 + 0.8 * math.max(0, 1 - b.t / 0.12) + 0.03 * math.sin(b.t * 16) + 0.25 * (b.gone or 0))
			b.f.Size = UDim2.fromOffset(k, k)
			b.f.ImageTransparency = b.gone or 0
			b.f.ImageColor3 = C.white:Lerp(Color3.fromRGB(255, 176, 168), 0.5 + 0.5 * math.sin(b.t * 16))
		end
	end
end

function Sign:clear()
	for slot, b in self.shields do
		b.f:Destroy()
		self.shields[slot] = nil
	end
	self.note.Text, self.white = "", 0
end

return Sign
