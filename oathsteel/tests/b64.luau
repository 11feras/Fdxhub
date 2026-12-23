-- base64 on buffers, what EncodingService does in Studio
local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local code, back = {}, {}
for i = 1, 64 do code[i - 1] = ABC:byte(i) back[ABC:byte(i)] = i - 1 end
local M = {}
function M.encode(b)
	local n = buffer.len(b)
	local out = buffer.create(math.ceil(n / 3) * 4)
	for i = 0, n - 1, 3 do
		local x = buffer.readu8(b, i) * 65536 + (i + 1 < n and buffer.readu8(b, i + 1) or 0) * 256 + (i + 2 < n and buffer.readu8(b, i + 2) or 0)
		local o = i // 3 * 4
		buffer.writeu8(out, o, code[x // 262144])
		buffer.writeu8(out, o + 1, code[x // 4096 % 64])
		buffer.writeu8(out, o + 2, i + 1 < n and code[x // 64 % 64] or 61)
		buffer.writeu8(out, o + 3, i + 2 < n and code[x % 64] or 61)
	end
	return out
end
function M.decode(b)
	local n = buffer.len(b)
	local pad = n > 0 and (buffer.readu8(b, n - 2) == 61 and 2 or buffer.readu8(b, n - 1) == 61 and 1 or 0) or 0
	local size = n // 4 * 3 - pad
	local out = buffer.create(size)
	for i = 0, n - 1, 4 do
		local x = 0
		for k = 0, 3 do x = x * 64 + (back[buffer.readu8(b, i + k)] or 0) end
		local o = i // 4 * 3
		buffer.writeu8(out, o, x // 65536)
		if o + 1 < size then buffer.writeu8(out, o + 1, x // 256 % 256) end
		if o + 2 < size then buffer.writeu8(out, o + 2, x % 256) end
	end
	return out
end
return M
