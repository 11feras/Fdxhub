local fs, luau = require("@lune/fs"), require("@lune/luau")
local n, bad = 0, 0
local function walk(d)
	for _, f in fs.readDir(d) do
		local p = d .. "/" .. f
		if fs.isDir(p) then walk(p) elseif f:match("%.luau$") then
			n += 1
			local ok, e = pcall(luau.compile, fs.readFile(p))
			if not ok then bad += 1 print("FAIL", p, e) end
		end
	end
end
walk("../src")
print("compiled", n, "failed", bad)
