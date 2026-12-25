-- OATHSTEEL training arena: what the partner can be told to do, and what is endless there. The menu, the
-- fight screen and the server all read the same lists.
local Practice = {}

-- id, name on the screen, one line about it
Practice.Acts = {
	{ id = "stand", En = "STANDS STILL", note = "Try every blow and every chain in peace" },
	{ id = "light", En = "LIGHT ATTACKS", note = "Fast. Point your guard at the red side" },
	{ id = "chain", En = "LIGHT CHAINS", note = "Three quick blows from different sides" },
	{ id = "heavy", En = "HEAVY ATTACKS", note = "Slow. Parry when the red side flashes white" },
	{ id = "fire", En = "FIRE STRIKES", note = "Unblockable. Sidestep it or parry it" },
	{ id = "bash", En = "BASHES", note = "No guard holds them. Dodge to a side" },
	{ id = "gb", En = "GUARDBREAKS", note = "Press guardbreak the moment it lands on you" },
	{ id = "zone", En = "ZONE ATTACKS", note = "A wide swing at everybody around" },
	{ id = "mix", En = "A MIX OF ALL", note = "You never know what comes next" },
	{ id = "fight", En = "FIGHTS BACK", note = "A real opponent, as strong as you set the bots" },
}
Practice.Guards = {
	{ id = "hold", En = "ONE SIDE", note = "Holds its guard on one side" },
	{ id = "open", En = "NO GUARD", note = "Every blow lands" },
	{ id = "block", En = "BLOCKS ALL", note = "Blocks every blow that can be blocked" },
	{ id = "parry", En = "PARRIES HEAVIES", note = "Feint your heavies, or be parried" },
	{ id = "dodge", En = "SIDESTEPS", note = "Steps out of every heavy" },
	{ id = "break", En = "ESCAPES GUARDBREAKS", note = "Breaks free of every plain guardbreak" },
}
Practice.Sides = { { id = "any", En = "ANY SIDE" }, { id = "top", En = "TOP" }, { id = "left", En = "LEFT" }, { id = "right", En = "RIGHT" } }
Practice.Paces = { { id = "slow", En = "SLOW", wait = 3 }, { id = "normal", En = "NORMAL", wait = 1.8 }, { id = "fast", En = "FAST", wait = 0.8 } }

-- one line of the settings each: key, name, the list to choose from
Practice.Rows = {
	{ "act", "PARTNER", Practice.Acts },
	{ "guard", "THEIR DEFENCE", Practice.Guards },
	{ "side", "SIDE", Practice.Sides },
	{ "pace", "PACE", Practice.Paces },
}
-- and what can be switched
Practice.Switches = {
	{ "health", "ENDLESS HEALTH" },
	{ "stamina", "ENDLESS STAMINA" },
	{ "wrath", "REVENGE ALWAYS READY" },
}
Practice.Default = { act = "stand", guard = "hold", side = "any", pace = "normal", health = true, stamina = true, wrath = false }

local function find(list, id)
	for i, o in list do if o.id == id then return i, o end end
	return nil
end
Practice.find = find

-- wishes from outside, with anything unknown replaced by the default
function Practice.clean(t)
	local out = table.clone(Practice.Default)
	if type(t) ~= "table" then return out end
	for _, r in Practice.Rows do
		if type(t[r[1]]) == "string" and find(r[3], t[r[1]]) then out[r[1]] = t[r[1]] end
	end
	for _, s in Practice.Switches do
		if type(t[s[1]]) == "boolean" then out[s[1]] = t[s[1]] end
	end
	return out
end

-- the next or the last choice of a list
function Practice.turn(rules, key, by)
	for _, r in Practice.Rows do
		if r[1] == key then
			local i = find(r[3], rules[key]) or 1
			rules[key] = r[3][(i - 1 + by) % #r[3] + 1].id
		end
	end
	return rules
end

return Practice
