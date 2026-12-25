-- OATHSTEEL menu focus: moves a gold frame between buttons with a stick, a D-pad or the arrow keys.
-- It picks the next button by where it stands on the screen, so every page works without a hand-made map.
local Ui = require(script.Parent.UiKit)
local Focus = { on = false, stack = {}, item = nil, key = nil }

local function box(g)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return p.X, p.Y, p.X + s.X, p.Y + s.Y
end
-- items: guis; from: gui or nil; dir: "up" | "down" | "left" | "right"
function Focus.pick(items, from, dir)
	if not from then return items[1] end
	local ax, ay, bx, by = box(from)
	local cx, cy = (ax + bx) / 2, (ay + by) / 2
	local best, score = nil, math.huge
	for _, g in items do
		if g ~= from then
			local x1, y1, x2, y2 = box(g)
			local ahead, side
			if dir == "right" then ahead, side = (x1 + x2) / 2 - cx, math.max(y1 - by, ay - y2, 0) * 3 + math.abs((y1 + y2) / 2 - cy) * 0.6
			elseif dir == "left" then ahead, side = cx - (x1 + x2) / 2, math.max(y1 - by, ay - y2, 0) * 3 + math.abs((y1 + y2) / 2 - cy) * 0.6
			elseif dir == "down" then ahead, side = (y1 + y2) / 2 - cy, math.max(x1 - bx, ax - x2, 0) * 1.2 + math.abs((x1 + x2) / 2 - cx) * 0.25
			else ahead, side = cy - (y1 + y2) / 2, math.max(x1 - bx, ax - x2, 0) * 1.2 + math.abs((x1 + x2) / 2 - cx) * 0.25 end
			if ahead > 4 and ahead + side < score then best, score = g, ahead + side end
		end
	end
	return best
end

local function seen(g, root)
	local p = g
	while p and p ~= root do
		if p:IsA("GuiObject") and not p.Visible then return false end
		p = p.Parent
	end
	return p == root
end
-- the buttons a player can choose right now
function Focus.items()
	local root = Focus.stack[#Focus.stack]
	local out = {}
	if not root then return out end
	for g, d in Ui.items do
		if g.Parent and not d.off and seen(g, root.gui) then out[#out + 1] = g end
	end
	table.sort(out, function(a, b)
		local pa, pb = a.AbsolutePosition, b.AbsolutePosition
		if math.abs(pa.Y - pb.Y) > 6 then return pa.Y < pb.Y end
		return pa.X < pb.X
	end)
	return out
end

local function unring()
	if Focus.ring then Focus.ring:Destroy() Focus.ring = nil end
end
function Focus.set(g)
	unring()
	Focus.item = g
	if not g then return end
	Focus.key = Ui.items[g] and Ui.items[g].key or g.Name
	if not Focus.on then return end
	local corner = g:FindFirstChildOfClass("UICorner")
	Focus.ring = Ui.new("Frame", { Name = "FocusRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 10, 1, 10), BackgroundColor3 = Ui.C.gold, BackgroundTransparency = 0.9, ZIndex = g.ZIndex + 5, Parent = g }, { Ui.corner((corner and corner.CornerRadius.Offset or 3) + 4), Ui.stroke(Ui.C.gold, 3, 0) })
	Focus.show(g)
end
-- scrolls the page until the chosen button is in sight
function Focus.show(g)
	local s = g.Parent
	while s and not s:IsA("ScrollingFrame") do s = s.Parent end
	if not s then return end
	local top, tall = s.AbsolutePosition.Y, s.AbsoluteSize.Y
	local y1, y2 = g.AbsolutePosition.Y, g.AbsolutePosition.Y + g.AbsoluteSize.Y
	local d = 0
	if y1 < top + 40 then d = y1 - top - 40 elseif y2 > top + tall - 24 then d = y2 - top - tall + 24 end
	if d ~= 0 then s.CanvasPosition = Vector2.new(0, math.max(0, s.CanvasPosition.Y + d)) end
end

-- a page was rebuilt: stay on the same button if it still exists
function Focus.restore(wish)
	if #Focus.stack == 0 then return Focus.set(nil) end
	local items = Focus.items()
	local key = wish or Focus.key
	for _, g in items do
		if Ui.items[g].key == key and key ~= nil then return Focus.set(g) end
	end
	local root = Focus.stack[#Focus.stack]
	for _, g in items do
		if Ui.items[g].key == root.first then return Focus.set(g) end
	end
	Focus.set(items[1])
end
-- a window opened on top takes the focus until it closes
function Focus.push(gui, first)
	table.insert(Focus.stack, { gui = gui, first = first, back = Focus.key })
	Focus.key = nil
	Focus.restore(first)
end
function Focus.pop(gui)
	for i = #Focus.stack, 1, -1 do
		if Focus.stack[i].gui == gui then
			local s = table.remove(Focus.stack, i)
			if i > #Focus.stack then Focus.restore(s.back) end
			return
		end
	end
end
function Focus.enable(on)
	if Focus.on == on then return end
	Focus.on = on
	if on then Focus.restore() else unring() end
end

function Focus.move(dir)
	local g = Focus.item
	if g and (g.Parent == nil or not (Focus.stack[1] and seen(g, Focus.stack[#Focus.stack].gui))) then g = nil end
	local d = g and Ui.items[g]
	if d and d.adjust and (dir == "left" or dir == "right") then
		d.adjust(dir == "right" and 1 or -1)
		return true
	end
	local to = Focus.pick(Focus.items(), g, dir)
	if to then Focus.set(to) end
	return to ~= nil
end
function Focus.press()
	local g = Focus.item
	local d = g and g.Parent and Ui.items[g]
	if d and d.click and not d.off then d.click(g) return true end
	Focus.restore()
	return false
end

return Focus
