-- A person with a pad: sees the screen as the client shows it (late), needs time to react, and only ever
-- moves sticks and presses buttons. skill 0 to 1.
local S
local WAY = { { 0, 1 }, { -0.87, -0.5 }, { 0.87, -0.5 } } -- where the right stick points for each guard side
return function(l, o)
	o = o or {}
	S = S or l.req("ReplicatedStorage/Oathsteel/Shared/Config").State
	local p = { held = false, at = 0, seen = {}, plan = {}, presses = {}, n = 0 }
	local kind = o.kind or "pad"
	local react = o.react or 0.22
	local BUTTON = { light = "ButtonR1", heavy = "ButtonR2", gb = "ButtonX", dodge = "ButtonA", feint = "ButtonB", special = "ButtonL1", wrath = "ButtonY" }
	local KEY = { gb = "E", dodge = "Space", feint = "Q", special = "F", wrath = "R" }
	function p.act(a)
		p.presses[a] = (p.presses[a] or 0) + 1
		if kind == "pad" then
			l.down(BUTTON[a])
			table.insert(p.plan, { l.clock + 0.08, function() l.up(BUTTON[a]) end })
		elseif kind == "keys" then
			if a == "light" then l.click(1) elseif a == "heavy" then l.click(2) else l.keyDown(KEY[a]) table.insert(p.plan, { l.clock + 0.08, function() l.keyUp(KEY[a]) end }) end
		else
			local b
			for _, g in l.host:GetDescendants() do if g.Name == a and g:IsA("TextButton") and l.seen(g) then b = g end end
			if b then
				local x = l.box(b)
				local t = l.touch(x[1] + x[3] / 2, x[2] + x[4] / 2)
				if t.hit ~= b then table.insert(l.errors, "the finger meant for " .. a .. " landed on " .. (t.hit and t.hit.Name or "nothing")) end
				table.insert(p.plan, { l.clock + 0.08, function() l.lift(t) end })
			end
		end
	end
	function p.side(d)
		if l.core.input.guard == d then return end
		if kind == "pad" then
			l.stick(2, WAY[d][1], WAY[d][2])
			table.insert(p.plan, { l.clock + 0.1, function() l.stick(2, 0, 0) end })
		elseif kind == "keys" then
			l.mouse(WAY[d][1] * 60, -WAY[d][2] * 60)
		else
			for _, g in l.host:GetDescendants() do
				if g.Name == "GuardPad" and l.seen(g) then
					local x = l.box(g)
					local r = x[3] / 2 * 0.62
					local t = l.touch(x[1] + x[3] / 2 + WAY[d][1] * r, x[2] + x[4] / 2 - WAY[d][2] * r)
					table.insert(p.plan, { l.clock + 0.08, function() l.lift(t) end })
				end
			end
		end
	end
	local finger
	function p.walk(x, y) -- x right, y forward, seen from the camera
		if kind == "pad" then l.stick(1, x, y)
		elseif kind == "keys" then
			for k, on in { W = y > 0.3, S = y < -0.3, A = x < -0.3, D = x > 0.3 } do
				if on and not l.core.input.keys[l.K[k]] then l.keyDown(k) elseif not on and l.core.input.keys[l.K[k]] then l.keyUp(k) end
			end
		else
			if x == 0 and y == 0 then
				if finger then l.lift(finger) finger = nil end
				return
			end
			local cx, cy = l.W * 0.18, l.H * 0.78
			if not finger then finger = l.touch(cx, cy) end
			l.drag(finger, cx + x * 60, cy - y * 60)
		end
	end
	function p.step()
		local c = l.core
		for i = #p.plan, 1, -1 do if p.plan[i][1] <= l.clock then table.remove(p.plan, i)[2]() end end
		if not c or c.state ~= "match" or c.phase ~= "fight" or c.paused or c.panel.on or c.cine then
			if finger then l.lift(finger) finger = nil end
			return
		end
		if kind == "pad" and not p.held then p.held = true l.down("ButtonL2") end
		local me, foe = c.rigs[c.you], c.foe and c.rigs[c.foe]
		if not me or not foe or not foe.last.st then return end
		local f = c.pred.f
		local d = (foe.pos - me.pos).Magnitude
		p.near = math.min(p.near or 99, d)
		-- what the eyes saw a moment ago
		table.insert(p.seen, { l.clock, c.hud.threat, c.hud.now, c.hud.body, foe.last.st, foe.last.guard })
		while p.seen[2] and p.seen[2][1] <= l.clock - react do table.remove(p.seen, 1) end
		local s = p.seen[1]
		if s[1] > l.clock - react then return end
		p.walk(0, d > 7 and 1 or d < 5 and -0.4 or 0)
		if l.clock < p.at then return end
		if me.last.exec then p.act("heavy") p.at = l.clock + 0.5 return end
		if me.last.st == S.Held then p.act("gb") p.at = l.clock + 0.3 return end
		if s[4] then p.act("dodge") p.at = l.clock + 0.4 return end
		if s[2] then
			p.side(s[2])
			if s[3] and (o.parry or 0) > math.random() then p.act("heavy") p.at = l.clock + 0.35 end
			return
		end
		if f.st ~= S.Idle or d > 8.2 then return end
		if l.clock < (p.nextHit or 0) then return end
		p.n += 1
		p.nextHit = l.clock + (o.pace or 0.7)
		local open = s[6] % 3 + 1
		p.side(open)
		local a = p.n % 7 == 0 and "gb" or p.n % 5 == 0 and "special" or p.n % 3 == 0 and "heavy" or "light"
		table.insert(p.plan, { l.clock + 0.06, function() p.act(a) end })
		if me.last.wrath and me.last.wrath >= 100 then p.act("wrath") end
	end
	return p
end
